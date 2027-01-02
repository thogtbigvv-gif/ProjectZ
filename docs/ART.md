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

| Walker | Frames | fps |
| --- | --- | --- |
| idle | 4 | 3 |
| walk | 8 | 6 |
| chase | 8 | 9 |
| attack | 6 | 9 |
| stagger | 4 | 8 |
| death | 6 | 10 |
| climb | 6 | played along the way over the sill |

### The survivor

The sheets to replace are in `characters/survivor/sheets/`, one per action, same cells and rows as above. The game does not load them: `python3 tools/art/build.py characters`
draws them and packs them into `survivor.png` with `atlas.json`, without the empty space around each figure. To pack sheets of your own and leave the drawing out:

```sh
python3 tools/art/characters.py assets/prototype/characters --pack survivor
```

| Action | Frames | When |
| --- | --- | --- |
| idle | 8 | breathing, faster when out of breath |
| start | 3 | the first tenth of a second of walking |
| stroll, walk, jog, run | 8, 10, 8, 10 | by speed: up to 1.25, 2.3, 3.2 m/s, and above |
| stop_l, stop_r | 4 | coming to a stop with the left or right foot in front |
| brake | 5 | out of a run, also before turning back |
| pivot | 4 | turning on the spot |
| crouch | 3 | between standing and crouching, both ways |
| crouch_idle, crouch_walk | 6, 10 | sneaking |
| stoop_walk | 8 | half way down while walking |
| guard, ready, brace | 6 | hands up after a fight: fists and light things, a hammer, two hands |
| guard_walk, ready_walk, brace_walk | 8 | the same while walking |
| lower_guard, lower_ready, lower_brace | 2 | between that and standing at ease |
| jab, cross, hook | 6, 7, 6 | the three punches; frames 2, 3 and 2 land |
| shove | 6 | frame 2 lands |
| stab, swing, swipe, chop | 7, 8, 8, 9 | knife; hammer and pan; pipe, crowbar and plank; axe. Frames 2, 3, 3 and 4 land |
| stab_back, swing_back, swipe_back | 6 | the second blow, which begins where the first one ends; frame 2 lands. There is none for the axe |
| hurt, hurt_back | 4 | hit from the front, from behind |
| dodge, backstep, sidestep_l, sidestep_r | 6 | by direction |
| death | 10 | |
| push, pull | 5 | a door, from the side it swings away from or towards; any other handle |
| take, low_reach | 6, 5 | picking up, standing or already crouched. In all four, frame 2 has the hand there |
| to_shiver, shiver | 2, 8 | standing in the cold: from foot to foot, rubbing the arm |
| glance | 12 | after a while of standing at ease: over one shoulder, then the other |
| to_look, look | 2, 4 | bent over a note or a keepsake |
| to_search, search | 2, 8 | hands in a cupboard |
| to_kneel, kneel, search_low | 3, 4, 8 | at the stove and beside Nomin; searching a box or something on the ground |
| to_peer, peer | 2, 8 | close to a window |
| to_pry, pry | 2, 8 | the crowbar in a door |
| to_work, work | 2, 8 | building and repairing |
| limp | 10 | walking with less than 30 health: the right leg is spared, and the step is shorter |
| to_winded, winded | 2, 8 | standing while exhausted: hands on the thighs |
| to_nurse, nurse | 2, 6 | standing with less than 30 health: an arm around the ribs |
| to_weary, weary | 2, 8 | standing while tired: head and shoulders hang |
| to_eat, eat; to_drink, drink; to_treat, treat | 2, 8; 2, 8; 2, 6 | food, drink, a wound on the forearm. What he holds is not drawn |
| use_low | 8 | eating and drinking while crouched; `to_kneel` leads into it |
| to_sit, sit; to_lie, lie | 3, 4; 3, 4 | resting. The code moves the picture onto the seat (`RestSpot`) |

- **Steps:** a foot comes down in the first frame of a cycle (right) and in the middle (left). `stride` in `sheet.json` says how many metres one cycle covers. If yours covers more
  or less, change the number, or the feet will slide.
- **Blows:** `hit` in `sheet.json` says which frame lands. The game shows it in the moment of the hit.
- **Gestures:** `hit` also says in which frame of a gesture the hand is there; the door moves in that moment. `to_*` leads into a pose, and backwards out of it.
- **Items choose their movement:** `posture` in `UsableProperties` names it (`eat`, `drink`, `treat`, `kneel`, `work` ...).
- **Mouth:** `mouth` in `sheet.json` says how many metres ahead of the feet and above the ground it is. The breath begins there.
- `tools/art/survivor_outfit.py` holds what he looks like: his clothes, what he can put on, his wounds.
- `tools/art/survivor_moves.py` holds the poses: where hips, hands and feet are, and `survivor_hands.py` those for using things. Knees and elbows follow.
  `tests/film.tscn` films them in the game.

The sister (`characters/sister/`) uses the same cells and rows. She is about 36 px tall: idle, walk, run, sit, read, draw, play, perch (on a chair), eat, sleep, hide, sweep, wave, jump, yawn. Frames
and speeds are in her `sheet.json`.

- **How she is:** idle, walk and sit exist three times: as they are, `_cold` (a blanket round her shoulders, shivering) and `_low` (head and shoulders down). `Sister.bearing` chooses.
- **The two of them:** `embrace` and `nestle` exist for her and for him, and `PAIRS` in `characters.py` says how far apart and how turned they are. Each sheet leaves out what the other one covers, so the two fit
  together however they are sorted, as long as she stands exactly where `sheet.json` says. Where one is cut off by the other the alpha is 254 instead of 255: `moonlit.gdshader` draws no edge of light there. Final art has to keep to that, or have both on one sheet.

#### What lies over him

`characters/survivor/` wears only his own clothes: beanie, teal jacket, jeans, boots. Everything that depends on his state is a sheet of its own on top, with the same actions,
directions and frames, one atlas (`<look>.png`, `<look>.json`) per look:

| Folder | Looks | Cells |
| --- | --- | --- |
| `held/` | blade, hammer, pan, club (steel pipe), crowbar, plank, axe, flashlight | 96x96, feet at (48, 74), because a raised axe does not fit into 64. Only the actions it is used in |
| `worn/` | rucksack, hiking_pack; fur_hat, hard_hat; leather_jacket, winter_deel | 64x64 like the body. All actions, but no bag in `lie` and `to_lie` |
| `worn/` | wound_arm, bandage, bandage_soaked (left forearm); wound_leg (right thigh) | the same |

- They contain **only the pixels that can be seen** in a picture of everything together, so **a new survivor needs new ones too.** `python3 tools/art/characters.py <folder> <look> ...`
  draws single ones again, as long as the sheets of the survivor are in the same folder.
- An item names its sheet: `look` in `WeaponProperties` or `WearableProperties`.
- **Alpha 254 instead of 255** marks the pixels where cloth begins in the middle of the body. `fx/moonlit.gdshader` lights the upper and left edge of a figure in the dark, and those are no edges.
  Without them a sleeve gets a bright line at night; nothing else happens.

If you change a frame count of the walker or the sister, edit `sheet.json` beside the PNGs and re-bake. The survivor's is written from `MOVES` in `survivor_moves.py`.

## Tiles and props

- `tiles/ground.png`, `snow_overlay.png`, `decals.png`: 64x32 cells.
- `tiles/snow_mask.png`: white where the ground atlas and, below it, the snow overlay show snow. Footprints appear only there. `build.py tiles` writes it along with the
  other two; **whoever paints new ground has to paint a new mask.** Godot imports it as a `BitMap`.
- **`world.png` is what the game shows of walls and props.** It is put together from the single pictures in `tiles/pictures/` and `props/pictures/`. Replace one of those, keep its size,
  then run `python3 tools/art/build.py sheet` and import. Godot does not see the single ones (`.gdignore`).
- `tiles/pictures/walls.png`: the layout is in `tiles.json`.
- `props/pictures/*.png`: `props.json` holds each anchor, footprint and place on the sheet; `*_shadow.png` is drawn on the ground below.
- `props/pictures/*_open.png`: the same thing with its doors, lid or drawers open, from the same model (`with_open` in `prop_kit.py`). It has no shadow of its own. A new one needs no code: the baker finds it by its name.
- `props/pictures/door_*_half.png`: the leaf on its way, shown for a moment between open and closed. `door_*_w_half` is seen edge-on.

- `tools/art/prop_kit.py` holds the shared parts; the props themselves are in `props.py`, `props_homes.py` and `props_street.py`.
  `["id", x, y]` in `tools/bake/blueprints.gd` places one, `CONTAINERS` in `tools/bake/prop_baker.gd` makes it searchable.
- `tools/art/props_block.py`: what belongs to the block and its flats: stairs, mailboxes, radiators, balconies with things on them, sheets, prams, suitcases, the radio of the fifth floor. The facade with its concrete panels is in `tiles.py`.
- `props/pictures/ger_*.png`: a ger consists of the closed tent (`ger_a`, `ger_b`), the far wall from inside, the near wall cut low, and the floor.
- `fx/flame_*.png`, `embers.png`: frames side by side; the widths are in `FLAMES` in `tools/bake/art_baker.gd`.
- `fx/snow_*.png`: tiles whose edges match. `fx/frost.png` covers the screen when the survivor freezes.
- `fx/footprints.png`: 24x24 px cells. Columns are 16 directions clockwise from east, rows are shallow, deep, deepest and the foot a zombie drags. Half transparent, so that they darken whatever snow they are in.
- `fx/light_*.png`: white with stepped alpha, the shape of a light.
- The light of a street lamp is `fx/light_pool.png` on the ground, and the same picture small and faint as a halo at the top. See `_street_lamp()` in `tools/bake/prop_baker.gd`.
- `audio/*.wav`: `<event>_<number>.wav`. A `.tres` in `data/sounds/` lists the variants of an event.

- `tools/art/props_fine.py`, `props_fort.py` and the like: what is built at home. `*_stripped.png`: what is left of something that was taken apart (`with_stripped`).

- `items/*.png`: 32x32 px per grid cell, so a 1x3 weapon is 32x96. The file name is the item ID.

- `ui/works/*.png`: 24x24, the works at the bench and the repairs (`mend_*`), from `tools/art/works.py`. A `HomeUpgrade` names its own.

- `ui/nomin_faces.png`, `ui/temuulen_faces.png`: their faces, 48x48. A row for every expression (`SisterFace.EXPRESSIONS`, `HeroFace.EXPRESSIONS`), and three columns: eyes open, blinking, mouth open. From `tools/art/portraits.py`.

- `ui/together/*.png`: 24x24, a picture for every entry of her panel, named like the entry; `bone_*.png` (28x20) the four sides of an ankle bone, `racer_*.png` the two dyed ones on the course. From `tools/art/together.py`.

### The great cold

- `tools/art/props_base.py`: barrel and tank, kitchen rail, brick cooking place, jar shelves, medicine chest and stand, parts cabinet, and the curtains and quilted leaves of the inner doors (`felt_drape_*`, `quilt_drape_*`; names with `door_` are kept for real doors).
- `tools/art/props_winter.py`: snow for the roof (same origin as the roof; the chimney is left out with `gaps`), drifts against walls that run along x or y, the heap before the door, ferns of ice on the windows in two steps, white walls of the store room, and the wood rack.
- `fx/snow_rise.png` tells in which order the ground disappears: dark first. Every grey has to be equally common, or the snow does not rise evenly. The snow itself is the full tile of the snow overlay.
- Where they stand: `blueprints.gd`, `upgrades` named `winter` (1 to 3 by depth of the snow), `frost` and `hoar`.

## Logo and icons of the app

Not temporary. `tools/art/brand/sheet.jpg` is the logo as it was given, 1344x756 px, with four versions on one dark ground.
`python3 tools/art/logo.py` takes the ground away and makes from it:

| File | Size | Where |
| --- | --- | --- |
| `assets/logo/logo.png` | 968x620 | Title screen. Without the line below it, which the game writes in its own language |
| `assets/logo/loading.png` | 1280x720 | Shown by the engine while the game loads. Its ground is `boot_splash/bg_color`, so no edge is seen on a wider screen |
| `assets/icon/icon_256.png`, `icon_192.png` | | Windows, and Android before version 8 |
| `assets/icon/adaptive_*.png` | 432x432 | Android: front, ground, and one colour for themed icons. Everything stays within 142 px of the middle, because the phone cuts its own shape |
| `docs/logo.png` | 1280x480 | Readme |

For a new sheet, change the boxes at the top of the script. A larger picture or one with a transparent ground would be sharper: on this
one the emblem is only 210 px wide. This is the only picture in the game that is not of hard pixels: it is drawn smoothly
(`texture_filter` of its node, mipmaps in its import settings).

The sign above the mountains is the Soyombo, the national symbol of Mongolia. Before the game is sold or the logo registered, somebody should look up
what the law allows.

## Interface icons

Not pixel art, and not in `assets/prototype/`: `assets/ui/icons/*.svg`, 24x24, white on nothing, one file for each. They are imported at four times their size with mipmaps
(`svg/scale=4`, `mipmaps/generate=true`; set both for a new one) and tinted by the game (`Mark`). One icon stands for one thing everywhere: gauges and troubles, kinds of items, skills, deeds, buttons.
Run, dodge and crouch must be told apart by their outline alone.

Plates, bars, rings, the buttons on the glass and the *alkhan khee* under a title are no files at all: `ui/smooth.gd` draws them. Their colours are in `ui/theme.tres` and `ui/ui_style.gd`.

**`ui/temuulen_faces.png` is final.** Do not redraw it, do not change it, and do not run `portraits.py` with other values. `test_design` knows its check sum.

## Commands

```sh
python3 tools/art/build.py                          # regenerate all prototype art (numpy, Pillow)
python3 tools/audio/build.py                        # regenerate all prototype sounds (numpy)
godot --headless --path . --import
godot --headless --path . tools/bake/bake.tscn      # rebuild the scenes made from it
```

`build.py` overwrites everything in `assets/prototype/`. Put final art in another folder, such as
`assets/art/`, and point the resource or the baker at it.
