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

The inventory uses Godot's own drag and drop. On a phone it works through the fake mouse, so there is one
implementation for both. Everything can also be done with buttons, without dragging.

## Items

```
data/items/axe.tres (ItemDefinition: id, name, weight, size, stack, durability, icon)
  └─ properties: WeaponProperties, ConsumableProperties, WearableProperties, RepairProperties
```

- What an item *can do* is a list of property resources, not a subclass. `item.find(WeaponProperties)` asks for one,
  so an item can be several things at once, and a new kind of item needs no change to the inventory.
- `ItemStack` is some units of one item with their condition. `InventoryGrid` holds stacks and knows places and
  weight. `InventoryComponent` adds equipment. None of them knows the UI.
- An exchange that needs several steps, such as putting on a bag while another is worn, either works completely or changes nothing.
- Item IDs are permanent. `tests/data/item_ids.txt` lists the published ones; renamed items go into `ItemDatabase.RENAMED`.

## Loot

A `LootContainer` is filled when it is opened for the first time, from the world seed and its own ID.
An untouched container costs no memory and need not be saved, and it holds the same things after loading.
Each `LootContainerType` points to a `LootTable`; tables are data files.

- **What** can be found is a matter of the place: a blueprint may give one container another table (`loot`), so the shelves of the shop
  differ and a builder's wardrobe holds other clothes than a family's.
- **How often** is a matter of the item: `ItemDefinition.rarity` scales its weight in every table (`LootTable.RARITY`).
- **How much is left** is `stock`: 1 is untouched, 0.5 means that others were here first.

**Doors** can be locked or boarded up (`["steel", "n", 5, 0, "locked", 1]` in a blueprint; the last number is the side with the bolt).
From there a hand is enough. From the other side it takes a tool with `WeaponProperties.pries`, or blows that everybody hears.
Work that takes a moment runs through `TaskComponent`: it shows progress and ends when the player moves, fights or is hurt.

**Vehicles** may have a working battery (`CarAlarm`), decided by the seed like their loot. **Notes** (`Note`, `NotePanel`) are texts
that tell what happened somewhere and where something might be left; they save nothing.

`UsableProperties` is the common base of everything that is done with an item and takes a moment: eating, repairing, and turning
one thing into another (`TransformProperties`, such as snow into water at a fire).

## Sound

```
Sounds.play(id, where, source) ──┬─> a free voice, if the player can hear it
  data/sounds/<id>.tres          └─> NoiseBus.emit_noise() ─> ZombiePerception
```

- `SoundEvent` holds the variants, volume and range for the player **and** the radius in which zombies hear it. Because
  one call does both, they cannot drift apart. The noise does not depend on volume, free voices or a sound card.
- `Sounds` measures distance in ground metres, so it sets the position of every voice itself. Walls between the sound and the player
  move it to a muffled bus.
- `Ambience` mixes wind and room loops and plays distant events. Volumes belong to the device (`DeviceSettings`), not to a save.

## Time, weather and light

- `GameClock` counts game minutes and emits `ticked` every half game minute, whatever the frame rate. Slow things such as rooms,
  weather and fires run on that signal and cost next to nothing per frame.
- `Daylight` is one `CanvasModulate`. It multiplies whole pixels, so the art stays sharp. Colours by hour are in `data/daylight/`.
- `WorldLight` marks what a lamp or fire lights. Light masks separate indoors from outdoors, so a lamp in a flat does not
  light the snow in front of it.
- `ExposureComponent` answers how well the survivor can be seen: light, and falling snow. Zombies multiply their range with it.
- `Weather` decides the next spell from the world seed and its number. Its values glide; use `weather.wind`, not `weather.type.wind`.
  In a storm `NoiseBus.carry` shrinks the radius of every noise.

## Winter

```
Weather ─> outdoor temperature ─┐
HeatSource ─> RoomClimate ──────┴─> Air.temperature_at() ─> BodyTemperatureComponent ─> stamina, speed, health, hunger
Door, WindowPane ─┘                 wind, fire close by, exertion, clothes ─┘
```

- `RoomClimate` holds one number per room. Each tick a room loses warmth through its walls, exchanges some through open doors and
  broken windows, and gains some from its fires. The bakers write the rooms from the blueprint; which rooms a door
  connects is found out at the start.
- `HeatSource` is an `Interactable` with fuel. Its numbers are in `data/heat/`. `FuelProperties` and `IgniterProperties` make an item burn or light.
- The body runs in **real time** like hunger: what counts is how long the player stays out, not how short the days are.
- Several systems slow down stamina. Each sets its own factor with `StaminaComponent.set_regen_factor()`.
- A `Ger` is a `Building` with pictures instead of tiles and a ring of walls. Views, doors, rooms and saving are the same.

## The body

Small components on the player, each with one concern. They meet in two places only: factors on `StaminaComponent`
(`set_regen_factor()`, `set_limit()`) and `Player.get_speed_factor()`.

| Component | Runs in | Costs |
| --- | --- | --- |
| Needs (food, water) | real time | recovery of stamina, then health; an empty stomach also chills |
| BodyTemperature | real time | recovery, speed, then health; keeping warm uses up food |
| Rest (tiredness) | game time, plus every point of stamina spent | the upper limit of stamina and its recovery, blows, in the end speed |
| Load | - | speed, and stamina while running |
| Wounds (health below 30) | - | speed |

### Sleeping and waiting

`RestSpot` (beds, mattresses, armchairs, benches, the bus shelter) only says how good a place is. `RestPanel` asks the player, and
`SleepComponent` lets time fly: it advances the clock, which moves everything that runs in game time (fires, rooms, weather, light), and
calls `advance()` of needs and body temperature with the matching number of seconds. No system has a second set of rules for sleeping.

`Shelter.around(player)` is a snapshot of the place: which rooms belong together behind closed doors (`RoomClimate.get_connected_rooms()`),
broken windows, company, and the risk per hour, which comes from the zombies that really are nearby. If the dice say that somebody comes,
one of *those* zombies is put 9 to 14 m away with a lead and searches, like after any other noise. Nothing is ever spawned for a sleeper.
Afterwards `Zombie.pass_time()` lets the others drift, but only those outdoors, unaware and more than 16 m away.

## Breaking things

Doors (`Door`), glass (`WindowPane`) and wooden furniture (`Breakable`, a child of the prop) all offer `receive_hit(amount, source)`;
`MeleeComponent` finds them when no zombie is in front. What a tool does to them is `WeaponProperties.door_damage`. Furniture drops its contents
and its wood through `ItemDrops`, and what is left of it is saved in the section `furniture`.

The walkable map is not baked again. Where furniture stood it keeps a hole, which people can enter and zombies must be able to follow into:
`Player.get_reachable_point()` is where they went in, `ZombieChaseState` walks the last two metres straight, and `PathFollower` remembers where
a zombie left the map so that it finds back.

## Combat

- `Damage` holds every formula as a pure function without dice, so each number can be tested.
- `MeleeComponent` finds out who is hit: in reach, inside the arc, nothing in between, closest first.
  If there is no zombie, the blow lands on a closed door.
- **Balance:** every shove and blow takes some of a zombie's 100 points (`WeaponProperties.impact`). Without any left it goes down
  (`ZombieDownState`): harmless for three seconds, hit half as hard again, and one can step over it, because it moves to the layer *Downed*.
  Left alone it regains its balance. Light weapons do not stop a lunge that has begun.
- **Rhythm:** a blow asked for within the last 0.2 seconds of the one before follows it at once (`Player._is_too_early`), so timing pays and
  hammering the button does not. Tired arms swing up to a third slower. A hit stands still for three frames and knocks the camera by one or two whole pixels.
- The weapon in the survivor's hand is a second sprite with only the visible pixels of the weapon,
  played in step with the body. It is drawn on top, and yet arms and body cover the weapon correctly.
- A dead zombie is replaced by a `Corpse`, a much cheaper node with a container.

## Zombies

One scene, one script, one `ZombieConfig` resource per type. Every zombie with an ID gets a varied copy of it
(`ZombieConfig.individual()`), calculated from the world seed and its ID: speed, sight, hearing, patience, strength, health, restlessness.
Nothing about it is saved, and nothing else needs to know. How far they may differ is part of the config. None is faster than a survivor who walks away.

```
Idle <-> Roam ──sees or hears──> Chase <-> Attack
           ^                       │ loses the player
           └──── gives up ──── Search      Stagger (when shoved or hit)
```

`Bash` belongs to Chase and Search: a zombie that has clearly seen the player, not only heard something,
hammers on the closed door in its way, for 25 seconds at most.

- Each state is a small object in `entities/zombie/states/`.
- `ZombiePerception` holds what the zombie *believes*: a cone of vision with line of sight,
  awareness that builds up faster at close range, and the last place it saw or heard something.
- Hearing goes through the `NoiseBus` autoload. Walls and closed doors muffle a noise. The further away it was, the less exactly
  they know where it came from.
- **Search** has three steps: the last place it knows, then the direction in which the prey disappeared, then ever wider circles. It looks
  left and right at every stop.
- **Together:** the growl at the sight of prey sends neighbours within 6 m to the same place. They pass it on only when they see
  the prey themselves. Sociable ones trail after a neighbour, up to four of them.
- **Areas move:** a third are wanderers whose `home` moves along when they roam, and everybody stays closer to where they last searched.
  So a cleared street does not stay empty for ever.

What keeps large groups cheap:

- A zombie decides 8 times a second, or twice a second when it is more than 24 m away.
  Decisions are staggered. Only movement runs every physics frame, and far away and off the screen only every fourth.
- Path queries share one queue: 6 per frame for everybody. Before that, 200 zombies hearing
  the same noise froze the game for 194 ms.

## Walls and depth sorting

- Walls stand on tile **edges**, not in cells, so rooms have thin walls and any size.
- Wall tiles use a half-size grid (32x16). A wall piece one full tile long cannot be sorted
  correctly against somebody standing at its far end; half a tile can.
- Long objects such as cars and beds are cut into vertical slices that sort separately (`DepthSlicedSprite2D`).
- A building has three views. *Outside* shows everything. *Inside* hides the upper storeys and
  the near walls. *Behind* makes it see-through. Hidden walls still block.
- A closed ger is a single picture, so sorting cannot hide what is inside. `Building.hides_inside()` tells it to furniture, corpses and zombies.
- Rooms may be cut out of other rooms: the last one in the blueprint wins. New rooms go to the end of the list, because saves know them by number.
- Upper storeys and wall stubs use `walls_visual.tres`, the same tiles without physics. Turning
  collision off on a layer is not enough: the navigation baker still reads its polygons.

## Collision layers

| Layer | Used by |
| --- | --- |
| World | walls, furniture, vehicles; the navigation mesh is baked from this one |
| Player, Zombie | characters |
| Interactable | areas the player can use |
| Sight | what blocks view and muffles sound; low objects are left out |
| Downed | zombies lying on the ground: blows find them, nobody bumps into them |
| Door | closed doors. Not in *World*, so paths lead through doors |

## Saving

```
SaveFile       the JSON file: version, backup, migration        knows no game objects
SessionState   which entities are asked, in which order         knows no file
save_state() / load_state()   each entity describes itself
```

- **Everything is stored under a stable ID** such as `apartment_block@3.00,4.00/fridge@0.35,0.35`. The bakers write
  the parts into the scenes. IDs contain the place in the blueprint, so **moving a door, spawn point or container
  gives it a new ID** and old saves forget its state. `tests/data/entity_ids.txt` makes that visible: the test fails until
  the list is updated on purpose.
- Positions are saved in tiles, so new artwork or another zoom does not matter.
- **Changing the format:** raise `SaveFile.VERSION`, add a step to `_steps()`, and keep `tests/data/save_v*.json`,
  real saves of every version that all later ones must load. Version 2 added windows, world, rooms and fires, version 3 tiredness, broken furniture and locked doors.
- **A new optional field needs no new version:** read it with a default. `player.notes`, the notes that were read, is one.
- A save is written to a temporary file and then renamed; the previous one stays as a backup. Damaged files and files from a newer version
  are moved aside, never overwritten.
- After loading a save from another version, whoever stands inside new furniture is moved to the nearest free spot (`SessionState.free_the_stuck`).
- `Main` rebuilds the session in place instead of reloading the scene, so new game, loading and restarting are one code path.

## Interface

```
Player components ──> Condition (reads, puts into levels and words) ──> HUD, bag, pause menu, bed panel, death screen
                                                      UiStyle + theme.tres (how all of it looks)
```

- **`Condition` (`game/condition.gd`) is the only place that judges the survivor:** what is a problem, how bad, why it is cold, how long supplies
  and daylight last. It has no state and changes nothing. A screen that needs to say something about the survivor asks it, so no two
  screens can disagree.
- **`UiStyle` (`ui/ui_style.gd`) and `ui/theme.tres` hold every colour and size of the interface.** Panels use theme variations (`Strip`, `ListButton`, `SmallButton`, `Heading`, `Dim`
  ...) instead of their own overrides. `UiStyle.set_touch` switches all text and button sizes at once. What is painted into the world, such as the
  swing arc, has colours of its own.
- **Colours mean something:** bone grey is fine, amber soon a problem, red a problem, pale blue cold. A colour never appears without a word or a number.
- `NeedGauges` is the block of bars in the HUD and in the bag. `StatBar` also shows what was just lost or gained, what is out of reach
  (tiredness limits stamina) and what an item would bring.
- `Interactable` answers three questions for the prompt: `get_action()` (what happens now, empty if nothing does), `get_subject()` (what it is), `is_spent()`
  (nothing left to find).
- `Notices` stacks up to three messages, never the same twice; one at a time while the bag is open.
- Effects on people (`fx/`: swing arc, breath, moonlit edges) listen to signals and read state. Removing them changes nothing in the rules.

## Scaling

The design size is 640x360, scaled up. Screens with another shape see more of the world, on the sides
or above and below; nothing is stretched. Zoom snaps to whole device pixels per art pixel, so pixels stay square and even.
The UI keeps clear of notches and rounded corners (`ui/screen_area.gd`), and in odd window sizes it shows a little more of the world, so that
letters keep even strokes.

## Generated content

```
tools/art (Python)  ──> assets/prototype/*.png
tools/audio (Python) ─> assets/prototype/audio/*.wav
tools/bake (Godot)  ──> TileSets, SpriteFrames, prop, building and district scenes
```

The results are ordinary Godot files and are committed, so nobody needs Python to run or edit the game.
Re-baking **overwrites** the baked scenes. Before editing one by hand, move it out of `baked/` or remove it from the baker.

## Adding things

| To add | Do this |
| --- | --- |
| An item | New `ItemDefinition` `.tres` in `data/items/`, an icon of 32 px per cell, two rows in `locale/items.csv`, its ID in `tests/data/item_ids.txt`, and a place in a loot table |
| A weapon | An item with `WeaponProperties`. `look` chooses one of the pictures in the hand |
| A container | New `LootContainerType` and `LootTable` in `data/`, then list the prop in `CONTAINERS` in `tools/bake/prop_baker.gd` |
| A sandbox setting | A property in `SandboxSettings`, also in `to_dict` and `from_dict`, and a row in `CHOICES` |
| Something that is saved | An `entity_id`, `save_state()` and `load_state()`, and a group for `SessionState` |
| A zombie type | New `ZombieConfig` `.tres`, then set it on a `SpawnPoint` |
| Something usable | Add an `Interactable` child, connect `interacted` |
| Something breakable | Add a `HealthComponent` |
| A sound | New `SoundEvent` `.tres` in `data/sounds/`, then `Sounds.play(id, position, self)`. Zombies hear it if `noise_m` is above 0 |
| Warm clothes | `insulation` in the item's `WearableProperties` |
| Fuel, a lighter, a lamp | `FuelProperties`, `IgniterProperties`, `LightProperties` on the item |
| Something melted or cooked | `TransformProperties` on the item: what it becomes, where, and how much fuel it takes |
| A stove or fire | New `HeatSourceType` in `data/heat/`, then list the prop in `FIRES` in `tools/bake/prop_baker.gd` |
| Weather | New `WeatherType` `.tres` in `data/weather/` |
| A text | New row in `locale/ui.csv` or `items.csv` |
| Something that can be wrong with the survivor | A line in `Condition._get_troubles()`, and `STATE_...` and `EFFECT_...` in `locale/ui.csv` |
| A building | New plan in `tools/bake/blueprints.gd`, or build it by hand in the editor |
