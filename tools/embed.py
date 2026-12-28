#!/usr/bin/env python3
"""Turns components/arcade/kernel.lua into kernel_lua.h. Run this after every change to kernel.lua."""

from pathlib import Path

HERE = Path(__file__).resolve().parent.parent / "components" / "arcade"
PART = 15000  # compilers only guarantee 64 KB for one string literal; shorter parts are easy to diff

text = (HERE / "kernel.lua").read_text(encoding="utf-8")
parts, start = [], 0
while start < len(text):
    end = len(text) if start + PART >= len(text) else text.rindex("\n", start, start + PART) + 1
    parts.append(text[start:end])
    start = end
body = "\n".join(f'    R"KERN({part})KERN"' for part in parts)
(HERE / "kernel_lua.h").write_text(
    "#pragma once\n// Gemaakt met tools/embed.py uit kernel.lua\n"
    f"static const char *const KERNEL_LUA =\n{body};\n",
    encoding="utf-8",
)
