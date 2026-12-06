#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Rasterise the KARA logo into the PNG the README falls back to.

The logo is an SVG, which GitHub renders in the README. The PNG is the
fallback for the places that do not render SVG — a marketplace page, an
email, a chat app. It is the same drawing, just flattened.

    python3 tools/make_logo_png.py

The badge version (docs/logo.svg) is used because it carries its own dark
background, so it stays readable in both a light and a dark theme.
"""

from __future__ import annotations

import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

SOURCE = ROOT / "docs" / "logo.svg"
TARGET = ROOT / "docs" / "logo.png"

# The width the logo is drawn at. The PNG is twice this, so it stays sharp on
# a high-density screen.
WIDTH = 840

CHROME_CANDIDATES = [
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
]


def find_chrome() -> str:
    for path in CHROME_CANDIDATES:
        if pathlib.Path(path).exists():
            return path
    raise SystemExit("Chrome was not found — install it, or add its path to CHROME_CANDIDATES.")


def main() -> int:
    if not SOURCE.exists():
        raise SystemExit(f"{SOURCE} is missing")

    chrome = find_chrome()
    page = ROOT / "docs" / ".logo-render.html"
    page.write_text(
        '<html><body style="margin:0;background:transparent">'
        f'<img src="{SOURCE.resolve().as_uri()}" width="{WIDTH}">'
        "</body></html>",
        encoding="utf-8",
    )
    try:
        subprocess.run(
            [
                chrome,
                "--headless",
                "--disable-gpu",
                "--no-sandbox",
                "--default-background-color=00000000",
                f"--window-size={WIDTH},240",
                f"--screenshot={TARGET.resolve()}",
                page.resolve().as_uri(),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    finally:
        page.unlink(missing_ok=True)

    print(f"{TARGET.name} written — {TARGET.stat().st_size:,} bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
