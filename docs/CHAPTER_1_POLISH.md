# Chapter 1 polish: audit and plan (0.6.3 → 0.6.4)

A refinement release. **No new systems, people, zombies, places, weapons or chapters.** Before any code was changed, all scripts of the systems
below were read, the main screens were photographed (PC and touch), the contents of the whole settlement were counted in ten different worlds,
and 40 zombies were sent through it 240 times.

## What exists already

| System | Where |
| --- | --- |
| Hunger, thirst, warmth, tiredness, stamina | `components/needs_`, `body_temperature_`, `rest_`, `stamina_component.gd`; in words: `game/condition.gd` |
| Day, night, weather, room climate | `world/climate/`: `game_clock.gd`, `daylight.gd`, `weather.gd`, `room_climate.gd` |
| Fire, wood, cooking | `world/heat/heat_source.gd`, `home/home_stove.gd`, `home/recipe.gd`, `ui/home/stove_panel.gd` |
| The house: upgrades, repairs, boards, traps, visitors | `home/home.gd`, `home/work.gd`, `home/trap.gd`, `home/home_watch.gd`, `ui/home/work_panel.gd`, `world/props/door.gd`, `window_pane.gd` |
| Bag, cupboards, loot | `inventory/`, `items/`, `loot/`, `ui/inventory/` |
| Combat and zombies | `combat/`, `entities/player/player_strikes.gd`, `entities/zombie/` |
| Nomin | `entities/sister/`: body, mind, needs, senses, care, report; `narrative/` for what she says |
| Interface | `ui/`, one design language, see [QUALITY_AUDIT.md](QUALITY_AUDIT.md) |

## What the brief assumes and the game does not have

**There is no seven-day limit and there is no horde.** The story has four chapters without an end date, and zombies come to the house one at a time
(`HomeWatch`). A countdown and a siege would be new systems, which this task rules out, so neither was added. Everything that prepares for them
exists: doors that wear out, boards, traps, exposure of the house, visitors. See "Questions" at the end.

## Findings

**A: a bug, or something that hurts decisions. B: inconsistent or unfinished. C: feel.**

### 1. Daily survival

| # | Finding |
| --- | --- |
| 1A1 | Hot food says "Warmth +20", but it only warms Nomin. For the brother that number does nothing |
| 1A2 | The stove, the work bench, the bed and Nomin close themselves whenever hunger or cold costs a point of health, every few seconds: exactly when one needs them most |
| 1A3 | "Food for 5 h, water for 3 h" counts only the bag, even at home beside full cupboards, and forgets that two people eat |
| 1A4 | Whoever waits at home is found twice as often as whoever sleeps: `HomeWatch` and `SleepComponent` both send visitors |
| 1B1 | Nobody notices the stove going out: not a word, neither before nor after |
| 1B2 | A day has no beginning. Nothing tells in the morning how things stand |
| 1B3 | A saved game continues with the new weather fully there |
| 1B4 | A storm is announced, its end is not |
| 1C1 | Eating, drinking and bandaging have no movement |
| 1C2 | A point lost to hunger flashes as red as a bite |

### 2. The house

| # | Finding |
| --- | --- |
| 2A1 | **Half of the upgrades cannot be built.** All of them need 6 felt and 4 sheets of metal. In ten worlds the whole settlement held 0 to 8 felt and 0 to 3 sheets. "Felt on the walls", which chapter 2 asks for, was possible in 2 of 10 |
| 2A2 | Stepping on the nail board tells a zombie exactly where the brother is, wherever he is, and makes it sure enough to break doors down |
| 2A3 | "Better stove … room for more of it": it has not |
| 2B1 | The stove says how many pieces of wood there are, not how long they last, nor what one more piece brings, nor whether it is enough until morning |
| 2B2 | Melting snow and thawing buuz need the stove, but the stove does not offer them. One has to know that it is done from the bag |
| 2B3 | Nothing tells how well the house holds. A door shows its state only in the list of repairs |
| 2B4 | While the front door is being beaten down there is only the noise, and nothing says when it has given way |
| 2B5 | Four broken windows are eight presses and four times opening the panel. When something is finished, nothing says so |
| 2B6 | The pause between two victims of a trap runs on the real clock, also while the game is paused |

### 3. Exploring and looting

| # | Finding |
| --- | --- |
| 3A1 | When Nomin drinks by herself, the empty bottle is gone |
| 3B1 | Felt, wire, metal and planks do not say what they are good for |
| 3B2 | Unpacking a full bag into six cupboards is one click per thing. Cupboards cannot be sorted and do not say how full they are |
| 3B3 | Something dropped where it does not fit goes back without a reason |

### 4. Combat and zombies

| # | Finding |
| --- | --- |
| 4A1 | The same as 2A2: whatever hurts a zombie counts as the brother |
| 4B1 | A blow for which there is no breath left does nothing but blink a small bar |
| – | Navigation is sound: of 240 walks across the settlement 11 paused for two seconds at a corner, none got stuck. Damage, balance and timing were tuned in 0.4 and 0.6.1 and stay |

### 5. Nomin

| # | Finding |
| --- | --- |
| 5A1 | As long as the conversation is open she stays where she is, even if a zombie comes in |
| 5B1 | Standing at the door to greet him, helping or just around, she looks at the wall and not at him |
| 5B2 | With the stove out she goes on playing until she is ill |

### 6. Interface

| # | Finding |
| --- | --- |
| 6B1 | A new thought is announced ("On your mind: …"), a finished one just disappears |
| 6B2 | On a phone one has to hit "Next" in a conversation, though the whole panel is free |
| 6B3 | Work shows "Building …", whatever it is |

## Plan

One step at a time, each with its tests, a check of old saves and a look at the touch version before the next.

1. **Daily survival:** 1A1–1A4, 1B1–1B4, 1C2. Then the movement for eating, drinking and bandaging (1C1).
2. **The house:** materials first (2A1), then 2A2, 2A3, the stove (2B1, 2B2), how the house holds (2B3, 2B4), working (2B5, 2B6, 6B3).
3. **Looting:** 3A1, 3B1–3B3.
4. **Combat:** 4A1 with 2A2, 4B1.
5. **Nomin:** 5A1, 5B1, 5B2.
6. **Interface:** 6B1, 6B2, then PC and phone screens again.

**Not planned:** any change to the map, the save format, the architecture or the numbers of combat.

## What became of the findings

All of it is in 0.6.4, except where it says otherwise. The save format is still 3.

| # | Now |
| --- | --- |
| 1A1 | Hot food warms whoever eats it: `BodyTemperatureComponent.warm_by()`. Buuz are hot too, as their name says |
| 1A2 | Only a blow by somebody closes a panel. Hunger and cold do not |
| 1A3 | In the house the line counts bag and cupboards, for both. Outside it counts the bag, and says so |
| 1A4 | `HomeWatch` rests while he sleeps *or waits* at home |
| 1B1 | She says so when the fire has 40 minutes left, a message comes when it is out. Only for somebody who is there and awake |
| 1B2 | One line in the morning, or when he gets up: day, cold outside, food for both, wood |
| 1B3 | Wind, snow and light are saved as they are. Optional fields; older saves load as before |
| 1B4 | "The storm is letting up" |
| 1C1 | Three new movements (eating, drinking, treating a wound) and one for doing it crouched, 8 directions, with ways in and out |
| 1C2 | Only a blow flashes |
| 2A1 | Loot tables can hold something **certain** beside chance. Mother's cupboard, father's tools, the van and the garages do. In 600 simulated worlds felt for the walls and metal for the door were always there, and everything can be built in 87 % |
| 2A2, 4A1 | Nails tell a zombie nothing. It gets up and goes on with what it was doing |
| 2A3 | Twelve hours instead of ten |
| 2B1 | "Lasts until morning", with a fire that still burns when he gets up, or how many pieces are missing; what one piece brings; hours in all that burns |
| 2B2 | Hot buuz and melted snow stand in the stove's list |
| 2B3 | The work bench begins with the state of doors, gates and windows, how visible the house is, and the material at hand. A door says "battered" or "about to break" when one stands before it |
| 2B4 | Two messages with the name of the door |
| 2B5, 6B3 | The panel comes back after the work, on the next one of the same kind. "Working: Back gate", then "Done: Back gate" |
| 2B6 | Game time |
| 3A1 | The bottle goes back into the cupboard |
| 3B1 | "Good for: Felt on the walls, Warmer beds". What is already built is left out |
| 3B2 | "Stack same" puts everything where its kind already lies. Cupboards sort and show their weight |
| 3B3 | It says why: too heavy, no room for that |
| 4B1 | **The finding was wrong.** He already gasps with every blow he has no breath for, and as long as he is exhausted. Nothing was changed |
| 5A1 | A scare closes the conversation and she runs to hide. Whoever comforts her where she hides may go on |
| 5B1 | While she greets, helps or stands around she turns to him within three metres, not when she looks out of the window |
| 5B2 | Cold and no fire: she goes under her blankets, says why, and gets up when it burns again |
| 6B1 | "Off your mind: …" |
| 6B2 | A tap anywhere on the panel goes on. A question waits for its answer |

### Found on the way

| Finding | Now |
| --- | --- |
| The bag beside a big chest was wider than a 16:9 screen, on the phone and on the PC | What is worn, and then the gauges, step aside when there is no room |
| Without aiming (Space, touch) he turned to the nearest zombie, also to one behind a wall, and struck the wall | Only to somebody he could hit |
| Opening the stove or talking left the open bag standing behind it | One thing at a time |
| On the phone a long message lay over the button that closes the bag | One line above the bag |
| What Nomin said could be read through the pause menu | Not any more |

### Looked at and left alone

- **Combat numbers.** A fight against two and three zombies was simulated 84 times each, with and without a preference for those who still stand. No gain, so nothing was changed.
- **Navigation, senses, sound detection.** No fault found, see 4.
- **Zombies never strike windows,** only doors. Boards matter for light, cold and being found, and the bench now says so. Changing it would be a new threat, not polish.
- **Rules of hunger, thirst, tiredness and cold.** Only hot food is new, and that the game says what it knows.

## Questions

1. **Seven days and a horde.** The task describes chapter 1 as seven days that end with an approaching horde. The game has neither (see above). If chapter 1 should be that, these are the pieces that are missing, and
   each is a new system: a day on which it ends, signs that it comes closer, many zombies that go for one house, and what "survived" means afterwards. What prepares for it exists.
2. **What chapter 1 is.** In the game it is a few thoughts on the first day ("See how Nomin is" and what follows), and chapters 2 to 4 begin when enough has happened, or at the latest on days 4, 8 and 13. A chapter of seven days would replace that order. Old saves
   would then need a rule for where they continue.
