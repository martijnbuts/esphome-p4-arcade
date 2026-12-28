#pragma once

#include <cstddef>
#include <cstdint>
#include <string>

#include <esp_http_client.h>

namespace esphome::arcade {

/// Haalt bestanden op bij één webserver (http of https) en houdt de verbinding daarbij open. Voor in een eigen taak.
class Web {
 public:
  ~Web() { this->close(); }
  /// Geeft de HTTP-code, of -1 zonder (heel) antwoord; body is dan leeg
  int get(const std::string &url, std::string &body, size_t limit);
  void close();

 protected:
  esp_http_client_handle_t client_{nullptr};
};

}  // namespace esphome::arcade
