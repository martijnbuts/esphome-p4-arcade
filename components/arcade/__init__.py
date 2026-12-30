"""Spelkast: Lua-spellen op een LVGL-scherm van 1024x600 met een ESP32-P4, voor 1 of 2 spelers.

De spellen zijn losse bestanden (.lua) op een USB-stick, op een SD-kaart of in de map www van Home Assistant. De
motor staat in engine.cpp, canvas.cpp en kernel.lua, zonder ESPHome, zodat de spellen op een computer te testen zijn. Lua 5.4
(MIT) staat in lua_core.c en lua_part*.h.
"""

from pathlib import Path

import esphome.codegen as cg
import esphome.config_validation as cv
from esphome import automation
from esphome.components import esp32, font, socket, speaker, touchscreen
from esphome.components.esp32.const import VARIANT_ESP32P4
from esphome.components.lvgl.defines import add_lv_use
from esphome.components.mipi_dsi.display import MipiDsi
from esphome.const import (
    CONF_DISPLAY_ID,
    CONF_FONT,
    CONF_ID,
    CONF_ON_OPEN,
    CONF_SPEAKER,
    CONF_URL,
    CONF_VOLUME,
)
from esphome.types import ConfigType

DOMAIN = "arcade"
DEPENDENCIES = ["lvgl", "font", "psram", "speaker", "touchscreen"]

CONF_BUILTIN = "builtin"
CONF_DIRECTORIES = "directories"
CONF_HEADPHONES = "headphones"
CONF_HID_IDS = "hid_ids"
CONF_INCLUDE_GAMES = "include_games"
CONF_LANGUAGE = "language"
CONF_ON_CLOSE = "on_close"
CONF_ON_EXIT = "on_exit"
CONF_ON_LAUNCH = "on_launch"
CONF_PAUSE_TIMEOUT = "pause_timeout"
CONF_TOUCHSCREEN_ID = "touchscreen_id"
CONF_USB_AUDIO_ID = "usb_audio_id"

arcade_ns = cg.esphome_ns.namespace("arcade")
Arcade = arcade_ns.class_("Arcade", cg.Component)

TRIGGERS = {
    CONF_ON_OPEN: ("add_on_open_callback", []),
    CONF_ON_EXIT: ("add_on_exit_callback", []),
    CONF_ON_CLOSE: ("add_on_close_callback", []),
    CONF_ON_LAUNCH: ("add_on_launch_callback", [(cg.std_string, "x")]),
}


# Naast components/ in de repo. Is alleen het component gekopieerd, dan is de map er niet
GAMES = Path(__file__).parents[2] / "games"


def _check_games(config: ConfigType) -> ConfigType:
    if config.get(CONF_INCLUDE_GAMES) and not (GAMES / "index.txt").is_file():
        raise cv.Invalid(f"There are no games in {GAMES}", path=[CONF_INCLUDE_GAMES])
    return config


def _hid_input(value):
    # Alleen nodig voor gamepads; het component hid zit niet in ESPHome zelf
    try:
        from esphome.components.hid import HIDInput
    except ImportError as err:
        raise cv.Invalid("hid_ids needs the component 'hid', see the README (Gamepads)") from err

    return cv.use_id(HIDInput)(value)


def _usb_audio(value):
    # Pas laden als het nodig is: usb_audio neemt usb_host mee
    from esphome.components.usb_audio import USBAudioComponent

    return cv.use_id(USBAudioComponent)(value)


def _use_lvgl_widgets(config: ConfigType) -> ConfigType:
    # Al bij het controleren: LVGL schrijft zijn instellingen misschien voordat to_code() hier aan de beurt is
    add_lv_use("canvas", "image", "label")
    return config


CONFIG_SCHEMA = cv.All(
    cv.Schema(
        {
            cv.GenerateID(): cv.declare_id(Arcade),
            cv.GenerateID(CONF_DISPLAY_ID): cv.use_id(MipiDsi),
            cv.GenerateID(CONF_TOUCHSCREEN_ID): cv.use_id(touchscreen.Touchscreen),
            cv.Required(CONF_FONT): cv.use_id(font.Font),
            # Mappen met .lua-bestanden; de eerste die er is krijgt ook een kopie van wat van de server komt
            cv.Optional(CONF_DIRECTORIES, default=[]): cv.ensure_list(cv.string_strict),
            # Map op een webserver; index.txt daarin noemt de bestandsnamen van de spellen
            cv.Optional(CONF_URL): cv.All(cv.url, socket.consume_sockets(1, "arcade")),
            # Naam: Lua-tekst. Voor tegels die iets anders starten (regel "-- start: naam", zie on_launch)
            cv.Optional(CONF_BUILTIN, default={}): cv.Schema(
                {cv.string_strict: cv.string_strict}
            ),
            # De spellen uit de map games van deze repo meebouwen; een spel met dezelfde naam van url of stick gaat voor
            cv.Optional(CONF_INCLUDE_GAMES): cv.boolean,
            # Taal zolang de speler er in het menu geen gekozen heeft
            cv.Optional(CONF_LANGUAGE, default="en"): cv.one_of("nl", "en", lower=True),
            cv.Optional(CONF_HID_IDS, default=[]): cv.ensure_list(_hid_input),
            cv.Optional(CONF_SPEAKER): cv.use_id(speaker.Speaker),
            # Stereo, 48 kHz; usb_audio_id is het component usb_audio waar speaker op uitkomt
            cv.Optional(CONF_HEADPHONES): cv.Schema(
                {
                    cv.Required(CONF_SPEAKER): cv.use_id(speaker.Speaker),
                    cv.Required(CONF_USB_AUDIO_ID): _usb_audio,
                }
            ),
            cv.Optional(CONF_VOLUME, default="50%"): cv.percentage,
            cv.Optional(
                CONF_PAUSE_TIMEOUT, default="10min"
            ): cv.positive_time_period_milliseconds,
            **{
                cv.Optional(key): automation.validate_automation({}) for key in TRIGGERS
            },
        }
    ).extend(cv.COMPONENT_SCHEMA),
    esp32.only_on_variant(supported=[VARIANT_ESP32P4]),
    _check_games,
    _use_lvgl_widgets,
)

for _action, _call in (("open", "open()"), ("stop", "stop()")):
    automation.register_apply_action(
        f"arcade.{_action}",
        automation.maybe_simple_id({cv.GenerateID(): cv.use_id(Arcade)}),
        automation.ApplyCall(_call),
    )


async def to_code(config: ConfigType) -> None:
    var = cg.new_Pvariable(config[CONF_ID])
    await cg.register_component(var, config)
    text_font = await cg.get_variable(config[CONF_FONT])
    cg.add(var.set_font(text_font))
    cg.add(var.set_display(await cg.get_variable(config[CONF_DISPLAY_ID])))
    cg.add(var.set_touchscreen(await cg.get_variable(config[CONF_TOUCHSCREEN_ID])))
    for name, source in config[CONF_BUILTIN].items():
        cg.add(var.add_builtin(name, source))
    if config.get(CONF_INCLUDE_GAMES, True) and (GAMES / "index.txt").is_file():
        for file in (GAMES / "index.txt").read_text(encoding="utf-8").split():
            source = (GAMES / file).read_text(encoding="utf-8")
            cg.add(var.add_included(file.removesuffix(".lua"), source))
    for path in config[CONF_DIRECTORIES]:
        cg.add(var.add_directory(path))
    if url := config.get(CONF_URL):
        cg.add(var.set_url(url.rstrip("/")))
    if config[CONF_HID_IDS]:
        cg.add_define("USE_ARCADE_HID")
    for hid_id in config[CONF_HID_IDS]:
        cg.add(var.add_hid(await cg.get_variable(hid_id)))
    if headphones := config.get(CONF_HEADPHONES):
        cg.add(
            var.set_headphones(
                await cg.get_variable(headphones[CONF_SPEAKER]),
                await cg.get_variable(headphones[CONF_USB_AUDIO_ID]),
            )
        )
    if speaker_id := config.get(CONF_SPEAKER):
        cg.add(var.set_speaker(await cg.get_variable(speaker_id)))
    cg.add(var.set_language(config[CONF_LANGUAGE]))
    cg.add(var.set_volume(config[CONF_VOLUME]))
    cg.add(var.set_pause_timeout(config[CONF_PAUSE_TIMEOUT]))
    for key, (method, arguments) in TRIGGERS.items():
        for conf in config.get(key, []):
            await automation.build_callback_automation(var, method, arguments, conf)

    esp32.include_builtin_idf_component("esp_driver_ppa")
    esp32.include_builtin_idf_component("esp_http_client")
    esp32.require_certificate_bundle()
    # opendir() en mkdir() voor de map met spellen
    esp32.require_vfs_dir()
