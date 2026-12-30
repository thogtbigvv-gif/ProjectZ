"""The one sheet with everything that stands in the world: the walls and all the props.

What shares a texture is drawn together, and what stands in a street is sorted by depth, so that a
wall is followed by a balcony, a car and another wall. With a picture for each of them that was a
draw call for each of them.

The game loads only the sheet. The single pictures are what it is made of, and what an artist
replaces: `python3 tools/art/build.py sheet` puts them together again.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

import atlas

PICTURES = "pictures"
## Props on the left, walls beside them.
PROPS_WIDTH = 1024
## What every phone can show.
LARGEST = 2048


def build(out: Path):
    props_path = out / "props/props.json"
    props = json.loads(props_path.read_text())
    keys = [(name, suffix) for name in props for suffix in ("", "_shadow") if "origin" + suffix in props[name]]
    pictures = [Image.open(out / "props" / PICTURES / f"{name}{suffix}.png").convert("RGBA") for name, suffix in keys]
    stock, places = atlas.pack(pictures, PROPS_WIDTH)
    for (name, suffix), place in zip(keys, places):
        props[name]["place" + suffix] = place[:4]
    walls = Image.open(out / "tiles" / PICTURES / "walls.png").convert("RGBA")
    size = (PROPS_WIDTH + walls.width, max(stock.height, walls.height))
    assert max(size) <= LARGEST, f"{size}: too large for some phones"
    sheet = Image.new("RGBA", size)
    sheet.paste(stock, (0, 0))
    sheet.paste(walls, (PROPS_WIDTH, 0))
    sheet.save(out / "world.png", optimize=True)
    props_path.write_text(json.dumps(props, indent=1) + "\n")
    print("sheet", *size)
