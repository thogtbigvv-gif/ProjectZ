#!/usr/bin/env python3
"""Regenerate every prototype asset: python3 tools/art/build.py

Needs only numpy and Pillow. Output goes to assets/prototype/, which holds nothing
but generated files. After running it, let Godot re-import, then rebuild the baked
scenes with: godot --headless --path . tools/bake/bake.tscn
"""
from multiprocessing import Pool
from pathlib import Path

import characters
import items
import props
import tiles
import ui

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/prototype"

if __name__ == "__main__":
    with Pool() as pool:
        characters.build_all(OUT / "characters", pool=pool)
        props.build_all(OUT / "props", pool=pool)
        items.build_all(OUT / "items", pool=pool)
    tiles.build_all(OUT / "tiles")
    ui.build_all(OUT / "ui", ROOT / "assets/icon", OUT / "fx")
