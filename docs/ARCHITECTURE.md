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

### The survivor

```
PlayerInput ──> Player (what is going on: MOVE, ATTACK, SHOVE, DODGE, HURT, REST, DEAD, INTERACT)
                  ├─> PlayerMotion     velocity and heading: weight, turning, braking
                  ├─> PlayerStrikes    one blow at a time: wind-up, landing, way back; or the next one out of it
                  ├─> PlayerInteraction  from the key to the hand on the thing, see below
                  └─> PlayerAnimation  which drawing fits all that, every physics frame
```

- **`PlayerMotion` is pure** (no node, no input, no collisions), so the feel of walking is a handful of numbers in `PlayerConfig` and can be tested
  without a scene. It answers in the first frame; only the end of a change takes time. The body turns through the directions between, and nobody
  walks backwards at full speed: the legs wait for the chest. Load and wounds lower one factor, `Player.get_agility()`.
- Two keys are never let go of in the same instant. A diagonal that became a straight line less than 0.08 seconds before the end was meant as a diagonal.
- **`PlayerAnimation` has no clock of its own where it can be helped.** Steps move on with the ground covered (`strides`: metres per cycle), so feet do not
  slide at any speed, and the sound of a step comes when the foot does. Blows follow `PlayerStrikes.get_frame()`: the frame that hits (`hits`) is shown from the tick in which it hits,
  whatever the weapon and however tired the arms. Both tables come with the drawings.
- **Linked blows** have drawings that begin where the one before ends (`WeaponProperties.link`, for fists the hook). `PlayerStrikes.can_link()` opens the way for them after half of the way back.
  A linked blow costs less, has less behind it, and is the same for the tests: one blow, one frame that hits.
- **Blending** of pixel art happens in the drawings: poses mixed between standing and crouching, and between a raised and a lowered guard, and four gaits that share
  one step. The code picks among them by two numbers, `_low` and `_guard`.
- **Bearing:** when he stands at ease and no work asks for a posture, `_get_bearing()` chooses one by his state: `winded` while exhausted, else `nurse` while limping, else `weary` while
  tired. It only reads. Limping was a lower speed before 0.6.6; now the steps show it, at the same speed.
- **What lies over the body** are children of its `Animator`, all `OverlaySprite`: same animation, same frame, own sheet. `HeldItemSprite` and `WornItemSprite` follow a slot of the
  `InventoryComponent`, `InjurySprite` follows `InjuriesComponent`. Order in the tree is order on the body. Only the held thing moves in it: looking W, NW or N the right hand is behind him.
- **`InjuriesComponent` watches and decides nothing.** It remembers two things that `health` alone cannot tell: whether a blow left a wound (hunger and cold do not), and whether it was looked after.
- The sheets of wounds are preloaded with the player. Loading one takes 20 to 30 ms, and the moment of a blow is the wrong one for that.
- Crouching makes slower and quieter. It does not change what zombies see: that is `ExposureComponent`, and zombies were not to change in 0.6.1.

### Using things

```
InteractionDetector ─ which thing? ──> PlayerInteraction ──> Interactable.interact()
   Interactable: is_offered()            GO     the step or two that are missing, and the turn
                                         REACH  the gesture, until the hand is there
                                         STAY   searching, looking: until done, or let go of
```

- **The thing says how it wants to be used, the body does it.** An `Interactable` has a `gesture` (or none), an arm's length, a point to hold and a place to stand.
  `PlayerInteraction` knows no doors, cupboards or stoves. `interacted` is still what a thing listens to; it now comes when the hand is there and not with the key.
- **Nobody walks without need.** Within an arm's length he only turns. Otherwise he goes straight there with the ordinary movement (weight, collisions, steps), 3.6 m at most;
  when something is in the way he gives up and says so. A new movement key ends it at any time; keys that were already down when E was pressed do not.
- **Short gestures finish, long ones do not hold anybody.** Pushing a door takes a fifth of a second and cannot be half done. Searching and looking end with a step, a blow, a shove, a dodge or a wound.
- `get_action()` empty: there is nothing to do here, so nothing is offered. `get_refusal()`: there would be, but not now. The sign is pale, and trying tells why.
- Two things close together: the one in front and nearer wins; `reluctance` lets a window stand back behind the cupboard below it, and what hangs above a chest (`Memento.hangs`) come first
  while there is something to think about it.
- **`Reach`** decides whether an arm gets there: not through walls and closed doors, and not through windows, which let only the eye through. Furniture in between is leaned over.
- **`DoorHandle`** knows the sides of a door: push or pull, whether the bolt is within reach, and where to stand so as not to be in the way of the leaf. Whether a door is open changes in one instant,
  as before; the half open picture is only a picture for 0.12 seconds.
- **`WindowView`** is added by every whole `WindowPane`. Looking out leans the camera to the other side (`IsoCamera.glance()`), looking in opens the building to the eye (`Building.is_peeked`).
  What he says about it comes from the zombies that are really there and in sight, the snow and the dark. It changes nothing for zombies.
- **Furniture opens** through `Interactable.begin()`, called when the hand is there. A baked prop that has a second picture holds it as `Prop.open_picture`; `LootContainer` opens it
  while somebody looks into it and leaves it ajar once it `is_searched`. There is nothing to save about it.
- **Searching** costs time once: `LootContainerType.search_seconds` runs through `TaskComponent`, and the contents are filled at the end, by the rules of loot. Stopped half way, nothing is filled and nothing lost.
  `LoosePile` puts a single thing that fits straight into the bag; a heap or a full bag opens the list.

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
- Godot also reports touches as fake mouse clicks. `PlayerInput` ignores those; otherwise every tap would strike.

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

A `LootContainer` is filled when it is opened for the first time, from the world seed, its own ID and the place it stands in.
An untouched container costs no memory and need not be saved, and it holds the same things after loading.
Each `LootContainerType` points to a `LootTable`; tables are data files.

- **What** can be found is a matter of the place: a blueprint may give one container another table (`loot`), so the shelves of the shop
  differ and a builder's wardrobe holds other clothes than a family's.
- **How often** is a matter of the item: `ItemDefinition.rarity` scales its weight in every table (`LootTable.RARITY`).
- **How much is left** is `stock`: 1 is untouched, 0.5 means that others were here first.
- **What cannot be left to chance** is `certain`: added whatever the dice and the stock say. Felt and sheet metal are, in four tables, because the story asks for them. Chance goes first, so the rest of a world stays as it was.

**Places.** Containers that belong together are one `LootPlace`: a flat, a sales floor, the rooms behind it, the clinic, the street (`places` in a blueprint). It decides
what is in all of them at once, in an order that is another one in every world.

- `LootPlaceKind` (`data/places/`) says how likely the place is untouched, searched or plundered. Whatever takes a tool to get into is of the kind `cache`, which is never plundered.
- `LootOdds` changes the weights of a table while a place is being filled: rare things are likelier in an untouched place and nearly gone from a plundered one,
  every further one of the same item is less likely, and lasting and rare things have a limit.
- A table gives no line twice to one container, except those marked `may_repeat`, such as firewood. A line can fill several stacks: two planks lie side by side.
- An amount below 1 means fewer finds. It does not raise `empty_chance` as well.
- Nothing about it is saved. When a game is loaded, `LootPlace.decide_all()` runs before broken furniture is taken away, or its neighbours would hold something else.
- Corpses, things on the ground and the family's own cupboards belong to no place.

**Doors** can be locked or boarded up (`["steel", "n", 5, 0, "locked", 1]` in a blueprint; the last number is the side with the bolt).
From there a hand is enough. From the other side it takes a tool with `WeaponProperties.pries`, or blows that everybody hears.
Work that takes a moment runs through `TaskComponent`: it shows progress and ends when the player moves, fights or is hurt.

**Vehicles** may have a working battery (`CarAlarm`), decided by the seed like their loot. **Notes** (`Note`, `NotePanel`) are texts
that tell what happened somewhere and where something might be left; they save nothing.

`UsableProperties` is the common base of everything that is done with an item and takes a moment: eating, repairing, and turning
one thing into another (`TransformProperties`, such as snow into water at a fire). Its `posture` says what the body does meanwhile.

## Population

`Population` (`world/population.gd`, a child of `Main`) replaces zombies that fell. It looks around every 15 game minutes, on `GameClock.ticked`, and costs nothing in between. Its numbers are in
`data/population/settlement.tres` (`PopulationConfig`); the maximum is a rule of the game, `SandboxSettings.zombie_maximum`.

- **How many:** as many as at the start and a few more every day, up to one and a half times as many, never above the maximum.
- **When:** at most one per look. The more are missing, the likelier, with a pause in between, and never while somebody hunts the player.
- **They move on:** whoever is outdoors and has nothing better to do gets another `home` now and then (`_move_on`, `move_on_hours`), where there are fewer. It walks there, so a cleared street has somebody passing through.
- **Where:** at a `SpawnPoint`. Those with `is_start` off are only for later. `get_chance()` is 0 at the house and its yard, in houses that are lived in, in closed buildings
  (`RoomClimate.get_connected_rooms()` finds no way out), near the player, on the screen and in the line of sight. Otherwise it is lower where many are, and where somebody fell lately (`get_openness()`). That does not count at the edge of the map.
- Those who come at the edge of the map get a `home` inside the settlement, so the usual roaming brings them in.
- It decides, `Main.spawn_zombie()` creates. `Zombie.pass_time()` and `Shelter.lead_to()` ask it where nobody may turn up.
- **Saved** in `world.population`: where somebody fell and when, and the spawn points of that version. A point the save does not know is new in the settlement, and its zombie stands there after loading,
  unless that would be close to the player. A `Corpse` saves when it fell; the snow covers it after `lie_hours`, unless somebody left something in it. One that has been emptied is gone from the next dawn (`Corpse.is_over()`), on every floor.

## Floors

The world is flat: collision, paths, sorting, sight, light, noise and saved positions are points on one plane. So a floor above another is not drawn higher, it **is somewhere else**.

```
settlement (0,0) ...            200 tiles away            400 tiles away
  apartment_block  ──Stairs──>  apartment_floor_2  ──>  apartment_floor_3 ...
  part of the district          Building scenes, only the one he is on exists
```

- Every upper floor is a `Building` like any other, baked from a plan in `tools/bake/block_floors.gd`. Doors, rooms, cold, containers, loot places, zombies and sight work there without knowing about floors.
  `StoreyPlan` (written into the district scene by the baker) holds what has to be known about a floor while nobody is there: who was left behind, which doors are open, where the stairs lead.
- `Storeys.climb()` moves the player to the same spot of the block on the next floor. The `Curtain` closes, the old floor is written down **with the same functions as a saved game** and freed, the new one is
  instantiated, restored, caught up with the time that went by (rooms, fires), and the curtain opens. `Storeys.level_at(point)` tells the floor of a point, `fold()` the same spot on another one.
- **`StairTraffic`** carries zombies between floors. Whoever hunts the player follows after the time it takes to walk there, as data, not as a node. A closed door between them and the stairs keeps them where they are. It also
  carries noise through ceilings: `THROUGH_CEILING` is left of it per floor, and those who hear it there may set out. At most `MOST` are under way.
  If the player is at the landing, `ZombieStairsState` shows the last two metres: it lifts or lowers the picture along `Stairs.get_height()`, and `fx/moonlit.gdshader` (`cut_below`) cuts off what is still below the edge
  of the stairwell. It appears that much earlier, so that it arrives when it would have arrived anyway. Whoever saves or leaves in the meantime finds it at the landing.
- **`Veil`** keeps rooms dark to which there is no open way, and whoever is in them unseen.
- **`SettlementView`** is the settlement below: a second viewport that looks at the same world, one pixel per art pixel. It exists only upstairs, and the district is not processed twice because of it.
- **Saved** in `storeys`: the floor he is on, and the state of each floor he has been to. A save without it is a block whose stairs are still blocked.

## World events

```
WorldEvent (data/events/*.tres) ──> WorldEvents ──────────> EventWork ──> NoiseBus, Weather, Footprints, Door, ItemDrops,
  when, weight, again, does          when, and which one       what it does      Zombie, StairTraffic, StreetLamp, Story
```

- **When:** `WorldEvents` (a child of `Main`) draws at uneven intervals, 40 to 190 game minutes apart, on `GameClock.ticked`. It costs nothing in between. A new world has some hours of peace first.
- **Which:** an event fits if its conditions hold (the same words as in the story, `Facts` and `Conditions`), and if neither it (`again_hours`) nor one of its kind (`kind_hours`) was there lately. `weight` is its number of lots out of
  `LOTS`. The rest are blanks, so a rare event does not become frequent because nothing else fits. Every repetition makes it less likely.
- **Not now:** events with `wants_attention` wait while he is hunted, asleep, on the stairs or busy with his hands, and while a panel or a talk is open.
- **What follows:** `later 5 16 rifleman` lets another event happen after 5 to 16 hours. If there is no place for it then, it is tried again.
- **What it does** are words, too. `EventWork.WORDS` has them all; every other word goes to `Story.run()`. Each returns `false` and changes nothing if there is no place for it. The rules: nobody comes out of nothing, nothing appears within
  `UNSEEN_M` or on the screen, locked doors stay locked, the house of the two is left alone, and what somebody has lost can be picked up. No more than `MOST_LOST` such things wait to be found.
- **Saved** in `world.events`: when what happened, what is to come, and what he has not noticed yet. A street lamp saves how long it still burns.

## Sound

```
Sounds.play(id, where, source) ──┬─> a free voice, if the player can hear it
  data/sounds/<id>.tres          └─> NoiseBus.emit_noise() ─> ZombiePerception
```

- `SoundEvent` holds the variants, volume and range for the player **and** the radius in which zombies hear it. Because
  one call does both, they cannot drift apart. The noise does not depend on volume, free voices or a sound card.
- `Sounds` measures distance in ground metres, so it sets the position of every voice itself. Walls between the sound and the player
  move it to a muffled bus.
- `Ambience` mixes wind and room loops and plays distant sounds nobody but the player hears: dogs, ravens, metal. Shots and blasts are not among them; they are world events, and the zombies hear them. Volumes belong to the device (`DeviceSettings`), not to a save.

## Time, weather and light

- `GameClock` counts game minutes and emits `ticked` every half game minute, whatever the frame rate. Slow things such as rooms,
  weather and fires run on that signal and cost next to nothing per frame.
- `Daylight` is one `CanvasModulate`. It multiplies whole pixels, so the art stays sharp. Colours by hour are in `data/daylight/`.
- `WorldLight` marks what a lamp or fire lights. Light masks separate indoors from outdoors, so a lamp in a flat does not
  light the snow in front of it.
- `ExposureComponent` answers how well the survivor can be seen: light, and falling snow. Zombies multiply their range with it.
- `Weather` decides the next spell from the world seed and its number. Its values glide; use `weather.wind`, not `weather.type.wind`.
  In a storm `NoiseBus.carry` shrinks the radius of every noise. The gliding values are saved, so a storm that is just rising goes on rising.

### Footprints

`Footprints` (`world/footprints/`) is one `MultiMeshInstance2D` under the last ground layer of a district: one node, one draw call, 512 places in a ring. The newest takes the
place of the oldest, and the last 48 thin out before that, so a trail never ends in a cut.

- `Player` calls `tread()` when a foot comes down (`PlayerAnimation.stepped`), with the position and the velocity after collisions. Whoever stands, turns, strikes or pushes against a wall
  takes no steps and leaves nothing.
- `District.is_snow_at()` looks at the very pixel, in `tiles/snow_mask.png`. The floor type is not exact enough: a trampled yard counts as snow, and half of it is dirt.
  Middle, toes and heel must all be on snow and outside of buildings.
- `FloorType.print_depth` makes them one step deeper in drifts, running one more.
- **They wear away on `GameClock.ticked`,** at a rate that `Weather.snowfall` and `Weather.wind` raise: 90 game minutes in calm weather, about 19 in snowfall, 6 in a storm. Between ticks nothing is
  calculated, and hours that pass in one frame are drawn once.
- They are not saved, and end with the district.
- **Zombies have a node of their own** (`ZombieFootprints`, `are_of_zombies`, 1024 places), so that a herd never takes his places. Every second step uses the row of the dragged foot. They step through
  `Zombie._leave_footprint()`, outdoors and not when far away. `Footprints.find()` finds his only, so that no zombie follows another one.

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
- **`Season`** is how hard the winter is at all. It counts the days to the great cold, glides between its stages (`data/season/*.tres`: degrees, wind, snow, sight, how fast a body cools, how deep the snow lies) and knows four phases:
  PREPARE, FREEZE, SHUT_IN, THAW. It never goes back by itself. `Weather` takes wind, snow and sight from it as limits, so everything that follows the weather follows it too. Others ask `get_severity()` (0 to 1) or `is_shut_in()`:
  zombies get stiff, nobody wanders in, visitors, hordes and world events pause.
- **`SnowCover`** shows it and decides nothing: a ground layer that a shader uncovers bit by bit (`Decals/DeepSnow`), and `UpgradePart`s named `winter`, `frost` and `hoar`. Frost follows how warm the house really is. Nothing of it is saved.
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

## The sister

```
GameClock ─> SisterNeeds  (numbers) ─┐
NoiseBus, zombies ─> SisterSenses ───┼─> SisterMind (what next?) ─> Sister (walks, shows it) ─> ActivitySpot, Home
time of day, toys, mood ─────────────┘
SisterCare: what he can do for her     SisterReport: how she is, in words
```

- `Sister` is an `IsoBody` like everybody else and walks with the same `PathFollower`. She never leaves the house: every place she can
  go to is an `ActivitySpot` that the blueprint puts into it.
- `SisterNeeds` knows numbers and nothing else, so it can be tested alone. **Hunger, warmth and illness run in real time like the survivor's,
  sleep and moods by the clock,** so short days do not double the food one has to find. While he sleeps, both run fast together.
- `SisterMind` first asks what cannot wait (hiding, sleeping, eating, getting warm at the fire, or under the blankets without one). Otherwise every activity in
  `data/sister/activities.json` has a weight: hours of the day, mood, toys, and *interest*, which drops when she has just done it. The
  rest is chance. So a day has a shape and yet no two are the same.
- **Talking holds her** (`SisterMind.hold()`), until the panels are closed. Only a scare is stronger: `StoryTeller` then closes them (`Main.break_off_talk()`), and that releases her as always.
- Activities with `faces_him` leave her eyes free: she turns to her brother when he is near.
- She eats from the cupboards of the house (`Stores`), the same items he eats, with the same `ConsumableProperties`.
- `SisterCare` holds the rules for everything he can do for her. Doing the same again within some hours counts for much less.
- **Danger:** zombies still know only one prey. They come for the house, `SisterSenses` notices them, she hides. Someone inside, close to her for too long,
  harms her (`Sister.harmed`); it is told in words and never shown.
- **How she is can be seen:** `Sister.bearing` is `cold`, `low` or nothing, from her worst trouble, and every animation that has a sheet with that ending uses it. `SisterReport.get_expression()` is the same for her face.
- **`SisterHold`** is the hug and the sitting side by side: it puts her on the pixel where the two pictures fit, keeps their breath in step, and lets go when one of them moves. Meanwhile there is nothing to use (`InteractionDetector.is_idle`).
- **`SisterCompany`** knows what he is doing and where one would sit beside him: the `ActivitySpot` "him" goes along with him. Activities with that place are the ones with him; how often she wants them depends on trust. `get_work_factor()` is what her help is worth.
- **`SisterLookout`** counts who is out there, when she was asked to keep watch. She sees what `WindowView` sees, and no more: the same question as when he looks out.
- **`HorseRace`** holds the rules of the game with the ankle bones and nothing else, `RacePanel` shows it, `SisterCare.finish_race()` knows what it meant to her.
- `SisterHum` lets her hum while she does something with half a mind, if nothing is wrong. Zombies do not hear it.
- What he knows about her from elsewhere is only what he can know: how long she has been alone and whether the fire went out (`SisterReport.get_alert`).

## The home

- `Home` is a child of the family house. It counts what is in the cupboards, knows the doors, windows and the stove, and keeps the level of every upgrade.
- `Stores.around(player)` is the bag and all cupboards of the house as one. Cooking, building and her meals take from it.
- `Work` is one entry in a list of things to do with one's hands: title, costs, seconds, what happens in the end. Repairs, upgrades and
  recipes are all of this kind, and so is what only has to be put on the stove (`HomeStove.get_heating()` reads it from the `TransformProperties` of the items). So `WorkPanel` and `StovePanel` share `ListPanel` and
  the `TaskComponent` of bandaging and searching. `Player.worked` tells when one is finished, and the panel comes back for the next.
- The house speaks through signals of its things (`HeatSource.burned_low`, `went_out`, `Door.failing`, `broken`); `StoryTeller` decides whether somebody is there to notice.
- `HomeUpgrade` files say what an upgrade costs, and which picture it has. `UpgradePart` nodes in the house show it, `Home.apply()` does what it does.
- **Steps:** a `HomeUpgrade` has one `HomeStep` per level: costs, time, picture, effects, the book it needs. `Home.get_value(effect)` is the sum over all upgrades.
  `HomeSite` shows the chosen step as a ghost and lets it rise; it changes nothing by itself. `UpgradeTiles`, `UpgradeRoof` and `UpgradeOnRoof` are for what is no single thing.
- **Needs:** `HomeStep` and `Recipe` name a book, a chapter and a level of a skill. Both hand them to `Work.demand_book()` and `demand_skill()`, and every
  panel shows `Work.needs`. Steps with `is_outdoors` are `is_out_of_reach` while `Home.is_snowed_in()`.
- **`HomeWater`** is a child of `Home` as `HomePower` is: water and snow in bottles, melting or freezing with the kitchen. `WaterBarrel` is where one uses it.
- **Electricity:** `HomePower` (child of `Home`) counts what the batteries hold, filled by the sun, emptied by lamps (`HomeLamp.is_electric`), wire (`Trap`) and radio (`Story`).
  While there is none, `Home.get_effect()` leaves out everything the upgrade `power` gives. Its state is an optional part of that of the home.
- **The lookout:** `LookoutPost` holds the player like `WindowView` does; for the world he stands beside the tower, `PlayerAnimation.perch()` only lifts his picture. Zombies know nothing about it.
- **Parts:** `ItemDefinition.where_key` says where to look for a thing. `ListPanel` shows it when it is missing. `Salvage` (cars, panels, bricks) and `Breakable` (furniture, machines) are the certain sources, loot tables the others.
- **The stove stands in a wall:** `HeatSourceType.wall_share` is what the rooms behind it get. Only the family's stove has it.
- `HomeWatch` sends visitors: as in `SleepComponent`, one of the zombies that really are nearby comes and searches. How likely that is depends on smoke,
  light, the hour, the weather and `Home.get_exposure()`. Nothing is spawned. If the player could see it turn up, it walks all the way from where it is.
- `Trap` (nail boards, a line with bottles) and `Snare` are things in the yard with a state of their own. A trap has no owner: who steps into it learns nothing (`Zombie.receive_hit()` with `source` null), and
  `Zombie.recover()` sends it back to what it was doing.

## The story

```
Facts (what is true now, by name) ─> Conditions ("her_food < 40", "part == evening") ─┬─> DialogueBook ─> TalkPanel, Speech
                                                                                       └─> Story ─> chapters, thoughts, events
```

- `Facts` is the only place where the story looks at the game. A new fact is one line there.
- Lines, chapters, objectives and events are data (`data/story/*.json`), texts are keys in `locale/story.csv`.
- `DialogueBook.pick()` chooses among all lines of a topic whose conditions hold: urgent ones first (`must`), those not heard for long before others,
  one-time lines once. That is why she does not repeat herself.
- `Story` remembers flags, counts, marks and what was said, begins chapters, and offers **thoughts** (objectives) instead of missions: they come up when they make
  sense, tick themselves off when the world is as it should be, and nothing waits for them. Both are told; what was already done when it came up is not.
- Effects are words as well: `"does": ["bond 4", "flag promised"]`. All of them are in `Story.run()`. The tests read every condition and every effect of
  every line, so a typing error cannot hide.

### Plans of the day

- `DayPlan` (a child of `Main`) chooses three of `"plans"` in `story.json` every morning: conditions like everywhere in the story, a goal (`["today.chop", 8]`: a fact and how much of it), what it brings (`does`). Of one `kind`
  there is only one a day, and what he had yesterday is unlikely. Progress is read from `Facts`, so no part of the game knows about plans.
- **The goal of the day** (`"goals"` in `story.json`) is chosen first: the one for this day, and if that is done already the next that is not, and last whatever is weakest. Its fact is mostly one of `ready.<part>`.
- What cannot wait is not stored but asked for each time: a horde, a crate that he has not opened yet, the neighbour's errand (`Neighbour.get_errand()`).

### How ready they are

`Readiness` counts six parts from 0 to 1, each with a number and with what is missing: food, firewood, house, warmth, supplies, Nomin. It is the only place that does: his page, the plate under the clock, the goals, what Nomin feels, the verdict,
the events of Chapter 2 and the line in the morning (`get_food_left()`) read the same numbers.

### The long night

- `LongNight` leads from Chapter 1 to 2 and through it. Outside is over on day 10: at home and awake he is asked, around noon the snow does it. `shut()` blocks the front door, takes the verdict and turns the card page; `thaw()` ends it.
- What happens meanwhile is data: events with `trial_*` in `story.json`, whose conditions are facts such as `held >= 2.2`, `ready.food < 80`, `built.shell < 2`. So whoever has prepared for something is not asked about it.
- A choice may have `costs` (items, taken from the cupboards) and `when`. Every question has at least one without, the tests see to it. A question that is closed without an answer comes again.
- It changes how the two live, not their rules: portions, a quiet life, makeshift works of the house (`Home.MAKESHIFT`), and hunger, cold and illness that wear them down slower, so that there is time to answer.
- Saved: phase, questions still to be asked, portions, verdict (`long_night`), the draught and the makeshift works (`home`), the season (`world.season`), the goal (`day_plan`).

## The hero

```
whoever does something ─> DeedsComponent (counts, in all and today) ─> SkillsComponent (levels, effects) ─> whoever wants to know
                                           └─> Facts ("deed.", "today.", "skill.") ─> plans, talks, thoughts
```

- **Only deeds are saved.** Levels follow from them, so the points of a skill can be changed without touching a save.
- A skill is a file in `data/skills/`: which deeds count for how much, and what a level is worth. Whoever does the work asks for the effect by name (`player.skills.get_factor(&"noise")`), never for a level.
  Effects in `SkillsComponent.GRADUAL` grow with every point between two levels, the others in steps. `milestones` are the texts of what becomes possible at a level.
- **`PracticeComponent` stands between the skill of fighting and the body.** The skill says what he has learned, `get_form()` how much of it is at hand (breath, cold, tiredness, wounds, how many are
  after him). Only what was learned is reduced, so a beginner is never worse than the numbers in `PlayerConfig`. It also looks around every 0.15 seconds, for whom to watch and whether an encounter is over.
- Books (`LessonProperties`) and finished plans add the deeds `taught_<skill>`.
- **Reading:** `SleepComponent.read()` is a third way to let time pass beside sleeping and waiting. `DeedsComponent.read()` keeps the minutes per book and
  emits `chapter_read`; `lessons` holds what is read to the end, as in older saves. `HeroTeller` says what it was good for.
- `HeroTeller` brings it onto the screen and lets him think aloud. `HeroReport` says what is in his face. `HeroPanel` is his page.
- **`Recipe`** files are what can be made: on the stove, at the bench, anywhere. `Crafting` turns them, the mending of worn things and the taking apart into `Work`, like everything done with one's hands. What a thing is mended with and what is left of it stands in its `ItemDefinition`.

## Hordes and what comes back

- `Horde` has three phases: quiet, coming (signs all day), here (from the evening on, in waves). It uses the same zombies and the same ways into the house as everybody else. How many come grows with the days.
- `Renewal` works at dawn: others leave something in places that he has cleared, and branches fall, more of them after a storm. The rules for the places, all of them constants or exports of the class:
  - cleared means searched, with at most `LEFTOVERS` things in it. What lies there stays there.
  - not at home, not what belongs to the story, not within `keep_away_m` or in sight, and not on the upper floor he is on.
  - after `empty_days`, at most `most_places` a night, and at most `most_times` per place, each time with less in it (`get_share()`). So it comes to an end.
- A container that others have been in (`LootContainer.refill()`) counts as closed until he opens it. Only then are the finds added, from a random seed with the number `refills` in it, so a loaded game holds the same. In a save it has the word `fresh`.
- Upper floors do not exist while he is away. `Renewal` writes `refills` and `fresh` into what `Storeys.get_left_floors()` knows about them; what must not be filled again is sorted out when the container is loaded.
- `Salvage` is a thing that can be taken apart in steps. `Ripener` is a thing at home that needs time: meat on the rack, onions in jars.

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
  If there is no zombie, the blow lands on a closed door. Without a cursor to aim with, `find_threat()` turns him to the nearest one with nothing in between.
- **Fists** are two `WeaponProperties` without an item, `data/combat/jab.tres` and `cross.tres`. The second follows if asked for soon after the first. They
  do little, tire quickly, do not stop a lunge and break nothing: a way out with empty hands, not a way to fight.
- **A blow is a step.** The body goes 0.9 metres per second into it until it lands. Shoving stands firm, because its point is to gain room.
  The legs may walk on after about half of the way back, at 60 %; the next blow has to wait for the arms.
- **A dodge protects from nothing.** It moves the body 1.3 metres in 0.4 seconds, and a lunge misses because nobody is there. It costs 16 stamina and
  0.7 seconds of pause, so running is faster and cheaper. On guard the eyes stay on the enemy: a step back or aside; otherwise one ducks forward.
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

**`Climb`** is the way through a window. `Zombie.try_window()` asks `WindowWay.find()` for one when the way it is on is at least 2.5 m longer, when two others are at the door already, or when `Bash` has run out of
patience. `WindowWay` measures real paths on both sides of the three nearest windows, counts boards as nine metres, and leads only to rooms from which the prey can be reached without opening a door.
Then: go there, three blows for the glass (or as many as the boards take, `WindowPane.THROUGH_BOARDS`), 2.1 seconds across the sill. Whoever is hit or shoved there is outside again.

- Each state is a small object in `entities/zombie/states/`.
- `ZombiePerception` holds what the zombie *believes*: a cone of vision with line of sight,
  awareness that builds up faster at close range, and the last place it saw or heard something or found a footprint.
- Hearing goes through the `NoiseBus` autoload. Walls and closed doors muffle a noise. The further away it was, the less exactly
  they know where it came from.
- **Listening** (`ZombieListenState`) comes before that when a sound was faint (`ZombiePerception.is_faint()`, `ZombieConfig.clear_share`): it stops, turns its head, and goes to look only after a second sound, or now and then.
- **Search** has three steps: the last place it knows, then the direction in which the prey disappeared, then ever wider circles. It looks
  left and right at every stop.
- **Footprints are a clue, not a scent.** A calm zombie outdoors glances at the ground every 3 seconds, and one glance in three means something to it. If there is a *fresh* footprint in view within
  2.5 m (less in the dark), that is its lead and the way it points is the heading; the rest is the ordinary search. It is never sure of its prey because of it, so it breaks no doors, and
  for a minute after it ignores footprints. The numbers are in `ZombieConfig`, what counts as fresh in `Footprints.FRESH`: about 22 game minutes in calm weather, one or two in a storm.
- **Together:** the growl at the sight of prey sends neighbours within 6 m to the same place. They pass it on only when they see
  the prey themselves. Sociable ones trail after a neighbour, up to four of them.
- **Areas move:** a third are wanderers whose `home` moves along when they roam, and everybody stays closer to where they last searched.
  So a cleared street does not stay empty for ever.

What keeps large groups cheap:

- A zombie decides 8 times a second, or twice a second when it is more than 24 m away.
  Decisions are staggered. Only movement runs every physics frame, and far away and off the screen only every fourth.
- Path queries share one queue: 6 per frame for everybody. Before that, 200 zombies hearing
  the same noise froze the game for 194 ms. Looking for a way through a window needs several of them at once, so only one zombie per frame may do it.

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
- **A new optional field needs no new version:** read it with a default. `player.notes`, the notes that were read, is one. The sister, the home, the
  story, traps and snares are optional sections in the same file: a game from before 0.6 loads, and the story begins where it stands.
  So are the floors of the block (`storeys`), the world events and burning street lamps (`world.events`, `world.lamps`) of 0.7.2.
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
- **The world is pixels, the interface is not.** `Smooth` (`ui/smooth.gd`) draws shapes with soft edges at the resolution of the screen, `SoftBox` is the style box made of it that every
  plate in the theme uses. `ScreenArea.apply` makes everything below it smooth; whatever shows something of the world (`FaceView`, `ItemGridView`, `RaceTrack`, `UiStyle.show_picture`) sets itself back to hard pixels.
- **Every panel is made of the same parts:** `PanelHead` (title, way back, cross, ornament) on top, `Section` as a heading with a hairline, and at most one `MainButton` (`SmallMain` in the bag): what
  one came for. `ui/list_panel.tscn` is the scene of the stove, the bench and the sister; each of them only adds a script. `UiStyle.rise` lets a panel fade in.
- **Colours mean something:** bone grey is fine, amber soon a problem, red a problem, pale blue cold. A colour never appears without a word or a number.
- `SkillView` shows one skill from close up, `LevelPips` its levels. Every number comes from `SkillsComponent` (`get_next_points`, `get_points_today`, `get_value`); `Entry.gain` is what a row of a list says about today.
- `NeedGauges` is the block of rings in the HUD and in the bag. Parts of the HUD behind a panel are not shown, and the plate shrinks to the rest (`SoftBox.cut`). `StatBar` also shows what was just lost or gained, what is out of reach
  (tiredness limits stamina) and what an item would bring.
- `StatBar.can_rest`: a bar that is full fades after a few seconds and is back as soon as anything changes. `DayLine` is the day from midnight to midnight, fed by the clock and by `Daylight.dawn` and `dusk`.
- `ChoiceButton` is one out of a few values (rules of a new game, language, window), with pips for how many there are.
- **What belongs to the device is in `DeviceSettings`,** in a file of its own: volumes, language, window. Texts put together with `tr()` have to be written again when the language changes; `GameMenu._write` does it for the menu, the HUD writes itself
  every frame, and panels write themselves when they open.
- Things in the bag are compared by their properties: `ItemProperties.compare(now)` returns what would change, the first line being the one that counts.
- `ControlsList` shows the keys from the input map, or the buttons of the phone with their pictures (`InputNames.TOUCH_CONTROLS`).
- `Mark` is one of the small icons, tinted. `Condition.ICONS` and `UiStyle.CATEGORIES` say which one belongs to a trouble or to a kind of item, so that a word, a gauge and an item share it.
- `Condition.Line` is a statement with a level, and may have an icon and a number at the right. `ReportLine` draws one, `ConditionReport` several.
- `SisterFace` is her portrait: an expression, blinking, and a mouth that moves for as long as a sentence takes. In a talk the expression is the line's own (`face` in `lines.json`), then how she takes his answer (`DialogueLine.Choice.get_face()`), otherwise how she is.
- `ListPanel` shows `Entry`s as `ListRow`s, in sections. For a `Work` it makes them itself (`_make_entry`): possible or not, and why not. `ItemDetails` is the same for the item chosen in the bag.
- **A panel that closes keeps its second click:** `Main._make_room` tells the player (`Player.ignore_second_click`), or a double click on a button would end in a blow.
- `Interactable` answers the questions of the prompt: `get_action()` (what happens now, empty if nothing does), `get_subject()` (what it is), `is_spent()`
  (nothing left to find) and `get_refusal()` (why not now). The button on the phone is bright or pale by the same answers.
- **`Speech` are the subtitles:** everything said or thought in passing, one voice at a time, at the lower edge. What is said in the same frame is one talk and comes to its end; what would come too late (`MOST_DELAY`) is not said; `is_urgent` cuts everybody short.
  Long texts are cut into parts of two rows. Panels and the bag go before it (`Speech.covers`), `Notices` stand above it and above the list of keys (`Notices.subtitles`, `hint`). Real conversations with answers are the `TalkPanel`.
- `Notices` stacks up to three messages, two while somebody speaks, never the same twice; one at a time and at the top while the bag or a panel needs the space. Above the bag there is room for one line, so it may be as wide as the screen.
- **One thing at a time:** the bag, a note and the panels close each other (`Main._on_panel_toggled`). Nothing is said across the pause menu.
- `WorldPanel` is a panel about something in the world (bed, stove, bench, sister, conversation): the world goes on, and walking away or a blow closes it. Hunger and cold do not.
  What stands behind an open panel in the HUD gives way (`HUD.covers`), so that no half words stick out.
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

**One sheet for the world.** Godot draws neighbours in one call only if they share a texture, and what stands in a street is sorted by depth, so everything is a neighbour of everything.
`tools/art/sheet.py` therefore puts walls and props on `world.png`, with the places in `props.json` and `tiles.json`, and the bakers cut their textures out of it. Whatever stands in the world belongs on it:
one single picture beside it can cost dozens of calls. `test_performance` fails over anything that is not.

The results are ordinary Godot files and are committed, so nobody needs Python to run or edit the game.
Re-baking **overwrites** the baked scenes. Before editing one by hand, move it out of `baked/` or remove it from the baker.

## Adding things

| To add | Do this |
| --- | --- |
| An item | New `ItemDefinition` `.tres` in `data/items/`, an icon of 32 px per cell, two rows in `locale/items.csv`, its ID in `tests/data/item_ids.txt`, and a place in a loot table |
| A weapon | An item with `WeaponProperties`. `look` chooses one of the pictures in the hand, `stance` and `blow` how it is held and used (the actions drawn for that look are in `tools/art/survivor_moves.py`) |
| A movement of the survivor | A pose or cycle in `MOVES` in `tools/art/survivor_moves.py`, re-run the art and the bake, then name it in `PlayerAnimation`; a gesture of the hands goes into `survivor_hands.py` and is named by the `Interactable` |
| A container | New `LootContainerType` and `LootTable` in `data/`, then list the prop in `CONTAINERS` in `tools/bake/prop_baker.gd` |
| A sandbox setting | A property in `SandboxSettings`, also in `to_dict` and `from_dict`, and a row in `CHOICES` |
| Something that is saved | An `entity_id`, `save_state()` and `load_state()`, and a group for `SessionState` |
| A zombie type | New `ZombieConfig` `.tres`, then set it on a `SpawnPoint` |
| A building with loot | `places` in its blueprint, with a kind from `data/places/`, and tables for its furniture |
| A place where zombies may turn up | A point in `arrivals` of the district's blueprint. A test checks that it is free, reachable and away from the house |
| Something usable | Add an `Interactable` child, choose its `gesture` and `arm_m`, connect `interacted`. If it takes a while, override `get_work_seconds()` |
| Something breakable | Add a `HealthComponent` |
| A sound | New `SoundEvent` `.tres` in `data/sounds/`, then `Sounds.play(id, position, self)`. Zombies hear it if `noise_m` is above 0 |
| Warm clothes | `insulation` in the item's `WearableProperties` |
| Something to wear that can be seen | A shape in `BACK`, `HEAD` or `BODY` in `tools/art/survivor_outfit.py`, re-run the art and the bake, then `look` in the item's `WearableProperties`. A test fails for clothes without one |
| Fuel, a lighter, a lamp | `FuelProperties`, `IgniterProperties`, `LightProperties` on the item |
| Something melted or cooked | `TransformProperties` on the item: what it becomes, where, and how much fuel it takes |
| A stove or fire | New `HeatSourceType` in `data/heat/`, then list the prop in `FIRES` in `tools/bake/prop_baker.gd` |
| Weather | New `WeatherType` `.tres` in `data/weather/` |
| A text | New row in `locale/ui.csv` or `items.csv` |
| Something that can be wrong with the survivor | A line in `Condition._get_troubles()`, and `STATE_...` and `EFFECT_...` in `locale/ui.csv` |
| Something she does | An entry in `data/sister/activities.json`, a pose if it needs a new one, an `ActivitySpot` in the blueprint, `DOING_...` in `locale/story.csv` |
| Something she says | A line in `data/story/lines.json` with a topic and conditions, its text in both languages |
| Something that happens by itself | New `WorldEvent` `.tres` in `data/events/`. The tests read its conditions, words, places, loot tables and topics. A new word is one function in `EventWork` |
| A place events can name | A point in `marks` of the district's blueprint |
| A floor or a flat | A plan in `tools/bake/block_floors.gd`: walls, doors, furniture, notes, who is there |
| A chapter, a thought, an event | An entry in `data/story/story.json` |
| Something the story can ask about | A name in `Facts` |
| A recipe | New `.tres` in `data/home/recipes/` |
| An upgrade for the house | New `.tres` in `data/home/upgrades/`, its parts in the blueprint, its effect in `Home.apply()` |
| A building | New plan in `tools/bake/blueprints.gd`, or build it by hand in the editor |
