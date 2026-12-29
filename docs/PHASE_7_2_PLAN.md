# The abandoned floors (0.7.1 → 0.7.2)

Two systems: the five-storey block can be explored from the bottom to the top, and things happen in the settlement
without anybody pressing a button. What the code did before, what was decided, and what stays as it is.

## What was there

| System | Where | What it means for this version |
| --- | --- | --- |
| The world is flat: collision, navigation, sorting, sight, light, noise and saved positions are points on one plane | everywhere | a floor above another cannot simply be drawn 72 px higher: it would share its collision and its paths with the yard behind the block |
| `Building`: rooms, doors, windows, furniture, loot places, temperature; opens up when the player is inside | `world/buildings/building.gd`, baked from plain floor plans | a floor of the block can be a building of its own, without new code for any of that |
| The storeys above the ground are a facade (`Upper/Storey1..4`); furniture lies on the stairs | `tools/bake/building_baker.gd`, `tools/bake/blueprints.gd` | the facade stays, the stairs become real |
| Everything that remembers something has a permanent ID and describes itself | `game/entity_id.gd`, `save/session_state.gd` | the same functions can put a floor away and bring it back |
| Zombies decide on a slow clock, hear through `NoiseBus`, are counted by `Population` | `entities/zombie/`, `world/population.gd` | floors must not count as streets |
| Story events: conditions on `Facts`, a chance per hour, a pause, effects | `narrative/story.gd`, `data/story/story.json` | the world events use the same conditions, facts and effects |
| `Ambience` plays far sounds nobody but the player hears, among them shots | `audio/ambience.gd` | shots that mean something belong to the world, not to the background |
| The radio in the house: a battery buys four programmes from `lines.json` | `Story._listen()` | more to hear, and a radio that speaks up by itself while there is power |

## Floors

1. **Every upper floor is a building of its own, somewhere else.** It stands on the same plane, far outside the map (200
   tiles apart), so nothing on it can meet anything on another floor by accident. Collision, paths, doors, loot,
   temperature, sight and saved positions work there as they are.
2. **Taking the stairs** moves the player to the same spot of the block on the other floor. The picture dips to black for
   less than half a second, in which the floor is loaded.
3. **One floor at a time.** Only the floor the player is on exists as nodes. Leaving it writes it down with the same
   functions as a saved game and frees it. What went by meanwhile, cold rooms and burned down fires, is caught up on.
4. **The settlement below** is the real one, not a painted backdrop: a second viewport looks at the block from the outside,
   72 px higher per floor, and is shown behind the open floor. It exists only upstairs.
5. **Nobody sees through closed doors.** On the upper floors a room stays dark, and whoever is in it unseen, until a door to
   it stands open.
6. **The others use the stairs as well.** Whoever hunts the player follows after the time it takes to walk. Noise goes
   through the ceiling, weaker with every floor. A closed door between them and the stairs keeps them where they are.
7. **Five floors, five characters.** Two: families that left within an hour. Three: those who stayed and barricaded
   themselves. Four: what became of it. Five: the last ones, and somebody who listened to the radio.
8. **Ways in**: open, closed, locked (crowbar, force, or a key that lies somewhere in the block), nailed up, broken down.
   Ways out: the stairs, and on the third floor a rope of knotted sheets that leads down but not up.

## World events

1. **Data**: one resource per event in `data/events/`: when it may happen (the conditions the story uses), how rare it is,
   how long it and its kind stay away afterwards, and what it does.
2. **A scheduler** looks around at uneven intervals, not at fixed ones, chooses by weight among what fits, and holds back
   while the player fights, reads, talks, works or sleeps lightly.
3. **Every event changes something** that is really there: shots pull zombies to that side of the settlement, a front
   comes in through the existing weather, footprints lead to where somebody went, a door that is found open has been opened
   by one of them, and what lies in the snow can be picked up.
4. **The radio** gets more programmes, and between them voices that say something about the settlement: where a bag was
   left, that a front is coming, that somebody on the fifth floor used to answer.
5. **No power outage as such**: there has been no power in the settlement since before the first day. What can happen is the
   opposite, for some minutes: a street lamp that comes on, and goes out again.

### What became of it

- **19 events** in seven kinds. By itself, in a simulation of 60 days, 3.6 of them happen a day; no more than a fifth are the same one, and there were three blasts.
- **What somebody has lost is limited.** The first version left a bag at the end of every trail, 32 in 20 days if one did not look for them. Now three wait at most, and then nobody loses more.
- **A trail always leads somewhere:** to something lost, or to one of them, who then stands there. A door that was shut stands open because one of them went in, or because somebody was there.
- **The radio lets itself be answered:** Nomin and Temuulen speak after it, not over it.
- **Shots in the background are gone.** They sounded the same and meant nothing.

## What does not change

Combat, inventory, movement, what Nomin does and needs, the zombies in the streets and how they come back, the loot of
0.7.0, chapters and objectives. Format 3 of saved games stays: floors and events are extra entries that older saves do
not have, which means "nobody has been there yet".

## Tests

`test_floors`: entering, leaving, moving between floors, stairs and paths, doors, keys, loot that stays, zombies in rooms
and on the stairs, noise, cold, saving on every floor, older saves, touch. `test_events`: conditions, cooldowns, rarity,
holding back, each effect, radio, weather, saving. Both run with all the others on Godot 4.8 and 4.7.2.
