#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Render the generated HTML into the PDF that goes to the customer.

Headless Chrome prints the page to PDF. The page size and the margins are in
`style.css`; this script only drives the browser and checks the result.

    python3 render.py            # both guides
    python3 render.py quickstart # just the quick start

The fonts are the ones in assets/fonts, referenced by style.css, so Chrome
picks them up from the file system — no web font is fetched.
"""

from __future__ import annotations

import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent

# Where Chrome lives. Checked in order; the first one that exists is used.
CHROME_CANDIDATES = [
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
]

# (the HTML file, the PDF file)
DOCUMENTS = [
    ("guide.html", "kara.pdf"),
    ("quickstart.html", "kara-quickstart.pdf"),
]


def find_chrome() -> str:
    for path in CHROME_CANDIDATES:
        if pathlib.Path(path).exists():
            return path
    raise SystemExit(
        "Chrome was not found. Install Google Chrome, or add its path to "
        "CHROME_CANDIDATES in this script."
    )


def render(chrome: str, html: pathlib.Path, pdf: pathlib.Path) -> None:
    url = html.resolve().as_uri()
    subprocess.run(
        [
            chrome,
            "--headless",
            "--disable-gpu",
            "--no-sandbox",
            "--no-pdf-header-footer",
            f"--print-to-pdf={pdf.resolve()}",
            url,
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    size = pdf.stat().st_size
    print(f"{pdf.name} written — {size:,} bytes")


def main() -> int:
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    chrome = find_chrome()
    for html_name, pdf_name in DOCUMENTS:
        if wanted and wanted not in html_name:
            continue
        html = ROOT / html_name
        if not html.exists():
            print(f"{html_name} is missing — run the build script first")
            continue
        render(chrome, html, ROOT / pdf_name)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
