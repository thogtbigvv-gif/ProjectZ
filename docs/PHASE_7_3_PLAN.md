# What is there, better (0.7.2 → 0.7.3)

No new system. The list of known gaps in the [roadmap](ROADMAP.md) was read again, with one question: what does a player
see every few minutes that is only half there? Six things came out of it, in the order of what they cost or spoil.

## What was found

| Nr. | Found | Proof | Decision |
| --- | --- | --- | --- |
| 1 | The upper floors, 0.7.2's main thing, need the most draw calls of all places, and a phone is where that hurts | counted: courtyard 332, street 182, home 301, floors 260 to 449 | every prop has a texture of its own, and things sorted by depth cannot be batched across textures. All of them go on one sheet |
| 2 | He searches a cupboard, and the cupboard stays shut | gap in the list since 0.6.3 | a second picture of what has doors, lids or drawers. It stays ajar afterwards, so one sees where one has been |
| 3 | Zombies ignore windows. Glass is as good as a wall, and the boards that are nailed over it hold off nobody | gap in the list since 0.6.3 | they smash it and climb in; boards hold off one of them |
| 4 | Whoever follows over the stairs is suddenly there | gap in the list since 0.7.2 | one sees them come up out of the stairwell, or down the flight |
| 5 | The snow shows where he has been, and never where they have | gap in the list since 0.6.2 | they leave prints as well, with one foot that drags |
| 6 | The dishes on the stove have pictures, the works at the bench have none | gap in the list since 0.6.5 | one picture for each work and each repair |

## What was decided

### 1. One sheet

- `tools/art/sheet.py` puts walls and props on `assets/prototype/world.png`. The bakers cut
  their `AtlasTexture`s out of it. The single pictures stay in folders called `pictures/`, which Godot does not import.
- The dark over a closed room used to be one draw call per tile. It is one shape for the whole floor now.
- **The same picture, pixel by pixel.** It was compared with 0.7.2 before anything else was built on it.

| Draw calls | Before | After |
| --- | --- | --- |
| Courtyard | 332 | 77 |
| Street | 182 | 82 |
| At home | 301 | 184 |
| Floors 2 to 5 | 260 to 449 | 94 to 104 |

### 2. Furniture that opens

- The renderer draws the open version from the same model, so nothing jumps. The shadow on the floor stays the one of the closed one.
- It opens when the hand is there, is open while he looks through it, and stays ajar once it has been searched. Whether it
  has been searched was saved before, so old games show it at once.

### 3. Windows

- **When:** it must be sure of its prey, and the way through the window must be a good deal shorter than the way it is on; or
  two others are at the door already; or the door has outlasted its patience.
- **How long:** three blows until the glass gives way, then two seconds across the sill. One hears it, has time, and whoever
  strikes or shoves it while it lies there throws it back out.
- **Boards** count as a detour, so a door is tried first. One average zombie gives up before they do. Two do not.
- **Not** into houses that are closed off, not into rooms with a closed door behind them, not on the upper floors.
- He calls out when one lies in the window, and when boards are about to go.

### 4. Stairs

`StairTraffic` knew who comes and when. A state of its own, `ZombieStairsState`, now shows the last two metres of the way. A figure that
comes from below is cut off by the edge of the stairwell in the shader. When it starts is moved forward, so that it is at the landing
when it would have been before: nobody is faster than in 0.7.2.

### 5. Footprints of zombies

- A second `Footprints` node with 1024 places. One foot comes down, the other is dragged and draws a furrow.
- Outdoors only, and only when he could come across them. The survivor's own trail never loses a place to them.
- **Zombies do not follow zombies.** Their glance at the ground looks for the footprints of the living.

### 6. Pictures of the works

Twelve pictures, 24 px, from the same renderer as the inventory icons (`tools/art/works.py`). `HomeUpgrade` has an `icon`; the
repairs have theirs in `Home`. The panel could show them already, because it is the same one as at the stove.

## What stays

Combat, needs, loot, the story, the rules of the night and the save format are not touched. There is no new kind of zombie, no new
place and no new button.
