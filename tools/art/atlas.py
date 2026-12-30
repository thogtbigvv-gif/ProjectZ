"""Packs many small frames into one texture. Empty margins are not stored: a character sheet
is mostly air, and every pixel of it would cost memory on a phone."""
from __future__ import annotations

from PIL import Image

GAP = 1


def pack(frames: list[Image.Image], width: int) -> tuple[Image.Image, list[list[int]]]:
    """The atlas, and for each frame [x, y, w, h, left, top]: its place in the atlas and in its cell."""
    boxes = [im.getbbox() or (0, 0, 1, 1) for im in frames]
    places: dict[bytes, tuple[int, int]] = {}
    result: list[list[int]] = [[]] * len(frames)
    x = y = shelf = 0
    cut = []
    for i in sorted(range(len(frames)), key=lambda i: (boxes[i][1] - boxes[i][3], i)):
        box = boxes[i]
        piece = frames[i].crop(box)
        w, h = piece.size
        key = b"%d %d " % piece.size + piece.tobytes()
        if key not in places:
            if x + w > width:
                x, y, shelf = 0, y + shelf + GAP, 0
            places[key] = (x, y)
            cut.append((piece, x, y))
            x, shelf = x + w + GAP, max(shelf, h)
        result[i] = [*places[key], w, h, box[0], box[1]]
    atlas = Image.new("RGBA", (width, y + shelf))
    for piece, at_x, at_y in cut:
        atlas.paste(piece, (at_x, at_y))
    return atlas, result
