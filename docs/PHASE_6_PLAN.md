# Phase 6: The Beginning

**Done in 0.6.0.** What changed on the way is in the [log](DEVLOG.md).

A story for the sandbox: two siblings, one house, one winter. What was there before stays as
it is; everything new hangs on it.

## What exists and is reused

| Needed for | Already there | How it is used |
|---|---|---|
| The family house | blueprints, `BuildingBaker`, `RoomClimate` | one more blueprint with a pitched roof |
| Her steps | `IsoBody`, `PathFollower`, `DirectionalAnimator` | the same as for zombies |
| Her hunger, cold and sleep | `GameClock.ticked`, `RoomClimate`, `HeatSource`, food with `ConsumableProperties` | she eats the same food and freezes in the same rooms |
| Her fear | `NoiseBus`, zombies, weather | she hears what zombies hear |
| Danger for the house | `Shelter`, `ZombieState`s, doors with health | visitors come to the house as they come to a sleeper |
| Heating | `HeatSource`, `FuelProperties` | a home stove is one more `HeatSourceType` |
| Building and cooking | `TaskComponent`, items as materials | one list of work with costs, for both |
| Clues | `Note`, `NotePanel`, `NoteReader` | photographs, letters and the telephone are notes with other pictures |
| Saving | `SessionState`, `EntityId` | three more optional sections in the same file; format 3 stays |

## Conflicts found, and what was decided

1. **No room for a house.** The map is full, and things in it may not move, because saved games
   know them by their place. So the settlement grows by 16 tiles to the east. Everything else
   keeps its coordinates.
2. **The start.** New games begin in the house instead of the courtyard. Saves from 0.2 to 0.5
   go on where they were; the sister waits at home, and the first thing on the survivor's mind
   is to go to her.
3. **Zombies know only one prey.** They keep it that way. They do not hunt a child: they come
   for smoke, light and noise, and break down doors. She hides. Getting hurt is a matter of
   being too close to one for too long, and is told in words, never shown.
4. **Losing her.** If her health runs out the story is over, in the same way as when the survivor
   dies: one screen, and the last save.
5. **The survivor was drawn as a grown man.** He is 16 now: the stubble goes.
6. **Hunger runs in real time, the clock does not.** Her hunger and warmth follow the survivor's
   rule, so that short days do not double the food one has to find. Sleep and moods follow the clock.

## Her

`entities/sister/`: a body (`Sister`), needs (`SisterNeeds`: food, warmth, health, happiness,
fear, energy), and a mind (`SisterMind`) that chooses among activities. An activity is data:
where it can be done, when it is likely, what it does for her, how long it lasts. What she did
lately is less likely, so no two days are the same. The places are `ActivitySpot`s in the house.

## Words

`data/story/*.json`: lines with conditions ("evening", "hungry", "chapter 2", "has a doll").
One evaluator (`Conditions`) and one source of facts (`Facts`) for dialogue, objectives, events
and radio. A line that was said rests for a while. Lines may lead to answers.

## Story

| Chapter | In this version |
|---|---|
| Prologue, The Ordinary Life | opening texts; the house tells the rest |
| 1, The Collapse | the telephone, the first evening, securing the house |
| 2, The First Winter | food, fuel, insulation, a storm |
| 3, Silent Neighbors | somebody lives across the street and never opens; one can leave things |
| 4, The Lost Signal | the radio, a signal at night, a trace of the parents |
| 5, Beyond the Village | **not in this version.** The data format allows for it; the game does not pretend |

Objectives are what is on his mind, not a list to work off. Nothing is locked behind them, and
the parents' fate stays open.

## Left out, on purpose

- She does not leave the house, fight or carry.
- No hunting with weapons: there are no animals in the game. Snares for hares are the exception.
- No face-to-face survivors, no map beyond the settlement.
