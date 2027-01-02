#!/usr/bin/env python3
"""Regenerate every prototype asset: python3 tools/art/build.py [part ...]

Parts: characters props items tiles ui sheet logo. Without any, all of them. "sheet" only puts the pictures
of props and walls together again, for those who have drawn one of them by hand.

Needs only numpy and Pillow. Output goes to assets/prototype/, which holds nothing
but generated files, and that of "logo" to assets/logo/ and assets/icon/. After running it, let Godot re-import, then rebuild the baked
scenes with: godot --headless --path . tools/bake/bake.tscn
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import characters
import footprints
import items
import logo
import props
import sheet
import tiles
import portraits
import together
import ui
import works

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/prototype"

if __name__ == "__main__":
    parts = set(sys.argv[1:]) or {"characters", "props", "items", "tiles", "ui", "sheet", "logo"}
    with Pool() as pool:
        if "characters" in parts:
            characters.build_all(OUT / "characters", pool=pool)
        if "props" in parts:
            props.build_all(OUT / "props", pool=pool)
        if "items" in parts:
            items.build_all(OUT / "items", pool=pool)
    if "tiles" in parts:
        tiles.build_all(OUT / "tiles")
        footprints.sheet().save(OUT / "fx/footprints.png", optimize=True)
        tiles.snow_rise().save(OUT / "fx/snow_rise.png", optimize=True)
    if "ui" in parts:
        works.build_all(OUT / "ui/works")
        together.build_all(OUT / "ui/together")
        portraits.build(OUT / "ui")
        ui.build_all(OUT / "fx")
    if parts & {"props", "tiles", "sheet"}:
        sheet.build(OUT)
    if "logo" in parts:
        logo.build()
