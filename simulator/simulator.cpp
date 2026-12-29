// Runs the games on a computer: the same engine as on the screen, without ESPHome.
//
//   simulator games                         play every game in every mode and level with random input
//   simulator games shot race out.ppm 600   picture of one game after 600 steps ("menu" for the menu)
//   simulator games film race dir 600 2     every 2nd frame as dir/00000.ppm, ...
//
// Set GAME_LANGUAGE=nl for Dutch.
// The exit code is 1 if a game stopped with an error.

#include "../components/arcade/engine.h"

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <sstream>

using namespace esphome::arcade;

struct Computer final : Host {
  uint32_t state{12345};
  int errors{0};
  std::map<uint32_t, int32_t> values;

  uint32_t micros() override {
    using namespace std::chrono;
    return static_cast<uint32_t>(duration_cast<microseconds>(steady_clock::now().time_since_epoch()).count());
  }
  uint32_t random() override {
    state ^= state << 13;
    state ^= state >> 17;
    return state ^= state << 5;
  }
  bool should_stop() override { return false; }
  int32_t load_value(uint32_t key) override { return values[key]; }
  void store_value(uint32_t key, int32_t value) override { values[key] = value; }
  void log(const char *text) override {
    fprintf(stderr, "%s\n", text);
    errors++;
  }
  void launch(const char *) override {}
};

static std::vector<uint16_t> screen(SCREEN_WIDTH *SCREEN_HEIGHT);
static uint32_t shown[STRIPS][CELLS];

// Like the screen: only cells that changed. Returns which part of the picture that was.
static double present(const Engine &engine) {
  static uint16_t strip[SCREEN_WIDTH * STRIP_ROWS];
  int count = 0;
  for (int s = 0; s < STRIPS; s++) {
    for (int c = 0; c < CELLS; c++) {
      const uint32_t hash = engine.canvas().hashes(s)[c];
      if (hash == shown[s][c])
        continue;
      shown[s][c] = hash;
      count++;
      const int x = c * CELL_WIDTH;
      engine.canvas().render(s, x, x + CELL_WIDTH, strip);
      for (int y = 0; y < STRIP_ROWS; y++)
        memcpy(&screen[(s * STRIP_ROWS + y) * SCREEN_WIDTH + x], strip + y * SCREEN_WIDTH + x, CELL_WIDTH * 2);
    }
  }
  return static_cast<double>(count) / (STRIPS * CELLS);
}

static void save(const std::string &path) {
  FILE *file = fopen(path.c_str(), "wb");
  if (file == nullptr)
    return;
  fprintf(file, "P6 %d %d 255\n", SCREEN_WIDTH, SCREEN_HEIGHT);
  for (const uint16_t c : screen) {
    const uint8_t rgb[3] = {static_cast<uint8_t>((c >> 11) * 255 / 31), static_cast<uint8_t>((c >> 5 & 63) * 255 / 63),
                            static_cast<uint8_t>((c & 31) * 255 / 31)};
    fwrite(rgb, 1, 3, file);
  }
  fclose(file);
}

static std::vector<Cartridge> load(const char *directory) {
  std::vector<Cartridge> games;
  for (const auto &entry : std::filesystem::directory_iterator(directory)) {
    if (entry.path().extension() != ".lua")
      continue;
    std::ifstream file(entry.path());
    std::stringstream text;
    text << file.rdbuf();
    games.push_back({entry.path().stem().string(), text.str()});
  }
  std::sort(games.begin(), games.end(), [](const auto &a, const auto &b) { return a.name < b.name; });
  return games;
}

static void random_input(Input &input, uint32_t &state) {
  state = state * 1103515245u + 12345u;
  for (int p = 0; p < PLAYERS; p++) {
    const uint32_t bits = state >> (12 + p * 6);
    input.pads[p].buttons = (bits & 3) == 3 ? 0 : 1 << (bits & 3);
    if (bits & 4)
      input.pads[p].buttons |= BUTTON_A;
    if ((bits & 24) == 8)
      input.pads[p].buttons |= BUTTON_B | BUTTON_X;
  }
}

static int play(const std::vector<Cartridge> &games, const char *name, int mode, int level, int steps, const char *shot,
                int film) {
  Computer computer;
  computer.state += mode * 977 + level * 31;
  Engine engine(&computer);
  const char *language = getenv("GAME_LANGUAGE");
  engine.set_language(language != nullptr ? language : "en");
  memset(shown, 0, sizeof(shown));
  if (!engine.begin(std::vector<Cartridge>(games)))
    return 1;
  const bool menu = strcmp(name, "menu") == 0;
  if (!menu)
    engine.start(name, mode, level);
  Input input{};
  uint32_t state = 777 + mode * 5 + level;
  double part = 0;
  size_t images = 0;
  int count = 0;
  const uint32_t start = computer.micros();
  for (int i = 1; i <= steps; i++, count++) {
    if (!menu && i % 9 == 0)
      random_input(input, state);
    if (!engine.frame(input, 1))
      break;  // the player went back to the menu and left
    part += present(engine);
    images = std::max(images, engine.canvas().image_bytes());
    if (film > 0 && i % film == 0) {
      char path[256];
      snprintf(path, sizeof(path), "%s/%05d.ppm", shot, i / film - 1);
      save(path);
    }
  }
  if (shot != nullptr && film == 0)
    save(shot);
  printf("%-10s mode %d level %d: %4.0f us per frame, %3.0f %% redrawn, Lua %zu KB, pictures %zu KB%s\n", name, mode,
         level, static_cast<double>(computer.micros() - start) / std::max(1, count), part / std::max(1, count) * 100,
         engine.memory_used() / 1024, images / 1024, computer.errors > 0 ? "  ERROR" : "");
  return computer.errors;
}

int main(int count, char **arguments) {
  if (count < 2) {
    fprintf(stderr, "usage: simulator <games> [shot|film <name> <output> [steps] [every]]\n");
    return 2;
  }
  const auto games = load(arguments[1]);
  if (count >= 5) {
    const bool film = strcmp(arguments[2], "film") == 0;
    return play(games, arguments[3], 1, 1, count > 5 ? atoi(arguments[5]) : 600, arguments[4],
                film ? std::max(1, count > 6 ? atoi(arguments[6]) : 2) : 0) > 0;
  }
  int errors = 0;
  for (const auto &game : games) {
    for (int mode = 1; mode <= 3; mode++) {
      for (int level = 1; level <= 3; level++)
        errors += play(games, game.name.c_str(), mode, level, 1500, nullptr, 0);
    }
  }
  return errors > 0;
}
