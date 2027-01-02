# 0.9.0: Chapter 1 as a whole

**Chapter 1: prepare before the world freezes. Chapter 2: survive with what you have.**

## What was there, and what was missing

Everything was read before anything was changed.

| System | What works and stays | What was missing |
| --- | --- | --- |
| Story (`narrative/`, `data/story/story.json`) | Chapters, objectives, events, conditions by name, cards, two languages | No goal for the week, no date, no end. The chapters had no connection with the winter |
| Weather (`world/climate/`) | Spells by world seed, wind, snow, sight, temperature, rooms, stoves, the body | The mean temperature was the same for ever. Winter never got worse |
| House (`home/`, `data/home/upgrades/`) | 17 works with steps, costs, time, visible parts, effects in numbers | Nobody could tell whether the house was good *enough*, because there was nothing it had to be enough for |
| Plans of the day (`narrative/day_plan.gd`) | Three each morning, by how things stand | No main goal of the day |
| Loot and renewal | Measured in 0.7.6 and protected by tests: something to find on every day, three refills at most per place, never endless | Nothing. It is not touched. It simply ends when the winter closes the door |
| Nomin | Needs, fear, trust, her own day, hundreds of lines | Nothing she says or feels knew about the winter that is coming or about what stands in the cupboards |
| Hordes, events, neighbour | Work | Did not know a winter in which nobody can be outside |
| Saving | Every system saves itself | A place for the season, the verdict and Chapter 2 |

## How it goes

| Days | | |
| --- | --- | --- |
| 1 to 7 | **Prepare** | Normal winter, mean −21 °C. One main goal a day, beside the three plans. The clock plate counts the days until the great cold |
| 7, evening | Signs | It gets stiller and colder |
| 8 | **The front** | About ten degrees colder, wind, snow. Short ways only |
| 9 | **Extreme cold** | Twenty degrees colder. Outdoors is highly dangerous |
| 10 | **The end of outside** | Nearly thirty degrees colder and a storm that does not stop. As soon as he is at home he can close the door for good, or fetch one last thing. Around noon the snow decides |
| | The verdict | Six things are counted, and told on a card |
| 10 to 16 | **Chapter 2** | The door is snowed in. All there is, is in the house |
| 16 | The thaw | The door can be dug free. Normal winter and free play go on |

Nothing happens at midnight. The end of Chapter 1 waits until he is at home and awake.

## The parts

- **`Season`** (`world/climate/season.gd`, a node of the session, saved under `world.season`): the day the great cold begins, where between the stages (`data/season/*.tres`) the world is, and the phases PREPARE, FREEZE, SHUT_IN, THAW. `Weather` takes its temperature, wind, snow and sight from there as limits; rooms, body, sight, footprints, noise and sound already follow the weather.
- **`Readiness`** (`game/readiness.gd`): food, firewood, house, warmth, supplies, Nomin, each from 0 to 100 % and each with what is missing. The same numbers on the page *Winter* of his panel, in the goals of the day, in what Nomin feels and in the verdict.
- **Goals of the day** (`story.json`, "goals"): seven themes. What is done already is skipped for the next that is not.
- **Chapter 2** (`narrative/long_night.gd`, `story.json` "trials", `lines.json`): decisions that depend on how well he has prepared. Each has a way out with what one has.
- **Visible winter**: snow grows over the whole settlement, drifts rise at the house, icicles at the roof, ferns of ice on the windows, thick when it is cold inside, and white walls in the store room when that freezes.

## Rules that were kept

- No save becomes unreadable. Old games get their winter: those up to day 5 on day 8, later ones three days after they are loaded.
- The preparation days are not harder than before. What makes the cold worse only counts once the great cold has begun.
- Nobody dies at once, and there is always something one can still do.
- The portrait, the characters, controls, combat and the inventory are not touched.
