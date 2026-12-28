# Architecture

How the prototype is put together, and why. Code comments cover the details.

## Three spaces

`core/iso.gd` is the only file that knows the projection.

| Space | Unit | Used for |
| --- | --- | --- |
| Screen | pixels | node positions, physics shapes, drawing |
| Ground | metres | speeds, ranges, angles, all AI decisions |
| Tile | cells | level layout; +x runs down-right, +y runs down-left |

A 64x32 tile has sides of √2 m. One metre is 32 px across the screen, 16 px down it and about
28 px up it. Without ground space a character would cover ground twice as fast going up the
screen as going sideways, and zombie view cones would be squashed.

**Consequence:** never compare or normalise raw pixel offsets. Use `Iso.distance` and `Iso.direction`.

## Movement

`IsoBody` moves a `CharacterBody2D` by a ground velocity and slides along walls in ground space.
Godot's own `move_and_slide` slides in pixels, which changes the speed along isometric walls.

`Facing` turns a direction into one of eight, with 6° of hysteresis so that the sprite does not
flicker between two directions.

## Input

```
keyboard, mouse ─┐
                 ├─> InputMap actions ─> PlayerInput ─> Player
touch controls ──┘
```

Touch controls only press actions. The player code does not know which platform it runs on, so
both platforms share all gameplay.

- The joystick converts the thumb's screen direction to a ground direction first. Godot 4.7 added
  a `VirtualJoystick` node, but it passes on the raw screen direction.
- Godot also reports touches as fake mouse clicks. `PlayerInput` ignores those; otherwise every tap would shove.

## Zombies

One scene, one script, one `ZombieConfig` resource per type.

```
Idle <-> Roam ──sees or hears──> Chase <-> Attack
           ^                       │ loses the player
           └──── gives up ──── Search      Stagger (when shoved)
```

- Each state is a small object in `entities/zombie/states/`.
- `ZombiePerception` holds what the zombie *believes*: a cone of vision with line of sight,
  awareness that builds up faster at close range, and the last place it saw or heard something.
- Hearing goes through the `NoiseBus` autoload. Walls and closed doors muffle a noise.

What keeps large groups cheap:

- A zombie decides 8 times a second, or twice a second when it is more than 24 m away.
  Decisions are staggered. Only movement runs every physics frame.
- Path queries share one queue: 6 per frame for everybody. Before that, 200 zombies hearing
  the same noise froze the game for 194 ms.

## Walls and depth sorting

- Walls stand on tile **edges**, not in cells, so rooms have thin walls and any size.
- Wall tiles use a half-size grid (32x16). A wall piece one full tile long cannot be sorted
  correctly against somebody standing at its far end; half a tile can.
- Long objects such as cars and beds are cut into vertical slices that sort separately (`DepthSlicedSprite2D`).
- A building has three views. *Outside* shows everything. *Inside* hides the upper storeys and
  the near walls. *Behind* makes it see-through. Hidden walls still block.
- Upper storeys and wall stubs use `walls_visual.tres`, the same tiles without physics. Turning
  collision off on a layer is not enough: the navigation baker still reads its polygons.

## Collision layers

| Layer | Used by |
| --- | --- |
| World | walls, furniture, vehicles; the navigation mesh is baked from this one |
| Player, Zombie | characters |
| Interactable | areas the player can use |
| Sight | what blocks view and muffles sound; low objects are left out |
| Door | closed doors. Not in *World*, so paths lead through doors |

## Scaling

The design size is 640x360, scaled up. Screens with another shape see more of the world, on the sides
or above and below; nothing is stretched. Zoom snaps to whole device pixels per art pixel, so pixels stay square and even.
The UI keeps clear of notches and rounded corners (`ui/screen_area.gd`).

## Generated content

```
tools/art (Python)  ──> assets/prototype/*.png
tools/bake (Godot)  ──> TileSets, SpriteFrames, prop, building and district scenes
```

The results are ordinary Godot files and are committed, so nobody needs Python to run or edit the game.
Re-baking **overwrites** the baked scenes. Before editing one by hand, move it out of `baked/` or remove it from the baker.

## Adding things

| To add | Do this |
| --- | --- |
| A zombie type | New `ZombieConfig` `.tres`, then set it on a `SpawnPoint` |
| Something usable | Add an `Interactable` child, connect `interacted` |
| Something breakable | Add a `HealthComponent` |
| Something audible | `NoiseBus.emit_noise(position, radius_in_metres, self)` |
| A text | New row in `locale/ui.csv` |
| A building | New plan in `tools/bake/blueprints.gd`, or build it by hand in the editor |
