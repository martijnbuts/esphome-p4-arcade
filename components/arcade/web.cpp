#include "web.h"

#include <esp_crt_bundle.h>

namespace esphome::arcade {

static constexpr int TIMEOUT_MS = 6000;

void Web::close() {
  if (this->client_ != nullptr)
    esp_http_client_cleanup(this->client_);
  this->client_ = nullptr;
}

int Web::get(const std::string &url, std::string &body, size_t limit) {
  body.clear();
  if (this->client_ == nullptr) {
    esp_http_client_config_t config = {};
    config.url = url.c_str();
    config.timeout_ms = TIMEOUT_MS;
    config.keep_alive_enable = true;
    config.crt_bundle_attach = esp_crt_bundle_attach;
    this->client_ = esp_http_client_init(&config);
    if (this->client_ == nullptr)
      return -1;
  } else if (esp_http_client_set_url(this->client_, url.c_str()) != ESP_OK) {
    return -1;
  }
  if (esp_http_client_open(this->client_, 0) != ESP_OK) {
    this->close();
    return -1;
  }
  const int64_t length = esp_http_client_fetch_headers(this->client_);
  const int code = esp_http_client_get_status_code(this->client_);
  char part[1024];
  int got = -1;
  if (length <= static_cast<int64_t>(limit)) {
    while ((got = esp_http_client_read(this->client_, part, sizeof(part))) > 0 && body.size() <= limit)
      body.append(part, got);
  }
  // Afgebroken onderweg: geen half bestand teruggeven
  if (got != 0 || !esp_http_client_is_complete_data_received(this->client_)) {
    body.clear();
    this->close();
    return -1;
  }
  return code;
}

}  // namespace esphome::arcade
