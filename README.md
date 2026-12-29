# ESP32-P4 arcade for ESPHome

Twenty games for one or two players on an ESP32-P4 touch screen, as an ESPHome component. They are written in Lua and
drawn at the full 1024×600 with smooth edges, light and shadow. The dashboard, Home Assistant and OTA updates keep
working next to it.

![A few of the games](docs/images/demo.gif)

The menu and all games are in **English and Dutch**. Switch with the EN/NL button in the menu, or X on a gamepad; the
screen remembers it.

## What you get

- **20 games:** falling blocks, bombs, draughts, gold digging, a platformer, jewels, artillery, a dungeon, a maze, light
  cycles, a moon lander, asteroids, a space shooter, snakes, brick breaking, tanks, tower defence, football, beach
  volleyball and racing.
- **Touch, USB keyboard and mouse, or gamepads.** Two players can share one keyboard. With gamepads, whoever presses a
  button first is player 1.
- **Add a game without flashing.** Games are loose files, read from Home Assistant, a USB stick or an SD card.
- **A game cannot break the screen.** A mistake or an endless loop stops only that game, and the menu shows the message.
- **Records** are kept in flash.

![All games](docs/images/overview.jpg)

## Hardware

Made for and tested on the [Waveshare ESP32-P4-WIFI6-Touch-LCD-7B](https://www.waveshare.com/wiki/ESP32-P4-WIFI6-Touch-LCD-7B).
Another board can work if it has an ESP32-P4 with PSRAM and a 1024×600 `mipi_dsi` display in RGB565. Other
resolutions are refused at start-up.

Games use up to about 8 MB of PSRAM for pictures, and 72 KB of internal memory for the strips. If that is not free,
the strips go to PSRAM, which is slower.

## Install

1. Copy [`example.yaml`](example.yaml), or take the `external_components`, `speaker` and `arcade` blocks from it.
2. Copy the files in [`games/`](games) to `/config/www/games` in Home Assistant, including `index.txt`. That file lists
   the names, one per line.
3. Set `url:` to `http://<your Home Assistant>:8123/local/games`.
4. Install, and press the *Open arcade* button in Home Assistant.

If there is a USB stick or SD card, the screen keeps a copy there, so that the games also start without a network.

> `/local/` in Home Assistant can be read without a login. Only put games there.

### Options

| Option | Meaning |
| --- | --- |
| `font` | Font for the messages while loading. Required |
| `url` | Folder on a web server with the games and `index.txt` |
| `directories` | Folders on a stick or card with `.lua` files |
| `language` | `en` (default) or `nl`, until the player picks a language in the menu |
| `hid_ids` | Only for gamepads, see [below](#keyboard-mouse-and-gamepads) |
| `speaker`, `volume` | Mono speaker at 22050 Hz; put a `resampler` in between |
| `headphones` | `speaker` and `usb_speaker`: a USB headset gets the sound while it is plugged in |
| `pause_timeout` | How long a game waits when another page is in front of it. Default 10 minutes |
| `builtin` | Extra tiles in the menu; one with `-- start: name` calls `on_launch` |
| `on_open`, `on_close`, `on_exit`, `on_launch` | Triggers. Show your own page again in `on_exit` |

Actions: `arcade.open` and `arcade.stop`.

### Keyboard, mouse and gamepads

**Keyboard and mouse** work with `usb_hid` from [esphome#24793](https://github.com/esphome/esphome/pull/24793), a pull
request for ESPHome. `example.yaml` takes it from there with `github://pr#24793`. The triggers of `usb_hid` pass
everything on to the arcade: `key()`, `mouse_move()` and `mouse_button()`. Any other source of key codes (HID usage page
*Keyboard*) can call the same functions.

| | One player | Two players on one keyboard |
| --- | --- | --- |
| Move | Arrows or WASD | WASD · arrows |
| A | Space or Enter | Space · Enter |
| B | Shift | Left Shift · right Shift |
| X, Y | Q, E or right Ctrl, `/` | Q, E · right Ctrl, `/` |
| Pause | Esc or P | Esc or P |

**Gamepads** are not in ESPHome or in that pull request. [`examples/gamepads.yaml`](examples/gamepads.yaml) adds them
with the components from [p1ngb4ck](https://github.com/p1ngb4ck/esphome) and
[martijnbuts/usb](https://github.com/martijnbuts/usb), which replace `usb_host` and `usb_hid`.

## How it is fast enough

Two times the resolution is four times the pixels, and PSRAM is slow. The component does not draw into a frame buffer
in PSRAM at all:

1. A game calls drawing functions in units of 512×300. The engine only writes down *what* to draw, in a list for each
   strip of 12 rows.
2. Every strip has 8 cells. A cell has a hash of everything that touches it. Same hash as in the previous frame: skip it.
   If something covers a whole strip, all that was below it is dropped from the list.
3. Both cores take the next strip that changed and draw it in fast internal memory.
4. The PPA (the pixel hardware of the P4) copies it to the panel while the core already works on the next one.

Measured on the Waveshare screen at 360 MHz, averages over 10 seconds:

| Game | Frames/s | Game logic | Drawing | Redrawn |
| --- | --- | --- | --- | --- |
| Football | 60 | 2.0 ms | 4.2 ms | 9 % |
| Asteroids | 60 | 2.5 ms | 9.9 ms | 22 % |
| Dungeon | 60 | 3.7 ms | 8.2 ms | 26 % |
| Space shooter | 60 | 1.9 ms | 11.1 ms | 32 % |

While the whole picture scrolls, the frame rate drops for a moment. The game itself always runs at 60 steps per second.

## Make a game

See [`docs/making-games.md`](docs/making-games.md). A game is a single file, and you can run it on your computer:

```sh
cd simulator
make
./simulator ../games shot race race.ppm    # picture of a game
make test                                  # all games, modes and levels with random input
```

## Good to know

- Tested with ESPHome 2027.1.0-dev and ESP-IDF 6.1.1, on a screen with a larger configuration and the components from
  `examples/gamepads.yaml`. `example.yaml` and `examples/gamepads.yaml` have been compiled, but not run as they are.
- The component reads a protected member of `mipi_dsi` to reach the panel memory. A change in ESPHome can break that.
- Comments in the source are in Dutch, and so are the texts in the code; `translations` in each game holds the English.

## Licence and thanks

[MIT](LICENSE). It contains [Lua 5.4](https://www.lua.org) (MIT), letters from
[DejaVu Sans](https://dejavu-fonts.github.io) (free licence) and the DB32 palette by DawnBringer. See
[`THIRD_PARTY.md`](THIRD_PARTY.md).
