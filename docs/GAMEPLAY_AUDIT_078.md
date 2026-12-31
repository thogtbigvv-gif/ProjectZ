# The systems of chapter 1: audit for 0.7.8

**The task:** improve what exists, add nothing that does not belong to it. Zombies vanish after the first days, loot runs out before day 3, and leaving the house should be a decision, not an errand.

**The answer in short.** Both reports are right.

- **Zombies:** whoever fell was replaced far too late, and the rule that keeps a cleared street quiet had shut most of the map, its edges included. Nobody who was left ever went anywhere else.
- **Loot:** 0.7.6 had repaired what comes back, but not how fast it goes. A cupboard took less than a second, so a whole settlement fitted into two days.
- **Nomin:** nothing he did about *time* mattered to her. Ten hours alone every day left her as cheerful as two.

## How it was measured

- **A whole life in the real game world,** with zombies, sight, sound and doors. A simulated player goes out for two game hours a day, six to eight days long, four runs for each version. One kind fights whoever comes near, the other avoids them.
- **The loot of a week,** with the simulated player of 0.7.6 in three ways: *rushes*, *steady*, *careful*. New: he can lose 10 s for every zombie on his way and 15 s for every locked house.
- **Nomin's days,** with a brother who is away for 2, 4, 6 or 10 hours a day.
- **What this is not:** a simulated player knows no fear, does not get lost and does not get bored. Nobody has played these days by hand.

## What was found in 0.7.7

| | Question | Answer |
| --- | --- | --- |
| 1 | Why do the zombies vanish? | Each fallen one needed 20 hours on average to be replaced, and only one could be on the way at a time. Somebody who kills five a day is faster than that. From day 2 to day 6 there were 6.5 on an average morning, of the 12 to 15 that should be there, and 3 on the worst |
| 2 | | Around every fallen zombie, 18 m stayed quiet for days. After 2 to 8 of them, 30 to 82 % of all places where somebody may arrive were shut, **and so were the edges of the map**, where people come from who know nothing about it |
| 3 | | Those who were left stayed within 7 m of their place for ever. A street that had been cleared had no neighbours who might come by |
| 4 | | While somebody merely *looked for* the player, nobody could arrive |
| 5 | How does a zombie hear? | Yes or no. Every faint sound was a lead, and the zombie went to the exact spot. Nothing in between, so sneaking past somebody who has heard something did not exist |
| 6 | Why is everything looted by day 3? | A search took 0.6 to 1.4 seconds. Somebody quick had opened 100 % by the evening of day 2 |
| 7 | Are the contents wrong? | No. Food, wood and medicine last with every kind of player, and each kind of building has its own things (0.7.6). So no table was changed |
| 8 | Does one place empty another? Does loading reset anything? | No, and there are tests for both |
| 9 | Does it matter to Nomin how long he is away? | Hardly. Joy 90 to 100 and growing trust with 2, 6 **and 10** hours alone a day: she played by herself, and coming back always made up for everything |
| 10 | Does the state of the house matter to her? | No. A broken door let the cold in, but a child slept beside it as well as behind a bolted one |
| 11 | Does it matter for visitors? | Too little. They came from 40 m only, and as there were few zombies, there were 0 to 3 visits in eight days, whatever the house looked like |
| 12 | Do the plans of the day fit the story? | Not all. "Walk", "sneak for two minutes" and "dodge four times" were exercises without a use, "kill three" was offered when nobody was near, and there were days without a single plan for her or for the house |
| 13 | Does he hesitate to leave? | He said nothing. The goal that is always there was "Stay alive" |
| 14 | Words above the heads | Speech bubbles lay over the picture, one for everybody at the same time, moved with the people, and vanished behind panels (reported by a player) |

## What was changed

### Zombies

| Cause | Change | Where |
| --- | --- | --- |
| 1 | Replaced after 10 hours on average instead of 20. Still one at a time, on foot, and never in sight | `world/population_config.gd` |
| 2 | Quiet for 11 m instead of 18, and **never at the edge of the map** | the same, `world/population.gd` |
| 3 | **They move on:** about every five hours, one that has nothing better to do goes to another part of the settlement, where there are fewer | `Population._move_on()` |
| 4 | Only a hunt keeps others away | `Population.let_in()` |
| 5 | **Listening:** a faint sound makes it stop and turn its head for a second or two. If there is another one, it comes. If not, it comes to look now and then, or forgets. Something loud or close is still a lead at once | `states/zombie_listen_state.gd` |

Their number at the start, health, speed, sight and strength are unchanged. There is no respawning around the player: everybody arrives out of sight and walks.

### Loot

| Cause | Change |
| --- | --- |
| 6 | **Searching takes 1.6 to 3.8 seconds** in furniture, cars and rubbish. An open heap of wood or coal takes as long as before, because there is nothing to search. What is found, how much of it, and what comes back has not been changed |

### The house and Nomin

| Cause | Change | Where |
| --- | --- | --- |
| 9 | After two hours alone, playing by herself is less and less fun. A welcome is worth most after about four hours. After five it is worth less, and whoever leaves her for a whole day finds a sad child who trusts him less. All of it can be made up for | `SisterNeeds.get_zest()`, `welcome()` |
| 10 | Broken doors and windows keep her awake and afraid, a stronger door, boards and the line with tins calm her. The work bench says so | `Home.get_worry()`, `ui/home/work_panel.gd` |
| 11 | Visitors come from 60 m, each less likely than before. **What counts is how the house looks from the street:** light, broken doors, bare windows, smoke | `game/shelter.gd`, `home/home_watch.gd` |
| – | Her panel shows how much she trusts him, because it changes more now | `ui/sister/sister_panel.gd` |

### Reasons to go, and to come back

- **One of the three plans of the day is always for her or for the house.** New among them: be home by dark, a fire that lasts through the night, meals for her in the cupboard, cheer her up. All of them read things that existed before.
- The three exercises are gone. "Fight" is offered only when somebody is near the house, "search" only when something is short.
- **When he leaves, he looks back:** what is not in order at home (no food for her, a dying fire, a broken door, dusk), or why it is hard anyway.
- The goal that is always there says **"Keep Nomin safe until they come home"**.

### What is said and thought

**Subtitles at the lower edge,** instead of words above the heads: always in the same place, with the name in front, in letters twice as large as before on a PC.

- One voice at a time. An answer waits until the question is over. Something that would come much too late is not said at all.
- Two rows at most. A longer text comes in parts, cut between sentences if possible.
- A cry for help does not wait: it cuts everybody else short.
- Messages stand above the words, and there are fewer of them while somebody talks. On a phone the words keep clear of the stick and the buttons.
- A panel or the bag that needs the place gets it. The words come afterwards, if it does not take too long.

## Before and after

**Zombies.** Two hours outdoors every day, average of days 2 to 6, four runs each:

| | 0.7.7 | 0.7.8 |
| --- | --- | --- |
| On the map in the morning (12 to 15 are meant to be there) | 6.5, at worst 3 | **11.2, at worst 8** |
| Left in the evening | 2.6 | 3.8 |
| Met during the outing | 4.6 | 7.5 |
| Somebody within 20 m | 37 % of the time, at worst 8 % | **62 %, at worst 23 %** |
| Longest stretch with nobody near, of the whole outing | 61 % on average, at worst 93 % | 43 %, at worst 71 % |

Clearing the streets still pays: the evening is quiet. But it is quiet for a day, not for good. If *every* zombie is killed at once, about nine of twelve are there again after a day.

**Loot.** Closed places that had been opened, by the evening of each day:

| | 0.7.7 | 0.7.8 |
| --- | --- | --- |
| rushes, meets nobody, no lock in the way | 100 % on day 2 | 42 to 46 % on day 1, 96 to 100 % on day 2 |
| rushes, with zombies and locks in the way | not measured | **42 % on day 1, 89 % on day 2**; 27 full places on the morning of day 3, among them 2.6 days of food |
| steady | 91 % on day 7 | **60 % on day 7**, 44 places still full |
| careful | 60 of 105 full places left on day 7 | 77 to 79 left |

**Nomin,** after a week of the same day every day:

| Hours alone a day | Joy in 0.7.7 | Joy in 0.7.8 | Trust in 0.7.8 (40 at the start) |
| --- | --- | --- | --- |
| about 4 | 90 to 100 | 82 to 100 | rises to 49 |
| 10 | 90 to 100 | 44 to 55, and afraid when he comes back | falls to 28 |

Her health was 100 in all of them: what suffers is she, not a number that ends the game.

**Visitors at night,** expected per day with the settlement full: a neglected house 1.3 to 1.9, a well-kept one 0.45 to 0.5. On the first day 0.4 and 0.1.

## What was looked at and left alone

- **Hunger, thirst, warmth, tiredness, wounds, costs of building.** With all three kinds of players, essentials never ran out in the simulated weeks, with one exception: a careful player in one of three worlds had too little wood on day 2. That is a mistake one can make and recover from.
- **Without a fire at night Nomin does not live to see the next noon.** Hard, but she says so, the HUD says so, and it is what the story is about.
- **The number of hits, the strength of zombies, the horde.**

## What remains

- **Somebody who does nothing but search,** meets nobody and finds no door locked still opens 96 to 100 % in two days. With zombies and locks in his way it was 89 %, and 27 places were left on the morning of day 3. After that, the settlement gives him about 14 places a day.
- **The simulation crashed in 3 of 24 long runs,** in 0.7.7 as well, always inside the sound mixer of Godot, never in the game. The most likely reason is the simulation itself: the engine throws away the volume of a sound two pictures after it has changed (seen in the source of Godot 4.4, the closest version that was at hand), which is 33 ms in the game, but less than one when a week is simulated in minutes. It could not be provoked with 1.9 million sounds, and no test suite has ever ended like that.
- **None of this was played by hand,** and not on a real phone.
