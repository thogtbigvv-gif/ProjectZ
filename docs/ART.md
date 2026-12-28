# Replacing the prototype art

Everything in `assets/prototype/` is temporary. Keep the file name and layout and the game picks
up the new image without code changes.

## Rules

- 64x32 px isometric tiles, light from the upper left, 1 m = 32 px across.
- An adult is about 48 px tall, one storey is 72 px.
- Hard pixels only: no anti-aliasing, no scaling.
- The palette is in `tools/art/palette.py`: muted, cold, with rust, blood and signs as accents.

## Characters

One PNG per action, 64x64 px cells. Each **column** is a frame and each **row** a direction, top to bottom:
E, SE, S, SW, W, NW, N, NE. The feet stand on pixel (32, 54) of every cell.

| Survivor | Frames | fps | | Walker | Frames | fps |
| --- | --- | --- | --- | --- | --- | --- |
| idle | 4 | 4 | | idle | 4 | 3 |
| walk | 8 | 10 | | walk | 8 | 6 |
| run | 8 | 13 | | chase | 8 | 9 |
| shove | 5 | 14 | | attack | 6 | 9 |
| hurt | 3 | 10 | | stagger | 4 | 8 |
| death | 6 | 9 | | death | 6 | 10 |
| swing | 6 | 12 | | | | |

The sister (`characters/sister/`) uses the same cells and rows. She is about 36 px tall: idle, walk, run, sit, read, draw, play, perch (on a chair), eat, sleep, hide, hug, sweep. Frames
and speeds are in her `sheet.json`.

`characters/held/*.png` holds the weapon in the survivor's hand: one sheet per look (blade, hammer, club, axe, flashlight) with
all actions side by side in the order given in `sheet.json`. It contains only the pixels that the body does not cover,
so a new survivor needs new sheets too.

If you change a frame count, edit `sheet.json` beside the PNGs and re-bake.

## Tiles and props

- `tiles/ground.png`, `snow_overlay.png`, `decals.png`: 64x32 cells.
- `tiles/walls.png`: the layout is in `tiles.json`.
- `props/*.png`: `props.json` holds each anchor and footprint; `*_shadow.png` is drawn on the ground below.

- `tools/art/prop_kit.py` holds the shared parts; the props themselves are in `props.py`, `props_homes.py` and `props_street.py`.
  `["id", x, y]` in `tools/bake/blueprints.gd` places one, `CONTAINERS` in `tools/bake/prop_baker.gd` makes it searchable.
- `props/ger_*.png`: a ger consists of the closed tent (`ger_a`, `ger_b`), the far wall from inside, the near wall cut low, and the floor.
- `fx/flame_*.png`, `embers.png`: frames side by side; the widths are in `FLAMES` in `tools/bake/art_baker.gd`.
- `fx/snow_*.png`: tiles whose edges match. `fx/frost.png` covers the screen when the survivor freezes.
- `fx/light_*.png`: white with stepped alpha, the shape of a light.
- `audio/*.wav`: `<event>_<number>.wav`. A `.tres` in `data/sounds/` lists the variants of an event.

- `items/*.png`: 32x32 px per grid cell, so a 1x3 weapon is 32x96. The file name is the item ID.

## Commands

```sh
python3 tools/art/build.py                          # regenerate all prototype art (numpy, Pillow)
python3 tools/audio/build.py                        # regenerate all prototype sounds (numpy)
godot --headless --path . --import
godot --headless --path . tools/bake/bake.tscn      # rebuild the scenes made from it
```

`build.py` overwrites everything in `assets/prototype/`. Put final art in another folder, such as
`assets/art/`, and point the resource or the baker at it.
