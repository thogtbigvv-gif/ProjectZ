# Development log

## 2027-01-02 · The house, and what one has to know for it

Version 0.10.0. The task: turn the family's house into a base for the long run, and tie its development to books. Audit, plan, and what was built: [HOUSE_0_10_0.md](HOUSE_0_10_0.md).

### What is new

| | |
| --- | --- |
| **Books in chapters** | A chapter takes an hour of the day, by daylight, a lamp or a fire. Each one opens something. Whoever is disturbed goes on where he stopped. Nomin listens |
| **Knowledge** | A page that says what every chapter opens, and where to look for the books he has not got |
| **Two books** | "Houses That Stay Warm" in the corner shop, and mother's kitchen notebook, which lies at home from the first day |
| **Inner doors, water, kitchen, medicine** | Four new upgrades in nine steps, and a third workbench |
| **Shutters, beds, electric light** | Keep warmth, give more rest, make reading faster |
| **Seven recipes** | Three dishes; planks, felt, nails and bandages out of what lies in heaps, always at a loss |
| **Behind the snowed-in door** | Work outside waits for the thaw. Two scenes and three remarks are new, and plans to read and to fill the barrel |
| **The list of the house** | Six groups with what is built of each. Every entry says what it does, how long it takes, which book and skill it needs, and what is missing |

### Decisions

- **Knowledge alone builds nothing.** It is one of up to four things: book, skill, material, time.
- **What somebody has stays.** Old houses keep their steps, and a book that was read counts as read to the end.
- **Nothing is invented twice.** Reading is the third way to let time pass, beside sleeping and waiting. Water is counted in the bottles that there are already.
- **Everything new is indoors**, so that none of it can be out of reach in chapter 2.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Fences and roofs were built through a snowed-in door | No step knew where it lies | `HomeStep.is_outdoors` |
| One could hardly see what was about to be built | The ghost breathed down to a third of its strength | It never goes below 62 % |
| The kitchen promised 30 % more food | It is the chance of one more portion | The panel says so |
| A book nobody could pick up | It lay behind a mattress | It lies behind the counter |

**Tested:** all 50 suites on Godot 4.8 and 4.7.2, about 145,000 checks each. In the last full run one test stopped, because its list of cupboards that begin empty lacked the three new ones. The list and one number in the panel ("0 %" instead of "+0 %") were corrected, and the suites for loot, house, functions and knowledge passed on both versions. New: `test_knowledge.gd`. The winters of four players and the weeks of looting hold with the new costs, older saves load, and the new screens were looked at on a PC and a phone size. Not on a real phone or a real Windows PC, and nobody has played it through by hand.

## 2027-01-02 · Prepare before the world freezes

Version 0.9.0. The task: make a whole game of chapter 1, with the systems that are there. Seven days to prepare the family's house, then a winter in which nobody can be outside, then chapter 2 inside the house, which depends on how well they have prepared. What was read, found and planned: [CHAPTER_1_0_9_0.md](CHAPTER_1_0_9_0.md).

### What was missing

Nearly all systems were there and worked: the house with its steps, stove and rooms, loot, Nomin, weather, story, plans of the day. But nothing held them together. The winter was the same for ever, so no stove, no plank and no tin was ever *needed for* something. There was no date, no answer to "is this enough?", and no end.

### What is new

| | |
| --- | --- |
| **The season** | Ordinary winter for seven days. From day 8 on colder, windier and whiter, until the temperature outside is close to fifty below on day 10. Rooms, body, fire, sight, noise and zombies feel it |
| **The goal of each day** | Seven themes. What is done already is skipped |
| **Ready for the winter** | Food, firewood, house, warmth, supplies, Nomin: how much, and what is missing. Under the clock in one line, on his page in full |
| **The last day** | At home he is asked whether he shuts the door. If he does not, the snow does it around noon, never in the middle of something and never at midnight. A card tells what the week has brought |
| **Chapter 2** | Six days. Portions, stove and flue, snow at the door for water, repairs, stuffed cracks, one room instead of five, and questions that depend on what he has built and brought |
| **The thaw** | The door opens, what has happened is told, and the settlement is there again |
| **The house in winter** | Snow on the ground and on the roof, icicles, drifts, a buried door; ferns of ice on the windows that follow how warm it is inside; white walls in the store room |
| **Sound** | The wind in the chimney, rafters under the snow, wood that cracks in the frost |
| **One step more** | A wood rack beside the warm wall. Until now there was no room for the wood of a week |
| **Nomin** | She feels what is in the cupboards and how bad it is outside. Full shelves calm her, empty ones frighten her, and she has something to say about all of it |

### Decisions

- **The week is not harder than before.** Loot and its renewal are as they were measured in 0.7.6: on day 7 there is still something in the cupboards of the settlement, and nothing is endless.
- **One place counts.** Everything that says how ready they are reads `Readiness`.
- **Every question has an answer that costs no material,** and nobody dies at once: hunger, cold and illness work more slowly behind the closed door.
- **Visitors, hordes and events pause** while the door is shut. The winter is the enemy then.
- **Old saves get their winter:** up to day 5 on day 8, later ones three days after loading.

### How it was balanced

Four players were simulated through the ten days and live on as tests (`test_shut_in.gd`):

| Prepared | Ends |
| --- | --- |
| Well | Both well, never below 12 degrees, wood left over |
| Modestly | Through, with almost nothing left |
| Carelessly, but he fights for it | Through, badly: furniture and fence are burned |
| With a fifth of it | Not through, though not in the first hours and not without having been asked |

Can a week be enough? Whoever searches 25 to 30 places a day goes into the great cold with food for more than the six days and with wood for all of it. With 12 to 16 places a day it is a third to a half, and that is a hard winter (`test_economy.gd`).

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| The house went cold beside a burning fire | The flue was full of soot after six days, and sweeping it took a rag nobody had | No rag is needed while the door is shut, and both speak of it |
| She was worn down before the door was even shut | Mercy only began with the closed door, the cold two days before | It begins with the cold |
| In the morning he counted food for 2.5 days, on his page for 3.6 | Two ways of counting: out and about, or quietly at home | One number, for the way they live now |
| The chimney vanished under the snow | The snow behind it was drawn over it | Its shape is left out of the picture |
| Drifts hid the rooms | They lean against walls that disappear when one is inside | They go with the walls |

**Tested:** all 49 suites pass on Godot 4.8 and 4.7.2 (135,221 and 135,224 checks), without a warning. After that one test was added and one extended, and their two suites were run again on both. New: `test_season.gd`, `test_long_night.gd`, `test_shut_in.gd`. Saving and loading is tested in every phase, and every screen was looked at on a PC and a phone size. Not on a real phone or a real Windows PC, and nobody has played the ten days by hand.

## 2027-01-02 · Errors of logic

Version 0.8.1.2. The task: find all errors of logic and fix them. Every script of the game was read, system by system. What looked wrong was first shown to be wrong by a test that failed, then fixed. Nothing new, nothing redrawn, no number of the balance changed.

| What went wrong | Cause | Now |
| --- | --- | --- |
| A zombie that was just making him out turned away | The end of listening, or of searching, did not ask whether it saw somebody at that moment | It goes on looking as long as it sees him |
| One that was climbing in through a window was suddenly outside again | A noise far away called it off in the middle of the sill | Nobody turns round with the body across the sill |
| A body lay in the wall or in the stairwell | It was put where the zombie was drawn, not where it stood | It lies before the window or the stairs, where a saved game would put it too (`Zombie.get_ground_point()`) |
| Somebody who was hunting him, or stood before his eyes, was suddenly on the way to the house | A visitor of the house was simply the nearest one, and only the place where it would turn up was checked | Hunters go on hunting, and nobody vanishes while he looks |
| After a horde more were counted as fallen than had fallen | Those who never came, and those on the stairs of the block, were missing and so counted as dead. With one on the stairs the night could end at once | Who finds no way in waits for the next moment; who is in the block counts as being there |
| A crate was on the plan and on the ground nine seconds before it hit the ground | It was put down when the aeroplane was heard | It is there when it lands |
| "Find the crate" never went away, and no other crate ever came | That asked for any crate, also one that he had opened and not emptied | Only one that he has not opened counts |
| Nomin ate a second meal after the one he gave her | Whoever spoke to her while she ate, or loaded the game, made her look into the cupboard again | She goes on with what is on her plate. Saves keep it (`mind.meal`, optional) |
| After loading a game away from home she said goodbye once more | She believed that he had been there a moment ago | She knows that he is out |
| After loading he was surprised by a cupboard that he had emptied himself, and had a thought at once | What he had searched, and when he had last spoken, was noted before the save was read | He is surprised only by what he has just searched |
| Cupboards on the upper floors that were in pieces were filled again | Nobody looked whether they were still standing. So whole ones got less | Broken ones are left out |

Also: on watch, she stays as long at the first window as at the others.

**Suspected, and fine:** a game saved up on the lookout (now with a test), radios in the block, two pages of the story at once, walkers on the way to the stairs.

**Tested:** all 46 suites pass on Godot 4.8 and 4.7.2 (130,225 and 130,227 checks), without a warning. 13 tests are new; 12 of them failed before. One older test had him stand where he could see the zombie, and another asked for a crate that was already open; both were corrected. Not on a real phone or a real Windows PC.

## 2027-01-01 · Emptied bodies are gone the next day

Version 0.8.1.1. The task: once everything has been taken from a dead zombie, it should not lie there the next day. Until now every body lay there for 60 hours, emptied or not.

- **When:** at the first dawn (five in the morning) at least three hours after the last thing was taken. A body that was searched and held nothing counts as emptied.
- **What stays:** whatever still has something in it, or has not been searched yet. For those the old rules hold: the snow covers them after 60 hours, unless he left something in them. Whoever puts something back begins anew.
- **How:** out of sight it is simply gone. Before his eyes it fades within four seconds and cannot be searched meanwhile. While he is awake and stands less than 3 m away it waits, so nothing is pulled from under his hands.
- **Upper floors** too: whoever comes back a day later does not find it. Saves keep when a body was emptied; in older ones the day begins when they are loaded.
- **Nothing else changes:** how many zombies come back, and where, depends on who fell, not on the bodies.

**Tested:** all 46 suites pass on Godot 4.8 and 4.7.2 (130,132 checks each), without a warning. Not on a real phone or a real Windows PC.

Files: `entities/corpse/corpse.gd`, `world/population.gd`, `population_config.gd`, `save/session_state.gd`, `test_population.gd`.

## 2027-01-01 · A better house

Version 0.8.1. The task: a better house, inside and outside, more upgrades that look mightier with every step, and logic in all of it: what is built has to do what one expects. Audit, design and rules: [HOUSE_0_8_1.md](HOUSE_0_8_1.md).

### Decisions

- **Steps are data.** 17 upgrades with 46 steps (13 with 19 before). What a step needs, does and looks like stands in one file; no upgrade has code of its own.
- **Function before number.** Every step says in one sentence what it is good for. Whoever could not say it was given a function or a part: the rack for weapons stores weapons, the boiler melts snow.
- **Electricity is a store, not a switch.** So the sun, the weather, the lamps, the wire and the radio have to do with each other, and a storm of three days means something.
- **The lookout gives knowledge, not safety.** He sees who is where and where a horde will come from, and comes down by himself before it gets dangerous. Nothing about the zombies has changed.
- **The best parts can be seen.** Solar panels stand beside the gers, bricks lie in piles, batteries are in cars. Loot tables only add to that, because luck alone left one world in three without a single panel.
- **Books open the best steps,** and the panel says who owned them. Each lies in the same place in every world.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Beds, rugs and shelves stayed dark beside a lamp | Strips of long things are children that do not show in the tree, and were not on the layer that light falls on | The baker sets it on them too |
| The roof panels were cut into strips | Their strips and those of the roof are not on the same grid | They all sort in front of the roof |
| Nodes left over after the tests | Nodes made where a variable is declared are never freed if the scene is only loaded | They are made in `_ready()` |
| What he sees from the lookout came too late or never | Nomin was still speaking | `Player.called_out`: that cannot wait |
| `test_hears_running_but_not_distant_walking` failed once in twelve runs | By chance the zombie turned its head and saw him, and whoever it sees it does not listen to. Older than this version | The zombie of that test is blind |
| A little memory was lost each time the stove was opened; only 4.7.2 said so | What is done when a work is finished held the work itself | It holds the number it needs |
| One test found things in a world that was gone | The first world ran on beside the second | It is freed first |

### Tested

All 46 suites pass on Godot 4.8 (130,034 checks) and 4.7.2 (130,105), without a warning. Saves of the versions before load as they did. **Not tested:** a real phone, a real Windows PC, and nobody has played it by hand. The Mongolian has not been read by a native speaker.

### Files

| Part | Files |
| --- | --- |
| Steps | `home/home_step.gd` (new), `home_upgrade.gd`, `home.gd`, `data/home/upgrades/` |
| How it looks | `home/home_site.gd`, `upgrade_tiles.gd`, `upgrade_roof.gd`, `upgrade_on_roof.gd` (new), `upgrade_part.gd`, `tools/art/props_fine.py` (new) |
| What it does | `home/home_power.gd`, `power_box.gd`, `lookout_post.gd`, `lookout_marks.gd` (new), `home_lamp.gd`, `home_watch.gd`, `home_stove.gd`, `trap.gd`, `world/horde.gd` (chooses its side in the morning) |
| Panel | `ui/home/house_view.gd`, `house_bars.gd` (new), `work_panel.gd`, `ui/list_panel.gd` |
| Parts and books | `data/items/`, `data/loot/`, `world/props/breakable.gd`, `tools/bake/prop_baker.gd`, `blueprints.gd` |
| Tests | `test_house.gd`, `test_functions.gd` (new), `test_economy.gd`, `test_home.gd`, `test_loot.gd`, `test_scavenging.gd` |

## 2027-01-01 · A new interface

Version 0.8.0. The task: an interface like that of a modern survival RPG over a world that stays pixel art, and a page on which one sees what he learns and from what. Nothing in the game itself changes. Audit, design and check: [UI_0_8_0.md](UI_0_8_0.md).

### Decisions

- **The same parts, drawn anew.** Theme, `UiStyle`, `PanelHead`, `ListRow`, `StatBar` and `Mark` were already used everywhere. Changing what they draw changed every screen at once, and no second system had to be written.
- **Shapes from triangles, not from textures.** Their edges are one real pixel wide on every screen. Textures would have been soft on a large one and coarse on a small one, and the renderer for phones has no MSAA in 2D here.
- **Hunger, thirst, warmth and tiredness are rings.** They are looked at now and then, health and breath all the time.
- **Green is only for getting better.** So one finds what grows on the page without reading.
- **Deeds first, effects below.** "What do I have to do?" is asked more often than "what does it bring?"
- **The portrait is locked** by a test that knows its check sum.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Faces and things turned soft | Everything below `ScreenArea` is filtered smoothly now | Whatever shows the world sets hard pixels itself |
| Empty plates beside a panel | Covered rows were only transparent | The plate shrinks (`SoftBox.cut`) |
| A message lay over the head of the bag | The new font needs a little more height | The bag stands lower, the message closer to the edge |
| Messages lay over the list of keys | They did not know of it. Older than this version | `Notices.hint` |
| `test_a_fight_is_heard` failed once in about fifteen runs | A lucky blow killed the zombie before it had made enough noise. Older than this version | The test heals it before every blow |
| The progress of the hands lay over the pause menu | It did not stop with the game. Older than this version | Hidden while the game is paused |

### Tested

All 44 suites pass on Godot 4.8 (109,408 checks) and 4.7.2 (109,405). 200 alerted zombies take less than the 6 ms they may. **Not tested:** a real phone, a real Windows PC, and nobody has played it by hand.

### Files

| Part | Files |
| --- | --- |
| Drawing | `ui/smooth.gd`, `ui/soft_box.gd` (new), `ui/theme.tres`, `ui/ui_style.gd`, `ui/mark.gd`, `ui/ornament.gd`, `assets/ui/icons/`, `assets/fonts/RobotoCondensed-*` |
| HUD | `ui/hud/`, `ui/touch/`, `ui/notices/notices.gd` |
| Skills | `ui/hero/skill_view.gd`, `level_pips.gd` (new), `hero_panel.gd`, `ui/list_row.gd`, `list_panel.*`, `entities/player/skills_component.gd` (only reads), `data/skills/` (icon and description) |
| Bag and menu | `ui/inventory/`, `ui/menu/choice_button.gd`, `settings_panel.gd` |
| Gone | 46 pictures `assets/prototype/ui/` `stat_*`, `icon_*`, `button*`, `stick_*`, `ornament`, `panel`, and what drew them in `tools/art/ui.py` |
| Tests | `test_skills.gd`, `test_design.gd`, `test_practice.gd`, `test_condition.gd`, `test_project.gd` |

## 2027-01-01 · He learns to fight

Version 0.7.9. The task: develop only the main character. Every day he should get better at fighting zombies and move more smoothly, but not perfectly. Until now the skill of fighting only changed hidden percentages: on day 10 he moved exactly as on day 1.

### What changed

| | From | What one sees |
| --- | --- | --- |
| A second blow straight out of the first | level 1 | New movements for knife, hammer, pan, pipe and everything held with two hands. Not for the axe |
| He does not take his eyes off whoever is closest | level 1 | He turns with them while he stands on guard |
| Hands up before it begins | level 2 | On guard as soon as somebody who is after him is 3.5 m away |
| A third blow; with bare hands a left hook | level 3 | Left, right, hook |
| Calm among several | every second level one more | The form (below) suffers less |
| Recovery, dodge, balance, an opening after a dodge | with every deed | At most 25, 30 and 40 % less, and 30 % more critical hits |
| Lighter steps | endurance, with every deed | Gets going and turns sooner. He is not faster |

**Not perfect.** Breath, cold, tiredness, wounds and a crowd take away part of what he has learned, down to 30 %, and below 60 % one blow less in a row. His page names the reason.

**He learns from getting out of it as well:** making one miss by dodging, and every encounter survived (at most one in an hour of the game).

### Decisions

- **The beginner has not changed.** All of it is added to what was there. What he has not learned cannot fail him either.
- **New movements instead of faster ones.** Playing the old blow at a higher speed would have looked like a film in fast motion. The second blow begins where the first one ends.
- **Done sooner, not endlessly.** Every blow costs its strength, a linked one a little less, and has less behind it.
- **Nothing new is saved.** Everything follows from the deeds, so old saves are as good as they were. Whoever has fought much already has it at once.

### Measured

A hammer and somebody who stands still, without a pause between the blows:

| Level | 0 | 1 | 3 | 5 |
| --- | --- | --- | --- | --- |
| Seconds for 100 health | 1.50 | 1.30 | 1.03 | 0.95 |
| Damage in ten seconds | 217 | 215 | 227 | 296 |

Over ten seconds his breath decides, not his skill. That is as it should be: even a master cannot stand and strike.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| His page was higher than the screen of a phone | Three times as many words, and what stands beside a list could not scroll | Fewer words, and it scrolls now, on every panel of this kind |
| The trace of the second blow ran the wrong way | It always went from left to right | It is told from which side the blow comes |
| One dodge could count several times | The time since it ran on | Once for every dodge |
| The pictures of his page showed a black card | Day 5 opens the second chapter, since 0.7.8 | `tests/capture.gd` closes it |

### Files

| Part | Files |
| --- | --- |
| What his body has at hand | `entities/player/practice_component.gd` (new) |
| Blows | `entities/player/player_strikes.gd`, `player.gd`, `player_animation.gd`, `player_motion.gd`, `combat/melee_component.gd`, `fx/swing_arc.gd`, `data/combat/hook.tres` (new), `items/properties/weapon_properties.gd`, the weapons in `data/items/` |
| Skills and deeds | `entities/player/skill.gd`, `skills_component.gd`, `deeds_component.gd`, `data/skills/fight.tres`, `endurance.tres`, `entities/zombie/states/zombie_attack_state.gd` |
| His page and his words | `ui/hero/hero_panel.gd`, `ui/list_panel.gd`, `game/hero_report.gd`, `main/hero_teller.gd`, `data/story/lines.json`, `locale/` |
| Drawings | `tools/art/survivor_moves.py` and everything drawn by it: the body, 11 things in the hand, all clothes and wounds |
| Tests | `test_practice.gd` (new), `tests/film.gd` (four films of linked blows) |

### Testing

- **All 44 suites on Godot 4.8 and 4.7.2,** about 102,700 checks each. New is `practice`: which blow follows which at every level and with every kind of weapon, that the axe never does, that the frame shown is the one that hits, what each state of his body costs him, that a beginner loses nothing, what teaches him, saving and loading, and that his page stays inside the screen on PC and with touch.
- **Films** of linked blows with a hammer, a pipe, a knife and bare hands were looked at picture by picture (`tests/film.gd`, `--only=hammer_learned,pipe_learned,knife_learned,punch_learned`).
- **Two hundred alerted zombies** need 4.9 ms per frame on 4.8, as before.
- **Not tested:** nobody has played it by hand, and it has not run on a real phone or a Windows PC. How quickly he learns was calculated from the deeds, not measured with a player who fights. The new Mongolian texts have not been read by a second person.

## 2026-12-31 · What it is all for

Version 0.7.8. The task was to improve the systems of chapter 1 without adding new ones: zombies that vanish after the first days, loot that is gone by day 3, and a house and a sister that are the reason for everything. Diagnosis, numbers, changes and what was left alone are in the [audit](GAMEPLAY_AUDIT_078.md). While it was being made, a player asked for subtitles instead of words above the heads.

### Decisions

- **Measure first, with zombies in the way.** The simulated player of 0.7.6 met nobody. The new one walks through the real world with its sight, sound and doors, and is hunted.
- **The cause, not the number.** More zombies at the start would have hidden for two days that nobody came back. How many there are, how strong they are and what is in the cupboards has not changed.
- **Time is what makes loot last.** Less in the cupboards would have been the easy way, and unfair to everybody who plays slowly.
- **Being away costs trust, not health.** He has to go out. What hurts is a whole day, every day, and it can be made up for.
- **One voice at a time.** Two bubbles are a picture, two subtitles are a riddle. So everything goes through one queue, and what would come too late is not said.
- **What is said in the same frame is one talk.** That is all the queue has to know about conversations.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Clearing a street shut the edges of the map | The quiet zone around a fallen zombie counted everywhere | Not at the edge |
| A test with thousands of zombies never ended | `queue_free()` does nothing before the frame is over, and the test did it all in one | `free()` in the test |
| With slower searching, a careful player had too little wood | Woodpiles had become as slow as cupboards | An open heap needs no searching |
| Nomin's panel was too high for a phone | One more row, and three troubles at once | One line less there; the bars show the rest |
| A subtitle was 400 px high for one frame | The height of a wrapped label is that of its old width until it is laid out again | First the width, then the words |
| The simulation crashes now and then | See "What remains" in the audit | None. It is the engine at a hundred times the speed |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Population | `world/population.gd`, `world/population_config.gd` | Sooner, from the edges, moving on |
| Hearing | `entities/zombie/states/zombie_listen_state.gd` (new), `zombie_state.gd`, `zombie_idle_state.gd`, `zombie_roam_state.gd`, `zombie.gd`, `zombie_config.gd`, `zombie_perception.gd` | A faint sound is not a lead yet |
| Loot | `data/containers/`, `loot/loot_container_type.gd` | How long a search takes |
| The house | `home/home.gd`, `home/home_watch.gd`, `game/shelter.gd`, `ui/home/work_panel.gd` | What it is worth that a house holds |
| Nomin | `entities/sister/sister_needs.gd`, `sister_mind.gd`, `sister_senses.gd`, `sister_report.gd`, `ui/sister/sister_panel.gd` | Hours alone, sleep, trust |
| Motivation | `data/story/story.json`, `data/story/lines.json`, `narrative/day_plan.gd`, `narrative/facts.gd`, `entities/player/deeds_component.gd`, `main/story_teller.gd`, `locale/story.csv` | Plans, goals and thoughts |
| Subtitles | `ui/story/speech.gd`, `ui/story/speech.tscn`, `ui/notices/notices.gd`, `ui/ui_style.gd`, `main/main.gd` | One place, one voice |
| Tests | `test_subtitles.gd` (new); more in `test_population.gd`, `test_zombie.gd`, `test_combat.gd`, `test_sister.gd`, `test_home.gd`, `test_day_plan.gd`, `test_events.gd`, `test_story.gd` | |

### Testing

- **All 43 suites on Godot 4.8 and 4.7.2,** about 101,500 checks each. New is `subtitles`: every line of the story in both languages on nine screens, at most two rows, inside the screen, never over a button.
- **New permanent tests:** a week in which eight zombies fall every day and the game is saved and loaded every day; the edges of the map are always open; they move on; a brother who is away for long; how the house looks from the street.
- **Simulated days:** zombies four runs of six days, loot three kinds of players over seven days, Nomin a week with 4 and 10 hours alone. The numbers are in the [audit](GAMEPLAY_AUDIT_078.md).
- **Speed:** the first full run on 4.7.2 failed one check, 200 alerted zombies in 6.97 ms where 6 are allowed. Measured three times in turns with 0.7.7, both need the same: 4.0 to 5.2 ms before, 4.5 to 5.3 now. The full run was repeated.
- **Not tested:** nobody has played it by hand, and it has not run on a real phone or a Windows PC. The new Mongolian texts have not been read by a second person.

## 2026-12-30 · The logo

Version 0.7.7. The game got its logo. It replaces the written title on the title screen, the empty ground while the game loads, and the drawn icon of the app. Nothing in the game itself has changed.

### Decisions

- **The picture that was given stays as it is,** in `tools/art/brand/`, and a script cuts everything out of it. When there is a better one, only the script runs again.
- **The logo for the title, the emblem for the icons.** Letters cannot be read at the size of an icon.
- **The line below the name is written by the game,** because it is the only place where the name can be in Mongolian. In the loading picture it is part of the logo: the engine shows that before the game knows the language.
- **Smooth, among hard pixels.** Reduced to the pixels of the game, neither the cracks in the letters nor the Soyombo could be recognized.
- **Pause and death keep their written titles.** They say what has happened, and there is no room for both.

### Files

| Part | Files |
| --- | --- |
| Cutting out | `tools/art/logo.py`, `tools/art/brand/sheet.jpg` (new); `tools/art/ui.py` no longer draws an icon, `tools/art/build.py logo` |
| Title screen | `ui/menu/game_menu.tscn`, `ui/menu/game_menu.gd`, `locale/ui.csv` (`GAME_TAGLINE` instead of `GAME_TITLE`) |
| Loading and icons | `project.godot`, `export_presets.cfg`, `assets/logo/`, `assets/icon/` |
| Tests | `test_save.gd`: all of the logo is seen, not stretched and covered by no button, in both languages, with mouse and touch, on four screens |

### Testing

All 42 suites pass on Godot 4.8 (101,278 checks) and on Godot 4.7.2 (101,281). Two hundred zombies take 2.9 to 3.8 ms per frame on 4.8, and 3.2 to 4.3 on 4.7.2.

- On the first run, the title screen was 14 px too high for a phone with a notch and a bar for gestures. The logo gives way there now.
- After that it was too small when the menu opened for the first time: how many lines a text takes is known only after it has been laid out. The size is now set again when that changes.
- In the exported game, the loading picture was seen on 1280x720 and 1600x720, the icons were taken out of the APK and out of the .exe and looked at, and a game saved with 0.7.6 went on in 0.7.7.
- Not tested: a real phone. How large the icon stands on the home screen is up to the phone.

## 2026-12-30 · Loot that lasts

Version 0.7.6. The task was to find out why nearly everything is looted before day 3 and why there are still not enough resources, and to change only what causes it. Diagnosis, numbers, changes and what was left alone are in the [audit](LOOT_AUDIT_076.md).

### Decisions

- **Measure first, in the real world of the game.** A simulated player lived seven days in 8 worlds and in four ways, before and after. In 0.7.5 somebody quick found nothing at all on days 3 and 4.
- **Sooner and in more places, but little and with an end.** What comes back is not a second settlement: 14 places a night, a find or two in each, rarely food, three times at most.
- **A closed place is never empty.** Searching again for nothing was worse than not finding it closed.
- **The first supply stays what it was.** Where a fix would have raised it, something else was lowered. The tests hold the limits, and they were not moved.
- **Only planks were raised,** because only planks were short, and only where timber is kept. No cost was changed.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Planks looked far scarcer than they are | A mistake in the measurement: a plank is a weapon to the game, and the simulated player wants only one of each weapon | Corrected, and 0.7.5 measured again before anything about planks was decided |
| "One or two planks" was always one | `ItemStack.create()` cuts a count down to what fits in a stack, and planks do not stack | A find can be several stacks |
| Plundered places were emptier than meant | The amount lowered the number of finds and raised the chance of none as well | Only the first |
| The upper floors were empty for ever | They do not exist while he is away, so nothing could be put there | `Renewal` writes it into what is known about them |
| Nothing came back around the house | The distance was the one that zombies keep, 26 m, and at dawn he is at home | Its own distance of 12 m, and nothing in sight |

### Files

| Part | Files | Why |
| --- | --- | --- |
| What comes back | `world/renewal.gd`, `loot/loot_container.gd`, `world/storeys/storeys.gd` | Sooner, everywhere, less every time, and what he left stays |
| What is in it | `loot/loot_table.gd`, `loot/loot_odds.gd`, `loot/loot_place.gd` | No double penalty, several stacks, little food |
| Tables | `data/loot/warehouse_timber.tres`, `warehouse_materials.tres`, `yard_box.tres`, `shed.tres`, `storage_box.tres`, `warehouse_goods.tres`, `garage_shelf.tres` | Planks, and the character of warehouse and garages |
| What he says | `main/hero_teller.gd`, `data/story/lines.json`, `locale/story.csv` | Three lines when somebody has been there |
| Tests | `test_economy.gd` (new), `test_renewal.gd`, `test_scavenging.gd`, `test_story.gd`, `test_save.gd` | See below |

### Testing

All 42 suites pass on Godot 4.8 (101,053 checks) and on Godot 4.7.2 (101,059). Two hundred zombies take 2.6 to 3.6 ms per frame on 4.8, as before.

- On the first run, one check failed on 4.7.2: after loading, Nomin stood 17 cm from where she had been saved. It is as old as the chairs: whoever saves in the half second in which she sits down finds her sitting afterwards. The test waits for that now, and another one looks at just that moment.
- On the second run, Godot 4.7.2 itself crashed while it imported the sounds, before the first test. After a complete import everything passed.

**New suite:** `economy` lives through a week as somebody who rushes, somebody steady and somebody careful, and saves and loads in the middle of it. Two tests of the old rules in `renewal` were written anew, since the rules have changed: a place with one unwanted thing in it is now visited, one with three is not.

**Not tested:** a real phone, a real Windows PC, and how it feels to a person. The simulated player never meets a zombie.

## 2026-12-30 · Temuulen, and always something to do

Version 0.7.5. The question was what one does once the zombies have dwindled and everything has been picked up. So the first step was to count, for 30 days of the game; the numbers and what was decided are in the [plan](PHASE_7_5_PLAN.md).

![Temuulen](screenshots/temuulen.png)

### Decisions

- **Three things had run dry at once,** the zombies, the finds and the reasons. Giving back only one of them would not have helped.
- **What comes back has a cause.** Others pass through and leave things, a storm breaks branches, an aeroplane drops a crate and everybody hears it. Near him nothing changes, and never while he looks.
- **A horde is an appointment.** The signs come on the morning before, so the day has a purpose. It uses the same zombies, the same doors and windows as every other night, only more of them.
- **He learns by doing, not by points.** Only deeds are counted and saved, and everything else follows from them. Level 0 is as he was in 0.7.4, and no level makes him somebody else: at most a quarter more damage, half the time for a cupboard, a third less noise.
- **Plans, not missions.** Three each morning, by what the day needs, never the same kind twice. What is left undone is forgotten the next day. Nobody scolds him.
- **The neighbour stays behind her door.** She asks for something every other day and pays with something one cannot find easily. It is still a basket and a voice.
- **What he makes is as good as he is,** and never quite as good as what is found, until he is a master. A tool can be mended before it breaks, not after.
- **He has a face now.** In 0.7.4 he had none, "because it is his eyes one looks through". But one looks after him just as he looks after her, and two people who talk are two faces.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Meat on the rack was gone after loading | New kinds of things are only saved if they stand in `SessionState.PLACE`, and the rack did not | It does, and a test saves and loads a house with everything in it |
| A cold stove forgot its soot | Stoves without fuel were left out of the save | `_is_worth_saving` asks for soot too |
| Dulmaa could pay with less than she had promised | A stack that is made for more than fits into it is simply full | She lays down as many stacks as it takes, and beside the basket if there is no room |
| Lists of things to make were three times as high as before | The new items cover several cells, and their pictures as well | Items of several cells have a small picture for lists |
| On the phone the pages lay over the cross that closes them | Two more buttons in the head of the bag, two more lines on the page | Shorter there, and both buttons are hidden beside a chest |
| Two new movements take six minutes to draw | Every hat, coat and tool is drawn again for every action, 24 looks in all | Not solved: new movements are best drawn together, in one go |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Hordes, newcomers | `world/horde.gd` (new), `world/population.gd`, `main/world_teller.gd` | They do not run out |
| Finds | `world/renewal.gd`, `world/props/salvage.gd` (new), `loot/loot_container.gd`, `world/ground_pile.gd` | The settlement gives again |
| Learning | `entities/player/skill.gd`, `skills_component.gd`, `deeds_component.gd`, `main/hero_teller.gd` (new), `data/skills/` | Six skills |
| Craft | `home/recipe.gd`, `home/crafting.gd` (new), `data/home/recipes/`, `items/item_definition.gd`, `ui/home/work_panel.gd`, `ui/list_panel.gd` | Making, mending, taking apart |
| House | `home/ripener.gd` (new), `home/home_stove.gd`, `data/home/upgrades/` | Rack, jars, tool wall, stakes, flue |
| Plans | `narrative/day_plan.gd` (new), `narrative/neighbour.gd`, `data/story/story.json`, `ui/hud/` | Something to do |
| His page and face | `ui/hero/`, `ui/face_view.gd`, `game/hero_report.gd` (new), `tools/art/portraits.py`, `ui/story/talk_panel.gd` | How he is, what he can |
| Body | `tools/art/survivor_hands.py`, `survivor_outfit.py`, `entities/player/player_animation.gd` | Gloves, boots, shivering, looking around |
| Tests | `test_horde.gd`, `test_renewal.gd`, `test_skills.gd`, `test_crafting.gd`, `test_day_plan.gd` (new) and others | See below |

### Testing

All 41 suites pass on Godot 4.8 (100,489 checks) and on Godot 4.7.2 (100,486).

**Five new suites:** `horde`, `renewal`, `skills`, `crafting` and `day_plan`. They make everything there is to make, take apart everything that can be taken apart, run every errand, let hordes come and go, and save and load in between. Every plan and every skill is checked for sense; only some plans are carried out from beginning to end.

**Thirty days were simulated again,** with the same number of zombies felled every day. How many walk the streets in the evening:

| Felled a day | 0.7.4 | 0.7.5 |
| --- | --- | --- |
| 4 | 8, 6, 4, 3, then 2 to 3 for ever | 11 to 12 at first, 14 to 20 from the second week on |
| 8 | 4, 1, then 1 to 2 for ever | 3 to 8 for three weeks, then about 10 |
| 14 | not measured | 0 to 10, mostly 3 to 8 |

**Performance.** 0.7.4 and 0.7.5 were measured in turns, five times each, with 200 zombies, in milliseconds per frame:

| | 0.7.4 | 0.7.5 |
| --- | --- | --- |
| calm | 2.5 to 2.9 | 2.6 to 2.7 |
| after a blast that all of them hear | 3.1 to 3.7 | 3.2 to 3.3 |
| all alerted at once | 3.4 to 3.6 | 3.5 to 3.6 |
| all around the house, and all want to get in | 2.7 to 3.2 | 2.7 to 2.8 |

The worst single frame was 10 ms before and 8 ms now.

**Pictures** of the new screens were looked at on a PC (1280x720) and with the phone's interface (1600x720), mostly in Mongolian.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 18) were exported. The game data of both was started on Linux, saved, closed and started again. A game saved by 0.7.4 went on in 0.7.5 with the same bag, place and story.
The game data has grown from 22 to 29 MB: gloves, boots and new weapons are drawn for every movement. Neither build has run on a real Windows PC or a real phone. Nobody has played thirty days by hand yet: whether three plans a day are fun, and
whether a horde is frightening or only tiresome, only a player can say.

## 2026-12-30 · Nomin

Version 0.7.4. Only about her. She was watched for four parts of a day before anything was written; what was seen, and what was decided, is in the [plan](PHASE_7_4_PLAN.md).

![Nomin](screenshots/nomin.png)

### Decisions

- **Her body says it first.** There were six bars and thirty sentences about how she is, and a girl who looked the same with a fever as on her birthday. Now the bars are what one looks at to know more.
- **Two people, one picture.** A hug cannot be put together from two that were drawn alone. Both are modelled together, and each sheet leaves out what the other one covers. So he keeps his own clothes, in all of them.
- **She comes to him.** Whoever lives with somebody is not visited at the shelf with the toys. What he does goes faster with her at his side, not because he needs the help.
- **Watching costs her something.** At the window she tells what is out there. It is what he would see himself, not more, and it does not make her happier.
- **The game with the bones is a real one.** "Racing the horses" is played in Mongolia with the ankle bones of sheep, with these rules, and the youngest begins. The dice of the game are its luck; what one can decide is whether to let her win,
  and that is worth something once or twice. Then she sees through it.
- **One face, ten expressions.** She has it where she speaks and where one looks after her. He has none: it is his eyes one looks through.
- **Humming is no signal, silence is.** Nothing in the interface mentions it.
- **No new number.** Everything new gives what a hug or a story gave, and counts less the second time. There is no reason to play with her but her.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| A bright line between the two at night | The moon lights every edge of a figure, and where the other one covers it there is an edge in the sheet | Those pixels have an alpha of 254, and the shader takes that for "not an edge" |
| The two breathed out of step | He was a frame ahead: her process ran before his | She runs last (`process_priority`), and copies his frame |
| In the middle of a hug one was told to press E for Nomin | She is the nearest thing there is | `InteractionDetector.is_idle` |
| The race hid the two who play it | The panel was in the middle of the screen, like all of them | It keeps to the right edge |
| An empty dark plate over the panel on the phone | The words of the clock give way to a panel, the plate behind them did not | It goes with the last of its words |
| Ankle bones looked like clouds | They were put together from balls | Drawn from a height map, with the ridge of the horse, the groove of the camel, the belly of the sheep and the hollow of the goat |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Body | `tools/art/characters.py`, `survivor_hands.py`, `assets/prototype/characters/`, `tools/bake/art_baker.gd`, `fx/moonlit.gdshader`, `entities/sister/sister.gd` | Cold, low, waving, jumping, yawning; the two of them |
| Hug | `entities/sister/sister_hold.gd` (new), `components/interaction_detector.gd` | Puts her where the pictures fit |
| Life | `sister_company.gd`, `sister_lookout.gd`, `sister_hum.gd` (new), `sister_mind.gd`, `sister_senses.gd`, `data/sister/activities.json`, `world/props/window_view.gd`, `main/story_teller.gd` | At his side, at the window, at the door |
| Together | `horse_race.gd`, `ui/sister/race_panel.gd`, `race_track.gd` (new), `sister_care.gd`, `ui/sister/sister_panel.gd` | A page of its own, drawing, the race |
| Face, pictures | `tools/art/portraits.py`, `tools/art/together.py`, `ui/sister/sister_face.gd` (new), `ui/story/talk_panel.gd`, `narrative/dialogue_line.gd` | Expressions, blinking, a mouth |
| Words | `data/story/lines.json`, `locale/story.csv`, `narrative/facts.gd` | 138 new lines, two tales, nine talks |
| Sound | `tools/audio/build.py`, `data/sounds/hum.tres`, `bones.tres` (new) | Three tunes of our own on five notes, and four bones |
| Tests | `test_together.gd` (new), `test_sister.gd`, `test_story.gd`, `capture.gd` | See below |

### Testing

All 36 suites pass on Godot 4.8 and on Godot 4.7.2, with 87,066 checks each.

**The new suite `together`** has her come to him, help him, run to meet him, seek him after a fright, keep watch, hug and sit beside him, draw, play whole games with the bones (400 of them for the rules alone), and looks at her face in every state.

**Her day was watched again,** with the finished state, for four to five hours at a time: with him in the house, with him away and back, in the evening, with presents, and with little and much trust. What it showed and what followed:
she came to him once in five hours however much she trusted him, which is not what was meant. Now it is once or twice at the beginning and more often later, never more than two fifths of what she decides. Her mood ends where it ended before, between 63 and 70.

**Performance.** 0.7.3 and 0.7.4 were measured in turns, five times each, with 200 zombies, in milliseconds per frame:

| | 0.7.3 | 0.7.4 |
| --- | --- | --- |
| calm | 2.6 to 2.9 | 2.7 to 3.5 |
| after a blast that all of them hear | 3.3 to 3.9 | 3.3 to 4.2 |
| all alerted at once | 3.6 to 4.7 | 3.6 to 4.6 |
| all around the house, and all want to get in | 2.7 to 3.6 | 2.7 to 3.8 |

The worst single frame was 10 ms before and 13 ms now, once, and otherwise the same.

**Pictures** of every new screen were looked at on a PC (1280x720) and with the phone's interface (1600x720), in English and in Mongolian.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 17) were exported. The game data of both was started on Linux, saved, closed and started again. A game saved by 0.7.3 went on in 0.7.4 with the
same bag, place and story, and with Nomin as she was. Neither build has run on a real Windows PC or a real phone, and nobody has listened to the humming yet: its notes were checked by a program.

## 2026-12-29 · What is there, better

Version 0.7.3. No new system: six things that were only half there, taken from the list of known gaps. The [plan](PHASE_7_3_PLAN.md) holds what was found and what was decided.

![Better](screenshots/better.png)

### Decisions

- **One sheet for the world.** What stands in a street is sorted by depth, so a wall is followed by a balcony, a car and another wall. With a picture for each that was a draw call for each. Now it is the same texture, and
  the same picture, pixel by pixel.
- **Open furniture says where he has been.** That it was searched has always been saved. Now it can be seen, also in games that were saved before.
- **Glass had to stop being a wall.** A house in which only the door counts can be defended by standing behind the door. But a window must not be a trap either: three blows and two seconds across the sill are heard and seen,
  and a shove ends them.
- **Boards are worth their nails.** They used to be against light, cold and being found. One zombie loses patience before they give way. Two do not.
- **On the stairs nobody is faster than before.** One sees them earlier; they arrive at the same moment.
- **Their trail is told apart by one foot,** not by colour or size. It drags.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| It smashed the glass and then walked back to the door | Through the broken window it saw its prey, and seeing means chasing | Whoever is at a window and has its prey behind it stays there |
| A third one at a crowded door went on hammering | It had asked for a window two seconds before, and may not ask all the time | The pause holds for whoever has another way, not for whoever has none |
| Furniture jumped by some pixels when it opened | Another picture has another anchor, and the two were exchanged one after the other | Both versions are kept, and both values are set together |
| The chosen work was half below the edge of the list | The list scrolled to it before the rows knew how high they are | One frame later |
| With a whole crowd around the house single frames took up to 20 ms | Looking for a window costs as much as six ordinary ways, and any number of them could look at once. The old test did not notice: its player stands outdoors | One look per frame, whoever has to wait asks again at its next decision. A test of its own |
| A zombie coming up was drawn over the corridor | It is sorted by where it stands, and that is on the floor below | The shader cuts off what is below the edge of the stairwell |

### Files

| Part | Files | Why |
| --- | --- | --- |
| One sheet | `tools/art/sheet.py` (new), `assets/prototype/world.png` (new), `props/pictures/`, `tiles/pictures/`, all bakers and baked scenes, `world/buildings/veil.gd` | Fewer draw calls |
| Furniture | `tools/art/prop_kit.py`, the props, `world/props/prop.gd`, `components/interactable.gd`, `loot/loot_container.gd` | Open pictures, and when they are shown |
| Windows | `states/zombie_climb_state.gd`, `entities/zombie/window_way.gd` (new), `states/zombie_bash_state.gd`, `zombie.gd`, `path_follower.gd`, `world/props/window_pane.gd`, `data/sounds/window_hit.tres` (new) | The way in, the blows, the climb |
| Stairs | `states/zombie_stairs_state.gd` (new), `world/storeys/stair_traffic.gd`, `stairs.gd`, `fx/moonlit.gdshader` | The last two metres |
| Footprints | `world/footprints/`, `tools/art/footprints.py`, `entities/zombie/zombie_voice.gd` | A second node, a dragged foot |
| Works | `tools/art/works.py` (new), `assets/prototype/ui/works/` (new), `home/home_upgrade.gd`, `home/home.gd`, `ui/list_panel.gd`, `ui/list_row.gd` | Pictures |
| Texts | `locale/` | Two calls, two descriptions, in both languages |
| Tests | `test_windows.gd` (new); `test_floors.gd`, `test_footprints.gd`, `test_home.gd`, `test_interaction.gd`, `test_performance.gd`, `capture.gd` | See below |

### Testing

All 35 suites pass on Godot 4.8 (84,567 checks) and on Godot 4.7.2 (84,564 checks).

**The new suite `windows`** has them choose between door and window, smash the glass, climb, be shoved back out, meet boards alone and in twos, stay out of closed houses, and be saved in the middle of it.

**Performance.** 0.7.2 and 0.7.3 were measured in turns, four times each, with 200 zombies, in milliseconds per frame:

| | 0.7.2 | 0.7.3 |
| --- | --- | --- |
| calm | 2.7 to 3.0 | 2.7 to 3.0 |
| after a blast that all of them hear | 3.3 to 3.5 | 3.6 to 4.0 |
| all alerted at once | 3.4 to 5.0 | 3.7 to 4.2 |
| all around the house, and all want to get in | 3.7 to 5.2 | 4.0 to 4.6 |

The worst single frame was 11 ms before and 13 ms now. Draw calls: courtyard 332 before, 77 now; at home 301 and 184; the upper floors 260 to 449 and 94 to 104. What that means for a phone has not been measured on one.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 16) were exported. The game data of both was started on Linux, saved, closed and started again. A game saved by 0.7.2 went on in 0.7.3 with the
same bag, place and story. Neither build has run on a real Windows PC or a real phone.

## 2026-12-29 · The abandoned floors

Version 0.7.2. Two systems: the five-storey block can be explored from the bottom to the top, and things happen in the settlement by themselves. The [plan](PHASE_7_2_PLAN.md) holds what was there and what was decided.

![Floors](screenshots/floors.png)

![Events](screenshots/events.png)

### Decisions

- **A floor is somewhere else, not higher up.** The world is flat, and everything in it relies on that. A floor 72 pixels above the yard would share its walls and paths with the yard. So each one is a building of its own, 200 tiles away, and the stairs move the player there. No zombie, door or container had to learn what a floor is.
- **One floor at a time.** The floor he leaves is written down with the functions of the saved game and freed. That costs a quarter of a second behind a dark curtain, and nothing afterwards.
- **What one sees from up there is the real settlement,** through a second viewport on the same world. A painted backdrop would have been cheaper and would have lied: he can see those who wait for him.
- **Rooms are dark until there is an open way to them.** Cut-away walls would show from the corridor who is behind which door.
- **Five floors, five stories.** They are told by what lies about, by seven notes and by what is missing. Those who left had a bag each and four minutes; those who stayed shared a stove, then a fever.
- **Events do something, or they are not in the game.** The shots that used to be background sound are gone. When there is a shot now, the zombies go there, and somebody has fired it.
- **Nobody comes out of nothing.** If a trail ends at a zombie, it is one that was there already. If a door stands open, somebody was there. If nothing fits, nothing happens.
- **No power outage.** There is no power. A lamp that comes on is stranger.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Who hunted the player stayed downstairs now and then | He had just lost sight of him and was searching when the stairs were taken | Whoever searches with a fresh lead close by comes as well |
| The new mailboxes stood in a doorway and belonged to no place with loot | The plan was right, the wall one walks along was not in it | Moved, and the entrance hall is a place of its own now |
| A radio that was talking when he went downstairs threw errors in every frame | The floor is freed, the speech bubble was not | A bubble goes with whoever talks |
| Bags at the end of trails piled up, 32 in 20 days | Nothing counted what had not been found | Three wait at most, and they wait as long as it takes |
| Nomin answered the radio while it was talking, one text over the other | Everybody had a bubble of their own | An answer waits until the other one has finished |
| On a phone the radio could be heard but not read | Its bubble would have covered the clock, so it was not shown at all | It moves below the clock |
| Somebody else's bag was "searched" before he had touched it | Everything on the ground used to be his own | What lies on the ground has no such mark any more |
| Nomin hid from the radio | It was as loud as a zombie at the door | It is loud enough for those outside the window, not for her |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Floors | `world/storeys/` (new), `world/buildings/veil.gd` (new), `world/buildings/baked/apartment_floor_2..5.tscn` (new) | The floors, the way between them, the view, the dark |
| Plans and art | `tools/bake/block_floors.gd`, `tools/art/props_block.py` (new), `blueprints.gd`, bakers, `tiles.py` | What is where, what it looks like |
| Events | `world/events/`, `data/events/` (new), `world/lights/street_lamp.gd` (new) | When, which, what |
| What they use | `world/footprints/footprints.gd`, `narrative/facts.gd`, `narrative/story.gd`, `main/story_teller.gd`, `ui/story/speech.gd`, `loot/loose_pile.gd` | Trails, new facts, the radio talks |
| Data | `data/loot/`, `data/containers/`, `data/places/`, `data/weather/squall.tres`, `data/sounds/`, `data/story/lines.json`, `locale/` | Flats, bags, sounds, 63 lines for events, all in both languages |
| Saving | `save/session_state.gd` | Floors, events and lamps as optional entries |
| Tests | `test_floors.gd`, `test_events.gd` (new); `test_story.gd`, `test_sound.gd`, `test_winter.gd`, `test_items.gd`, `test_performance.gd`, `capture.gd` | See below |

### Testing

All 34 suites pass on Godot 4.8 (84,490 checks) and on Godot 4.7.2 (84,487 checks).

**The new suite `floors`** goes up and down, clears the stairs, opens, unlocks and breaks doors, leaves and comes back, is followed, makes noise, freezes, climbs down the sheets, saves on every floor, loads all older versions, and does it with a finger.

**The new suite `events`** checks that all data can be understood; that every event fits its moment, is not repeated at once and stays as rare as it should be over 60 days; that nothing interrupts him; and for every single one that what it does is really there afterwards. Twenty days in which everything happens must not leave the world full of things.

**Tests that were changed:** the far sounds are compared with the data instead of a number, because the shots are no longer among them; and the squall is the first weather that never comes by itself.

**Performance.** 0.7.1 and 0.7.2 were measured in turns, five times each, with 200 zombies: 2.5 to 3.1 ms per frame in both when they are calm, 3.1 to 3.8 and 3.4 to 4.1 ms when all are alerted. A blast that all of them hear costs 3.2 to 3.7 ms per frame, the worst single frame 6.3 ms.
The street needs as many draw calls as before (courtyard 329 and 332), a floor with the settlement below it 270 to 470. The ground floor of the block had 283 to 336. That is more, and has not been measured on a phone.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 15) were exported. The game data of both was started on Linux, saved, closed and started again. A game saved by 0.7.1 went on in 0.7.2 with the same bag, place and story, a block whose stairs are still blocked, and some hours of peace before the first event.
Both packages hold all 19 events, the four floors and the new sounds. The line about two leaked objects at closing is still there sometimes, as in 0.7.1.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Touch was tested with simulated fingers at phone sizes. The new Mongolian lines need a native speaker.

## 2026-12-29 · One way to look at things

Version 0.7.1. Only the interface: how it looks, reads and answers. The [audit](UI_0_7_1.md) lists twenty weak points and what became of each.

![Left 0.7.0, right 0.7.1](screenshots/interface.png)

### Decisions

- **The language of 0.5.0 stays.** Quiet when all is well, colours that mean something and never speak alone. What was missing was a head and a hand: where am I, how do I get out, what is the button I came for.
- **One main button on a screen,** and it is the only bright surface. If two things are equally likely, neither is.
- **One pattern as decoration,** the *alkhan khee*, in one row under every title. It costs eight by five pixels.
- **A question before loading, none before anything else.** It is the only button in the game that throws away what cannot be had again. Starting a new game always showed its warning.
- **The words at the phone's buttons count only the time one sees them,** like the keys on a PC. After that there is a page for them.
- **Comparing is done by the things themselves.** A weapon knows what matters about weapons, so a new kind of item only has to say it once.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Panels looked half transparent in the pictures | They were taken while the panel faded in | The camera waits until it is there |
| The first letters at the phone's buttons were in the wrong font | What is drawn by hand outside of a themed panel gets the font of the engine | The font is named |
| A few objects were left over after the tests | Buttons made with their panel, but added only when it is shown | Made when they are added |
| Everything in the menu that was put together from words kept its old language | Only plain texts are translated by the engine | The menu is given a way to make its text, not the text |
| The question before loading pushed the title off a phone | One line more than there is height | It takes the place of the line with the time |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Look | `ui/theme.tres`, `ui/ui_style.gd`, `tools/art/ui.py`, `assets/prototype/ui/` (ornament, panel, 2 new and 3 redrawn button icons, 6 marks) | Contrast, main button, panel, tooltips |
| Parts | `ui/panel_head.gd`, `section.gd`, `ornament.gd`, `list_panel.tscn`, `hud/day_line.gd`, `menu/choice_button.gd` (new) | The same everywhere |
| Panels | `ui/world_panel.gd`, `list_panel.gd`, stove, bench, sister, bed, talk, card, notes | Head, picture, size of what is read |
| HUD | `ui/hud/`, `ui/notices/notices.gd` | Day line, resting bars, messages, keys |
| Bag | `ui/inventory/`, `items/properties/` | Load, names, comparison |
| Menu | `ui/menu/`, `ui/controls_list.gd`, `ui/input_names.gd`, `game/device_settings.gd`, `game/condition.gd`, `main/main.gd` | Title, card, settings, question |
| Phone | `ui/touch/` | Words at the buttons |
| Tests | `test_design.gd` (new); `test_save.gd`, `test_sound.gd`, `run_tests.gd`, `run.sh`, `capture.gd` | See below |

### Testing

All 32 suites pass on Godot 4.8 (80,153 checks) and on Godot 4.7.2 (80,159 checks).

**The new suite `design`** checks the promises: contrast of every text colour over snow and on panels; one title, one cross and at most one main button on every panel, with a mouse and under a finger; every page of the menu and every button text in both languages on four windows and
eight phones and tablets; the language changes at once, leaves no English word behind and is remembered; nonsense in the settings file does no harm; the question before loading; comparison, tooltips, load, day line, resting bars and words at the buttons.

**Tests that were changed:** loading from the pause menu takes two presses now, and the panel for the sound is the settings panel.

**Performance.** 0.7.0 and 0.7.1 were measured in turns, five times each, with 200 zombies: 2.9 to 3.7 and 2.9 to 3.3 ms per frame when they are calm, 3.0 to 4.2 and 3.1 to 4.4 ms when all are alerted. That is the same.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 14) were exported. The game data of both was started on Linux, saved, closed and started again, and a game saved by 0.7.0 went on in 0.7.1 with the same bag, place and story. The line about two leaked objects at closing is still there sometimes, as in 0.7.0.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Touch was tested with simulated fingers at phone sizes. The new Mongolian lines need a native speaker.

## 2026-12-29 · What is where, and who comes after

Version 0.7.0. Two systems, nothing else: scavenging, and the number of zombies. The [plan](PHASE_7_PLAN.md) holds what was there, what was measured in 0.6.6 and what came of it.

| The clinic, with somebody in the waiting room | The warehouse |
| --- | --- |
| ![Clinic](screenshots/clinic.png) | ![Warehouse](screenshots/warehouse.png) |

### Decisions

- **A place is decided as a whole.** Every cupboard used to roll for itself, so a building held about the same in every world, and often three of the same flashlight. Now a flat, a shop or a street is filled in one go,
  and knows what it has given already.
- **Rich or bare is luck, but not everywhere.** A flat may be untouched, searched or plundered. What takes a crowbar or a lot of noise to get into has never been plundered: otherwise nobody would try twice.
- **Two buildings were added,** a clinic and a warehouse, because the settlement had neither and "medicine is in the clinic" needs one. They are made of walls and furniture that exist. Only the two signs are new drawings.
- **The totals stayed.** What the clinic and the warehouse hold was taken from cars and drawers, so the days of food, the medicine and the weapons in a world are about what they were.
- **Loot does not come back.** That was not asked for, and it is what makes one go further out.
- **Zombies are replaced, not respawned.** Nobody stands up again where he fell. Somebody else comes, days later, from the road or the forest, and walks in.
- **Shutting a door counts.** Nobody comes out of a house that was cleared and closed.
- **The fourth step of rarity stays.** Common, uncommon and rare were asked for. "Exceptional" (first aid kit, axe, big rucksack) existed above them and still does.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Home had food for less than two and a half days | Without repeats a cupboard with few lines in its table runs out of them | More of each instead of more often. It is 2.7 days, 2.9 before |
| After loading, unopened cupboards could hold something else | Furniture that was broken up is gone after loading, and a place without it is filled differently | All places are decided before it is taken away. It takes 5 ms |
| A visitor of the house was set down before the gate, in plain sight | It was written for sleepers, and used while he is awake, too | If he could see it, it walks from where it is. It takes less than a minute |
| Those who died would have stood there again | Their bodies are covered by snow after days, and a save without zombie and body looked like one from before they existed | A save lists the places it knows |
| `main.tscn` lost the script of the new node without a word about why | Two resources had the same number | Names instead of numbers for new ones |
| The full test run took over two minutes | Two more suites, and four cores | The suites run in the background now |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Places | `loot/loot_place.gd`, `loot_place_kind.gd`, `loot_odds.gd`, `data/places/` (new); `loot/loot_table.gd`, `loot_entry.gd`, `loot_container.gd` | Fates, limits, no repeats, better condition of rare finds |
| Tables | `data/loot/`: 7 new, most others adjusted | What is where, and how much |
| Buildings | `tools/bake/blueprints.gd`, `building_baker.gd`, `district_baker.gd`, `tools/art/props.py`; baked: `clinic.tscn`, `warehouse.tscn`, two signs, the other buildings, `test_district.tscn` | Clinic, warehouse, places, points where zombies arrive |
| Population | `world/population.gd`, `population_config.gd`, `data/population/settlement.tres` (new); `world/spawn_point.gd`, `district.gd`, `main/main.gd`, `main.tscn` | How many, when, where |
| Fairness | `entities/zombie/zombie.gd`, `game/shelter.gd` | Nobody is set down in sight or at the house |
| Rules, saves | `game/sandbox_settings.gd`, `save/session_state.gd`, `entities/corpse/corpse.gd` | The maximum, who fell where and when |
| Tests | `test_scavenging.gd`, `test_population.gd` (new); `test_loot.gd`, `test_furniture.gd`, `test_save.gd`, `test_rest.gd`, `test_winter.gd`, `test_sound.gd`, `test_footprints.gd`, `test_performance.gd`, `test_suite.gd`, `entity_ids.txt`, `run_tests.gd`, `run.sh`, `capture.gd` | See below |

### Testing

All 31 suites pass on Godot 4.8 and on 4.7.2, 78,621 checks on each. New are `scavenging` and `population`.

**Tests that were changed.** Not to make them pass, but because the settlement did: it has two more buildings, five more windows, one more woodpile and two more zombies. The snow where the footprint tests walked is the floor of the warehouse now,
so they walk elsewhere. "Weapons" in the loot test no longer count planks, which are building material first; the new limit is narrower. A woodpile is judged by 20 worlds instead of one, since others may have helped themselves.

**Scavenging,** over 25 to 150 worlds each: every container belongs to the right place; houses, shop, clinic and warehouse hold different things; nothing twice in a container, limits for lasting and rare things; the same flat is worth a lot in one world and
little in the next; locked places never come up empty; rare things are gone first and in good condition; the order of opening changes nothing; saving, loading and broken furniture change nothing.

**Population:** the maximum; a day after all were killed at most a third are back; one at a time; nobody during a hunt; every point is free, reachable and away from the house. In days of killing and coming back with the survivor in nine places,
129 came, the closest 26 metres away, none on the screen, in sight, at the house or in a crowd. Nobody for 30 hours where somebody fell, then more by the day; closed houses stay empty; bodies go, except those with something in them.

**Saves.** The kept saves of versions 1, 2 and 3 load. A game was started with the *exported* 0.6.6, saved, and continued with the exported 0.7.0: same bag, same place, same zombies, nothing lost. In an old save unopened cupboards hold what 0.7.0 puts there.
The save format is still 3.

**Performance.** 0.6.6 and 0.7.0 were measured in turns, three times each, with 200 zombies: 2.42 to 2.50 ms per frame and 2.44 to 2.53 ms when they are calm, 3.0 to 3.3 and 3.0 to 3.3 when all are alerted. With 162 zombies a look around takes 0.1 ms and
choosing a place under 4 ms, once in 38 seconds at most.

**Pictures.** Both buildings were looked at from outside and inside. The drawings of all props were made again from nothing: no difference.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 13) were exported. The game data of both was started on Linux, saved, closed and started again. The line about two leaked objects at closing is still there sometimes, as in 0.6.6.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. The balance over 30 days was simulated, with zombies killed by a program: nobody has played it for that long.

## 2026-12-29 · The survivor can be seen for what he is

Version 0.6.6. No new mechanics and no changed numbers. The [audit](CHARACTER_DETAILS.md) holds what was there, what was wrong, what was done and what was left out on purpose.

![Above 0.6.5, below 0.6.6](screenshots/character.png)

### Decisions

- **Layers instead of pictures of every combination.** Three slots, wounds and eight things to hold make thousands of combinations of 72 movements in 8 directions. The thing in the hand was a sheet
  of its own already, with only the pixels that can be seen. Clothes, bags and wounds are done the same way now, and nothing of the old way is left beside it.
- **The bag that was painted on is gone.** Without a bag there are only pockets, the rules said so all along.
- **A state has to stand behind everything.** Snow on the shoulders or dirt would look nice and mean nothing, so they are not there.
- **`InjuriesComponent` watches.** Health is one number. That a bandage is on, and that hunger bites nobody, had to be remembered by somebody, and it changes nothing about the health.
- **Limping keeps its speed.** It was slower steps of a healthy man, and it is slow steps of a limping one now.
- **He is a boy of sixteen, hurt in a cruel world:** a torn sleeve and a dark patch are enough.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Bright lines across the body at night | The shader lights every pixel with nothing above it, and a sleeve on a sheet of its own has nothing above it | Such pixels have an alpha of 254, and the shader leaves them alone |
| The crowbar lay on top of the rucksack | Looking away, the right hand is behind the body, and so are clothes | The held thing moves below them in three directions. Which three was measured against pictures of everything together |
| A blow would have made the game wait for 30 ms | The sheet of the wound was loaded in that moment | It comes with the player; frames that look the same share one texture |
| Drawing one look took 25 seconds | The whole cell was rendered for a small patch on an arm | Only a window around it is |
| The deel shone yellow from behind | Its border was found by the distance along the thigh, and a bent knee is far away for that | It is found along the shin |
| `rest` failed once in a while, in 0.6.5 too | Nomin likes the armchair. With her in it he talks to her, as he should, and the test wanted to sit down | The test sends her out of the way |
| A film of the exhausted survivor showed him at ease | He had little breath left, but was not exhausted by the rules | The film sets the state itself. The picture was looked at before it was believed |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Layers | `components/overlay_sprite.gd`, `worn_item_sprite.gd`, `injury_sprite.gd` (new), `held_item_sprite.gd` | One way to draw something over the body |
| Wounds | `components/injuries_component.gd` (new), `entities/player/player.gd`, `player.tscn` | What can be seen of them, and two keys in the save |
| Bearing | `entities/player/player_animation.gd` | `winded`, `nurse`, `weary`, `limp` |
| Breath, night | `fx/breath.gd`, `fx/moonlit.gdshader` | From the mouth; edges only where the figure ends |
| Items | `items/properties/wearable_properties.gd`, `data/items/`: six things to wear, `frying_pan`, `crowbar`, `wooden_plank` | `look` |
| Drawing | `tools/art/survivor_outfit.py` (new), `characters.py`, `survivor_moves.py`, `survivor_hands.py`, `tools/bake/art_baker.gd` | Figure, clothes, layers, new movements |
| Drawn | `assets/prototype/characters/survivor/`, `held/`, `worn/` (new) | Written by the scripts |
| Tests | `tests/suites/test_appearance.gd` (new), `test_combat.gd`, `test_moves.gd`, `test_save.gd`, `test_day_night.gd`, `test_rest.gd`, `run_tests.gd`, `run.sh`, `capture.gd`, `film.gd` | See below |

### Testing

All 29 suites pass on Godot 4.8 and on 4.7.2, 59,781 checks on each. New is `appearance`: everything that can be worn has a drawing for every movement, direction and frame; it is seen as soon as it is put on and gone when it
is taken off; every layer stays on the body while he walks, limps, crouches, strikes, dodges, is hit and dies; wounds, bandages and what heals them; hunger leaves no marks; saving and loading, also without the new keys;
which bearing comes when, and what comes before it; the same speed as before while limping.

**Pictures.** Sheets lying on each other were compared with pictures of everything drawn together, 40 random ones per direction: about 10 pixels of a figure differ, 24 at most without anything in the hand. They are shades at the seams.
Walking, limping, gasping, bandaging and going to bed were filmed in the game and looked at. All drawings were made again from nothing: 132 files, all the same.

**Saves.** The kept saves of all versions load. A game was started with the *exported* 0.6.5, saved, and continued with the exported 0.6.6: nothing lost. The save format is still 3.

**Performance.** 0.6.5 and 0.6.6 were measured in turns, three times each, with 200 zombies: 2.35 to 2.58 ms per frame and 2.40 to 2.42 ms when they are calm, 2.9 to 3.1 and 2.9 to 3.6 when all are alerted. No difference that can be told from chance.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 12) were exported. The `.apk` grew from 61.9 to 65.7 MB, which is the new sheets. The game data of both was started on Linux, saved, closed and started again.
Closing the game sometimes leaves a line about two leaked objects in the log, in 0.6.5 as often as in 0.6.6 (7 of 10). Nothing is lost by it, and the cause is not known yet.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. How long a phone takes to load the sheet of a jacket when it is put on is not known.

## 2026-12-29 · Bag, stove, bench and HUD

Version 0.6.5. No new features. The [audit](CHAPTER_1_POLISH_2.md) holds what was wrong with the inventory, the crafting panels and the HUD, and what became of it.

![Before and after: the bag beside a chest, the stove, the work bench, the HUD when everything is wrong](screenshots/polish_2.png)

### Decisions

- **Suspicions were tried out first.** A throwaway test played every suspected fault on 0.6.4. Seven were real. Two were not (empty piles on the ground, a wrong gauge after loading), and nothing was changed for them.
- **One language for "how is it".** `Mark` (a small tinted icon) stands before a kind of thing, a price, a trouble and at the gauge, always the same one for the same thing. A colour never stands alone.
- **What can be done comes first.** Lists are sorted by it, and everything that cannot be done says why: in the list, beside it, on the button.
- **Nothing moves under a finger.** Fixed heights and places cost some empty room, and in return the third tap lands where the first one did.
- **A click that belongs to a panel is not a blow.** The second click of a double click used to reach the world, because the panel was gone by then.
- **Warn, do not forbid.** A bandage without a wound can still be used. The game says that it is wasted.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Icons became white squares | A texture that is only loaded while drawing is freed before it is drawn | `Mark` holds on to it |
| The pause menu was wider than the screen, only the first time | A report without a size yet passed a width of 0, and 0 had been given the meaning "do not wrap" | An explicit `ReportLine.ONE_ROW` |
| A new suite reported 0 checks and no failure | Suites are listed by name in two files, and it was in neither | It is in both, and the number of checks was read before it was believed |
| The test for a full house passed without testing it | The flour that was used up made the room that should have been missing | It now insists that something lies on the floor |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Shared | `ui/mark.gd`, `report_line.gd` (new), `condition_report.gd`, `ui_style.gd`, `game/condition.gd` | One icon and one row for everything that is said about a state; tints of the kinds of things; order of the troubles |
| Bag | `ui/inventory/inventory_screen.gd`, `.tscn`, `item_grid_view.gd`, `equipment_slot_view.gd`, `item_details.gd` (new, taken out of the screen) | I1 to I8, I11 |
| | `components/item_use_component.gd`, `main/main.gd` | Eating from afar, waste, dropping what is gone |
| Crafting | `ui/list_panel.gd`, `list_row.gd` (new), `world_panel.gd`, `ui/home/stove_panel.gd`, `work_panel.gd`, `home/work.gd`, `home.gd`, `home_stove.gd` | C2 to C8 |
| | `entities/player/player.gd`, `main/main.gd` | C1, and what lands on the floor |
| HUD | `ui/hud/hud.gd`, `stat_bar.gd`, `entities/sister/sister_report.gd` | H1, H3, H4 |
| Art | `tools/art/ui.py`, `items.py`, `assets/prototype/ui/stat_*.png`, `assets/prototype/items/nails.png` | H2, icons for the kinds of things |
| Texts | `locale/ui.csv`, `items.csv`, `story.csv` | 12 new ones and three reworded, in both languages |
| Tests | `tests/suites/test_consistency.gd` (new), `test_inventory_screen.gd`, `test_home.gd`, `test_condition.gd`, `run_tests.gd`, `run.sh` | See below |

### Testing

All 28 suites pass on Godot 4.8 and on 4.7.2, about 59,500 checks on each. New are, among others: every item in both languages with mouse and finger, alone and beside a chest, without the bag changing its height; real double clicks and double taps on "Cook"; every food against what it promises; every dish and building against
its price, with nothing else changed in the whole house; a kitchen without room; saving in the middle of cooking; all troubles at once on four screen sizes.

**Saves.** The kept saves of all versions load. A game was started with the *exported* 0.6.4, saved, and continued with the exported 0.6.5: same place, same bag, same story, no section lost.

**Performance.** 0.6.4 and 0.6.5 were measured in turns on the same machine, three times each: both between 2.4 and 3.4 ms per frame with 200 zombies. No difference that can be told from chance.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 11) were exported. The game data of both was started on Linux, saved, closed and started again.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Touch was tested with simulated fingers at phone sizes. The new Mongolian lines need a native speaker.

## 2026-12-29 · Chapter 1, polished

Version 0.6.4. Nothing new to do, but what there is hangs together better. The [audit](CHAPTER_1_POLISH.md) holds every finding, what became of it, and what is left to decide.

![Before and after: stove, work bench, bag beside a cupboard on the phone](screenshots/polish.png)

### Decisions

- **Bugs before comfort.** The worst one could not be seen in any single play: in ten worlds the whole settlement held 0 to 8 pieces of felt and 0 to 3 sheets of metal, and all upgrades together need 6 and 4. The story asks for felt on the walls,
  and in most worlds that was impossible. More weight in the tables would only have made it rarer. So a table may now hold something certain, beside chance.
- **The game says what it already knows.** How long the fire lasts, for how many hours there is food, how well the house can be seen: all of it was calculated and nobody was told. Most of this version is words in the right place.
- **Only who is there notices.** The fire, the door that gives way, the storm that ends: messages come to somebody who is at home and awake. A warning on the other side of the settlement would be magic.
- **A trap is nobody.** A zombie on the nail board used to know where the brother was, because every wound counted as his. Now it gets up and goes on.
- **Nothing was added to the numbers of combat.** An idea (strike at those who stand first) was measured in simulated fights and dropped, because it changed nothing.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| The stove closed itself every few seconds when he was freezing | A panel closes on any loss of health, and cold is one | Only blows by somebody count |
| Whoever waited at home was found twice as often | `HomeWatch` left only the sleeping to `SleepComponent`, but that sends visitors while waiting as well | It asks whether time flies, not why |
| The bag did not fit beside the big chest | The layout tests knew containers up to 6 wide, the chest has 8 | They know 8 now; what is worn steps aside |
| On the phone he struck the wall | The nearest zombie was chosen by distance only | It has to be one he can hit |
| "It lasts until morning", and the stove was out when he got up | Calculated to the minute: it went out in the minute of getting up | A quarter of an hour in reserve. Found by a test that lets the night pass |
| Reading every note failed in one run out of twelve | Nomin had sat down at the table with the letter, and E rightly spoke to her | The test keeps her in her room |
| Nomin's test for the morning failed after she had learnt to stay under the blankets | Its stove was full of wood, but nobody had lit it | The test lights it |

### Files

| Part | Files | Why |
| --- | --- | --- |
| Daily survival | `components/body_temperature_component.gd`, `item_use_component.gd`, `items/properties/*.gd`, 12 files in `data/items/` | Hot food warms; items name their movement |
| | `game/condition.gd`, `ui/hud/hud.gd`, `need_gauges.gd`, `ui/world_panel.gd` | Supplies at home, the morning, only blows flash and close panels |
| | `world/climate/weather.gd`, `weather_type.gd`, `data/weather/snowstorm.tres`, `world/heat/heat_source.gd`, `home/home_watch.gd` | The end of a storm, a fire that burns low, weather saved as it is, visitors counted once |
| | `entities/player/player.gd`, `player.tscn`, `player_animation.gd`, `tools/art/characters.py`, `survivor_hands.py`, `survivor_moves.py`, `assets/prototype/characters/` | Movements for eating, drinking, bandaging |
| The house | `loot/loot_table.gd`, 7 tables in `data/loot/` | What the house cannot do without is certain |
| | `home/home.gd`, `home_stove.gd`, `work.gd`, `trap.gd`, `data/heat/home_stove_better.tres` | What is good for what, heating on the stove, traps in game time, the better stove holds more |
| | `ui/list_panel.gd`, `ui/home/stove_panel.gd`, `work_panel.gd`, `world/props/door.gd`, `door_handle.gd` | Until morning, the state of the house, back after the work, battered doors |
| The bag | `ui/inventory/inventory_screen.gd`, `.tscn`, `item_grid_view.gd`, `inventory/inventory_grid.gd` | Stack same, sorting, weight, reasons, room on the screen |
| Combat | `combat/melee_component.gd`, `entities/player/player_strikes.gd`, `entities/zombie/zombie.gd`, two of its states | No blows at walls, traps betray nobody |
| Nomin | `entities/sister/sister.gd`, `sister_mind.gd`, `sister_activity.gd`, `data/sister/activities.json`, `data/story/lines.json` | Flight, looking at him, blankets, the bottle goes back |
| Interface | `main/main.gd`, `main/story_teller.gd`, `narrative/story.gd`, `ui/story/talk_panel.gd`, `ui/notices/notices.gd`, `locale/ui.csv`, `story.csv` | Who is told what and when, one thing at a time, tapping through talks |
| Tests | `tests/run.sh`, `capture.gd`, `film.gd`, 11 suites | See below. The runner starts the longest suites first |
| Baked again | `world/districts/test_district.tscn` | Same district; only the internal numbers of its parts differ |

### Testing

All 27 suites pass on Godot 4.8 and on 4.7.2, about 57,000 checks on each, 900 more than before. New are, among others: what every world must hold, every upgrade built from it, the stove's forecast checked by letting the night pass, with the wood it asked for and with one piece less, panels while freezing,
visitors while waiting, a zombie on nails, "stack same" with a cupboard that gets full, layouts with the biggest chest on 8 devices, a danger in the middle of a conversation, every thought in both languages above the open bag.

**Saves.** The kept saves of all versions load. A game was started with the *exported* 0.6.3, saved, and continued with the exported 0.6.4: same place, same bag, same story, no section lost.

**Performance.** 200 zombies: 2.4 ms per frame calm, 2.9 ms all hunting. Unchanged.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 10) were exported. The game data of both was started on Linux, saved, closed and started again.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Touch was tested with simulated fingers at phone sizes. Nobody has listened to the game or played it for a week of its days. The new Mongolian lines need a native speaker.


## 2026-12-29 · Using things

Version 0.6.3. Whatever the survivor uses, he now uses with his hands: he turns to it, takes the step that is missing, reaches out, and it happens when the hand is there.

![Using things](screenshots/interaction.png)

### What was there already

- `Interactable` and `InteractionDetector` knew what was in reach and what E would do. Pressing it worked at once, from 1.5 metres away and with his back to it.
- `TaskComponent` did everything that takes a while, with progress, a sound and an end when he moves or is hurt.
- 37 movements, none of them for the hands.

All three stayed. Between the key and `Interactable.interact()` there is now one component, `PlayerInteraction`.

### What is new

- **Doors:** pushed or pulled depending on the side, unbolted, pried. The leaf swings when the hand arrives, he steps out of its way, and somebody in the doorway keeps it from closing.
- **Cupboards** are searched the first time (0.6 to 1.4 seconds) and only opened later. Letting go half way loses nothing. At home nothing is searched: he knows what is in his own cupboards.
- **Single things on the ground** are picked up straight into the bag, standing or crouched. A heap, or something that does not fit, opens the list as before.
- **Windows:** from inside one sees further into the street, from outside into the room, and he says in one line what there is: nobody, one, several, one close by, or nothing but snow or night.
- **Resting:** he sits on benches and armchairs and lies on beds.
- **The sign** fades in, says "Stop" while he is busy, is pale when something cannot be used now, and tells why when one tries. The thing itself brightens. The button on the phone follows.

### Decisions

- **Short gestures finish, long ones let go.** Opening a door on the way through costs 0.2 seconds, measured against an open one. Searching and looking end with the first step.
- **He steps closer with the ordinary movement,** not with a movement of its own: collisions, weight and footprints are right without anybody thinking of them. At most 3.6 metres, 2.6 seconds, and never when he is near enough.
- **A door is open or closed, nothing between.** The half open leaf is a picture for 0.12 seconds. Collisions, noise, warmth and saves know nothing about it.
- **Windows inform, they do not help to hide or to shoot.** The view is the camera and the building opening to the eye. No action was added to things that are only there to be seen.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Cupboards could be emptied from the street, through the window | What is out of reach was decided by what blocks *sight* (since the first district) | `Reach` counts a wall as a wall, with or without a window |
| A chest could only be used from outside | It stands with its doors to the wall. The old gap hid it, and the test stood outside as well | Used from wherever one gets at it; tests stand on the side of the thing |
| Nobody could look at the family photographs (since 0.6.0) | They hang above a chest that is always nearer | They come first while there is something new to think about them |
| Walking on right after E left the door closed | A new key cancelled the gesture | Short gestures finish |
| The footprint test of 0.6.2 failed in two runs out of five | It also measured how far a zombie wanders *after* the trail, and that may be round a house | Only the trail is measured |

### Testing

All 27 suites pass on Godot 4.8 and on 4.7.2, about 56,100 checks on each. New is `interaction`: everything usable in the district, used once from its own side of the wall; every door from both sides; every window
from both sides, whole and broken, with nothing taken through it; no step without need; turning, stepping closer, something in the way; ending it by walking, a blow, a shove, a dodge, a wound; keys held down; which movement is
shown for what; searching once; doors with an impatient finger, somebody in the doorway, straight through; signs and the button on the phone; every text in both languages.

**By eye.** Films of opening, walking through and closing, searching, looking out and in, picking up standing and crouched, prying, tending the stove, sleeping and sitting, and pictures of the whole screen with keyboard and with touch controls.

**Performance.** With 200 zombies: 2.4 ms per frame calm, 3.1 ms all hunting. Measured one after the other on the same machine, 0.6.2 and this version differ by less than two runs of the same one do.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key, version code 9) were exported. The game data of both was started on Linux: he walked, the game was closed and started again, and everything was where it had been.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Whether reaching for things feels right under a thumb is for somebody holding one to say. The Mongolian lines need a native speaker.


## 2026-12-29 · Footprints

Version 0.6.2, a small one. The survivor leaves footprints in the snow, and zombies can make a little of them. Nothing else changed.

![Footprints](screenshots/footprints.png)

### What was there already

- **Steps:** since 0.6.1 `PlayerAnimation` says when a foot comes down, by the ground covered. Somebody standing takes no steps, so there was nothing to prevent.
- **Ground:** `District.get_ground()` names the floor for a quarter of a tile. Good enough for the sound of a step, not for a picture on the ground.
- **Weather:** `Weather.snowfall` and `Weather.wind` glide from one spell to the next, `GameClock.ticked` carries everything slow, and sleeping runs through it as well.
- **Zombies:** a search begins with a lead and a heading. A footprint is exactly that.

### What is new

- **Footprints** in 16 directions, laid out in metres and projected like the tiles. A run leaves deeper and longer ones with a little snow thrown up at the toe, and in drifts everybody sinks in further.
- **They wear away:** 90 game minutes in calm weather (under four minutes at the default length of a day), 19 in snowfall, 6 in a storm.
- **Zombies** that have nothing better to do may notice a fresh one within 2.5 metres, go there, follow the way it points for a few metres and look around. That is all.

### Decisions

- **The pixel decides, not the floor type.** A mask made together with the tiles knows where snow is to be seen. In a trampled yard footprints stop at the bare spots, and at the kerb they stop at the ragged edge.
- **One node for all of them.** A `MultiMesh` needs one change per step. Single sprites would have been hundreds of nodes, and drawing them by script would have repeated all of them with every step.
- **Game time, not seconds.** Whoever sleeps through a storm wakes up to untouched snow.
- **A clue, not a scent.** Chance, a short reach, only fresh ones, one lead, then a minute without interest. Zombies that hold a trail would make every way home a mistake.
- **Not saved.** They are gone within minutes anyway, and the save format stays as it is.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| A quarter of the places in solid snow were "not snow" | A point exactly on the edge of a tile belongs to a pixel whose middle is in the next tile | Ask for the middle of the pixel |
| The footprint was a hand's breadth behind the boot | The step was placed where the heel lands | Moved forward until films of the feet matched |
| Baking the district would have saved 512 footprints into it | `_ready()` runs while the navigation is baked | The node is added after that |

### Testing

All 26 suites pass on Godot 4.8 and on 4.7.2, about 53,900 checks on each. New is `footprints`: all eight directions, left and right in turn, running against walking, drifts, standing, striking, pushing
against a wall, sneaking, indoors, asphalt, 6,000 random steps all over the map, the mask against the pictures, fading in four kinds of weather, a night, the limit, a new game, and what zombies notice and
what not.

**By eye.** Films of the feet towards the east, north and west, walking and running; pictures by day, at night, in a storm, in a drift, in a trampled yard and of 512 footprints in all 16 directions. That last one also in
OpenGL ES 3.2, the mode phones use, drawn by a program and not by a phone.

**Performance.** 512 footprints on the screen are one draw call more (262 instead of 261). A step costs 0.03 ms, the fading 0.2 ms once per half game minute, a glance of a zombie 0.1 ms at worst. With 200 zombies
and a full trail: 2.3 ms per frame calm, 2.9 ms all hunting, the same as in 0.6.1.

**Balance.** The same four-minute walk through eight worlds, with and without zombies reading footprints: about one search in 24 began with a footprint, and the time zombies spent hunting did not go up.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key) were exported. The game data of both was started on Linux: he walked, the game was closed and started again, and everything
was where it had been; footprints were drawn from the packed files of both.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone, so the frame rate there is not known. Whether the footprints are strong enough on a small bright screen is for somebody
holding one to say.


## 2026-12-28 · A body for the survivor

Version 0.6.1. Only the survivor changed: how the body moves, what is drawn of it, and how it fights. No new places, items, enemies or story, and nothing about zombies, Nomin,
the home, survival or saves.

![Movement](screenshots/moves.png)

### What was wrong

- Speed went from nothing to full in a quarter of a second at the same rate up and down, and the sprite jumped to the new direction in one frame, also when turning round.
- There were six movements. Between them was nothing: walking became standing from one frame to the next, a blow ended in the idle pose.
- Animations ran on their own clock, scaled by speed, so feet slid a little. The frame that hit was shown roughly when the blow landed, but later when tired.
- With empty hands the attack button shoved.

### What is new

- **Weight.** A walk is up after two steps, a run after half a second, and coming out of one takes a third of a second and half a metre. The body turns through the directions between.
  Whoever turns back out of a run digs in the heels first. A heavy load and wounds make all of it slower.
- **37 movements in 8 directions** instead of 7, all drawn anew: breathing, setting off, four gaits, stopping on either foot, braking, turning on the spot, crouching, sneaking, three
  stances, being hit from the front and from behind, falling.
- **Crouching** (C, or a button on phones): 0.95 m/s, heard from 1.2 metres instead of 3.5. Running, fighting and being hit end it.
- **Dodging** (Ctrl, or a button): 1.3 metres in 0.4 seconds for 16 stamina, with a pause of 0.7 seconds.
- **Two punches** with empty hands. Shoving stays on its own button, which phones now show always.
- **Each kind of weapon has its movement:** knives stab, hammer and pan come down from the shoulder, pipe, crowbar and plank sweep, the axe falls. After a fight it is held up for a few seconds, also
  while walking. The numbers of the weapons are the same as before.

### Decisions

- **Weight at the end of a change, not at its beginning.** Every key does something in the same frame. The delay people hate is the one before anything happens.
- **Blending in the drawings.** Godot cannot mix two pixel pictures, and fading between them looks like a ghost. So the poses between are drawn, and four gaits share one step.
- **Feet follow the ground and blows follow the hit.** The animation has no clock of its own there, so the two cannot drift apart.
- **The dodge protects from nothing.** It works because a lunge comes down where one was. Running is faster and cheaper, so it is no way to travel.
- **Fists are a way out, not a weapon.** They need about eight seconds and more strength than one has for a single zombie, do not stop a lunge and break nothing.
- **Shoving gains exactly the room it did.** The first version stepped forward with it and gave away 13 centimetres; now the feet stay where they are.
- **Sneaking is quiet, not invisible.** Making it harder to be seen would have meant changing the zombies.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| After walking diagonally one always ended up looking straight | Two keys are never let go of in the same frame | If the direction changed less than 0.08 seconds before the end, the one before counts |
| Standing at a wall and turning away, one braked first | The speed one wanted to have was still there | A body that does not move has no speed to lose |
| A raised axe was cut off at the top | The cell was 64 pixels | Things in the hand have cells of 96, and only what is visible is stored |
| All sheets together would have been 30 MB of memory on a phone | Most of a cell is empty | One atlas without the empty space: 9 MB |
| Whoever died facing south lost their feet | Lying flat is longer than a cell | One falls onto the rucksack, knees drawn up; every sheet was checked for pixels at its edges |
| Five windows could not be broken in the tests any more | The test put the survivor inside a cabinet, and a step pushed them out of it | The test stands where somebody can stand |

### Testing

All 25 suites pass on Godot 4.8 and on 4.7.2, about 47,800 checks on each. New is `moves`: speed curves, all directions, turning, two keys let go of one after the other, walls, the order of
movements, steps against ground covered, the frame that hits against the moment of the hit for five weapons and fists, fresh and tired, sneaking past a zombie, dodging out of a lunge, the
way of each punch, and one minute of random keys. One earlier run on 4.7.2 failed on a single slow frame (20 ms) with 200 zombies; 15 repetitions stayed below 13 ms, with the old code and the new alike.

**By eye.** `tests/film.tscn` plays the game with pressed keys and saves strips of pictures. Sixteen of them were looked at, mostly towards the east and south; the other directions were checked on the drawn sheets.

**Old saves.** Recorded games of versions 1, 2, 3 and 0.6.0 load. Crouching is a new optional field; the format stays 3.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key) were exported. The game data of both was started on Linux: he walked, the game was closed and started again; the position, bag, clock,
weather and Nomin's needs were kept.

**Performance.** With 200 zombies: calm 2.2 to 2.9 ms of script and physics per frame, all hunting 2.8 to 3.6 ms, no different from 0.6.0 on the same machine. The survivor's pictures take 9 MB instead of 5.
Not measured on a phone.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. **Nobody has held the controls:** whether walking feels right in the hand is a question for a person with a
keyboard or a phone. Nobody has listened to the sound of the punches.


## 2026-12-28 · Phase 6, "The Beginning": somebody who needs you

Version 0.6.0. After the [plan](PHASE_6_PLAN.md), which lists what was there already, the conflicts, and what was decided.

![Home](screenshots/home.png)

### What is new

- **A home.** The settlement grew by 16 tiles to the east, because nothing that old saves know may move. The house has five rooms, a brick stove, a yard with a broken
  back gate, and the things a family leaves lying about.
- **Nomin,** seven. She sleeps, eats, reads, draws, plays, sweeps, looks out of the window, and decides herself what comes next. She hears what zombies hear, hides, and
  comes to the door when one returns. Her drawings end up on the wall.
- **Looking after her:** food, warmth, sleep, joy, fear, health and illness, and a bond that grows with time spent. Her state follows from what the player does: whether there is
  soup, whether the stove was filled before bed, how long she was alone, whether promises were made.
- **Working on the house:** cooking, repairs, and nine upgrades from the same materials the district already had, plus felt, wire, nails and sheet metal.
- **Visitors.** The zombies around notice smoke and light. Doors, shutters, a closed yard, nail boards and a line with bottles are the answers.
- **A story** in chapters, told by conversations, objects, the radio and somebody across the street. The parents' fate stays open.
- The survivor became sixteen: the stubble is gone.

### Decisions

- **Zombies do not hunt a child.** They come for the house. What happens then is told in one sentence.
- **Thoughts, not missions.** "Bring in wood before it gets dark" ticks itself off when there is enough wood, however it got there. Nothing waits for it.
- **One list of facts** (`Facts`) feeds dialogue, objectives, events and the radio. A line says when it fits; the code never asks which line it is.
- **No second save system.** Five optional sections in the same file, format 3.
- **Chapter 5 is not there,** and there is no button that says so.

### Balance

A temporary test played whole days quickly: filling the stove, feeding her, going away for hours. What it showed:

| Found | Cause | Change |
| --- | --- | --- |
| Food in the whole district lasted two people for three days | It had been measured for one | More food where people keep it, soup worth more than its parts: 7.6 days raw, 11.8 cooked, plus hares |
| Nomin got ill every night although the stove burned | At ten in the evening the living room had 12 degrees, the children's room behind the wall -8, and -19 before morning | A brick stove warms the wall behind it: the rooms next to it get 35 % |
| With all upgrades the house reached 37 degrees | A fire added the same warmth however hot it was | It tapers off above 22 degrees |
| How cold she felt depended on the frame rate | Her air was read every 20 physics frames, and the clock can run faster | It is read with the clock |
| "Warmer beds" promised something for her and did nothing | Only his bed knew about it | Hers does now, and a test compares both |

Now: with a fire kept, about 16 pieces of wood a day, 12 with felt, a better stove and warm beds. Without any fire she dies on the morning of the second day. Alone for ten hours in a house nobody
worked on, she had visitors in about half of ten simulated days, and one of them got in and hurt her. In the two worlds where door and shutters were built, nobody got in.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| E during a conversation started it again | The survivor's input ran before the panel's | The panel handles E itself |
| The birthday never came up | It belongs to no chapter, and the list asked for the current one | Chapter 0 means any chapter |
| A hungry child chatted about other things | Her troubles were lines like any other | They are urgent, and then rest for six hours |
| Half a word stood beside the panels on phones | The alerts of the HUD lie where a panel needs the space | They give way while a panel covers them |
| A message lay over the buttons of the bed panel | Messages always stood near the hands | They move to the top, one at a time, while a panel needs that place |

### Testing

All 24 suites pass on Godot 4.8 and on 4.7.2, about 31,700 checks on each. New are `sister` (needs, choices, fear, care, saving, the panels on several screens in both languages), `home`
(cooking, repairs, every upgrade, heat, visitors, traps) and `story` (every condition and effect, every chapter, talks to the end, the radio, the neighbour, the letter). They
involve chance, so they were repeated four times.

**Old saves.** Recorded games of versions 1, 2 and 3 load, and get a sister and the prologue. A game recorded with 0.6.0 is now among them. No old item or entity ID changed.

**Builds.** The Windows `.exe` and the Android `.apk` (debug key) were exported. The game data of both was started on Linux: the prologue was clicked through, he walked, the game was closed
and started again; the position, bag, clock, weather and Nomin's needs were kept.

**Performance.** With 200 zombies and Nomin: calm 2.3 ms of script and physics per frame, all hunting 2.9 ms, on the same machine as before. Not measured on a phone.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Nobody has listened to the six new sounds. The Mongolian of the story was written without a native
speaker, and dialogue is where that shows most. Nobody has played the story from the prologue to the letter in one go: the tests reach every chapter, every line and every ending of a thought, but
not the feeling of it.

## 2026-12-28 · Quality release: clearer, not bigger

Version 0.5.0. After the [audit](QUALITY_AUDIT.md), which lists 23 findings and what became of each. No new items, places, enemies or mechanics; the
balance, the controls, the map and all IDs are as they were.

![Before and after](screenshots/before_after.png)

*Left 0.4.0, right 0.5.0: a fight, the bag at a box, pause, going to bed.*

### Interface

- **One place judges the survivor** (`Condition`), one place decides how things look (`UiStyle` and the theme). Before, 17 files had 58 colours of their own.
- **Quiet while all is well.** The six coloured bars were equally loud whether full or empty. Now grey means fine, and whatever is wrong gets a colour and a word.
- **Reasons instead of alarms:** "It is -16° here. The wind makes it 5° too cold for you." The numbers were in the game all along.
- **Food, water and daylight as time.** "Food for 15 h, water for 6 h", "Dark in 1:17". That is what one plans with.
- **The bag no longer hides the gauges.** Selecting food shows on them what it would bring.
- **Pause tells how one is doing,** and lets one read found notes again. Which ones were read is saved as an optional field; the save format stays at 3.
- **Death names its cause.** The attack button, which everybody is still hammering, no longer restarts at once.
- **Phones have a pause button,** and the bed panel no longer lies over live action buttons.

### Feedback

- **A blow draws an arc** exactly as long and wide as the weapon reaches, brighter if it hit something. Reach could only be guessed before.
- **Out of breath** is heard and seen. Before, the button simply did nothing.
- **Zombies that have noticed something stare at it** and groan once. The senses are the same, but there is now a moment to react to. When they
  strike, their raised arms flash.
- **A blow to the survivor reddens the edges** of the picture, not all of it.

### Atmosphere

- Evening snow was multiplied into brown mud. The new colours have the same brightness, so nobody sees farther or less far than before.
- From inside a room the street is dimmed. By day the snow outside used to outshine the room.
- At night people have pale upper edges, like moonlight. Snowflakes at night were darker than the street; now they catch some light.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| On 4.7.2 the bed panel hung out of the screen | `reset_size()` keeps the upper left corner, and a panel that then needs one more line grows downwards, whatever its anchor says | `ScreenArea.shrink()` collapses it onto its anchor, from where it grows the right way |
| The food forecast promised too much, seen as a test that failed once | Cold makes hungry, up to half as much again, and the forecast did not count that | It does now, and the test sets the cold itself |
| The Mongolian title did not fit its column | Its width had been chosen for English | The column measures the longest word. A test opens every menu on 8 devices in both languages |
| "You are freezing" stood over the open bag | Notices from before stayed | The bag clears them; new ones appear one at a time above it |

### Testing

All 21 suites pass on Godot 4.8 and on 4.7.2, 27,341 checks on each. New is the suite `condition`: levels, words in both languages, causes of cold, forecasts
compared with what really happens, gauges, notices, whole pixels. Every menu is opened on 8 screen shapes in both languages, and every note in both
text sizes. The suites that involve chance were repeated 4 times (zombie 16 times). A test of the staring zombies had failed in 2 of 9 runs, because an idle
zombie may look away before it is sure; the test now holds its gaze.

**Old saves.** Recorded games of versions 1, 2 and 3 load. No item or entity ID changed.

**Builds.** The Windows `.exe` and the Android `.apk` (arm64 and armv7, debug key) were exported, and the signature and version of the APK were checked. The game data
of both was started on Linux, played, closed and started again: the position, bag, clock and weather were kept.

**Performance.** Versions 0.4 and 0.5 were measured in turns, three times each, with 200 zombies on the same machine. Script and physics per frame: calm 2.0 ms
before and 2.2 ms now, all hunting 2.7 ms before and 2.8 to 3.2 ms now. The new interface needs about 40 more draw calls (350 instead of 310 in the
busiest picture). Neither has been measured on a phone.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone: touch, cutouts and text sizes were only checked with simulated fingers
and screen shapes. Nobody has listened to the two new sounds (gasping, refusal). The new Mongolian texts have not been read by a native speaker. No new player
has tried whether the screen explains itself.

## 2026-12-28 · Phase 4: dense district, deeper survival

Version 0.4.0. After the [plan](PHASE_4_PLAN.md). One stage at a time, each tested before the next.

### Stage 1: loot and scarcity

- Rarity belongs to the item, the place decides what fits there. Before, every table repeated its own idea of how rare an axe is.
- A container can have its own table and may have been looted already. The blueprint tells the story: the shop's sales floor was
  plundered, its back room less so; one flat belonged to a family, the other to a builder.
- Water: an empty bottle can be filled with snow and melted at a fire, which costs fuel. Without it the district ran dry for good
  after one or two days, however well one played.
- Frozen buuz have to be heated at a fire. Coal burns longer than wood.
- A test now adds up what the whole district holds, in days of food and water.
- **Old saves:** containers that were opened stay as they are. Those nobody has opened yet follow the new tables.
- An old test failed once in a while: the cold had already raised hunger before it took its first value. It now sets that value itself.

### Stage 2: a denser district

The map is as large as before (40x40 tiles). What was added has to be useful:

| Place | What it is for |
| --- | --- |
| Bathrooms, desks, bedside tables, washing machine | small, different finds: medicine, clothes, rags |
| Caretaker's room | boarded up; the planks have to come down first, loudly |
| Shop stockroom and back door | locked, with the best food behind them. A crowbar opens them quietly, an axe loudly, a hand from inside |
| Garages | a workshop with tools; next to it a locked unit with a winter's supplies |
| Kiosk, bus stop, vehicles, bins, dumpsters | quick searches on the open street. A car may start its horn |
| Two more gers, sheds, water carts, coal bins, doghouses | every yard keeps something else. One ger is nailed shut, for a reason |
| Gaps in three fences | shortcuts through the ger district |
| Deep snow | slower and more tiring than the cleared paths, for zombies as well |
| Seven notes | tell what happened, and hint at what is left |

- **Locks and boards belong to doors,** not to a new kind of object. Bolts have a side, so a break-in through the window opens the way out.
- **Everything persistent stayed where it was,** so old saves keep what was opened, broken and burned. New things have new IDs (91 → 152).
- Whoever stood where a car now stands is moved aside when an old save is loaded.
- The test that walks to every container found nine that could not be reached or were in the way of a window. That is why the
  bathrooms have no washstand; the shop got it.
- Seen from outside, people inside a closed ger were drawn on top of it. That was there since Phase 3, but only a nailed-up ger with
  somebody in it made it show.
- The art of the props moved into three files with a common kit. `props.py` had become too long.

### Stage 3: zombies

- **Individuals without a new type and without new save data.** A varied copy of the config is made from the world seed and the ID, so all
  existing code goes on reading `config`. Zombies without an ID (tests) are the plain type.
- **Measured first.** Per zombie and frame: 6.6 µs for walking, 1 µs for animation, 3 µs for a decision, and those happen only 8 times a second.
  So the saving had to come from movement. Far away and off the screen they now take every fourth step, four times as long.
- **They were too easy to shake off:** a search went to one point and then poked around it. Now it follows the direction of flight.
  In return, noises give them only a rough idea of the place.
- **Drifting was simulated** for 24 minutes in three worlds with 17 zombies: groups of 3 to 5, homes up to 35 m away from
  where they began, no crowd that swallows everybody.

### Stage 4: combat

- **Balance instead of more damage.** A shove used to be a pause button. Three in a row now knock a zombie down, for almost half the stamina.
  That is a way out of a kitchen, not a way to win.
- **Weapons have a character:** the pan hardly wounds but knocks over, the knife is quick and quiet but stops nobody, the axe does everything
  and is slow.
- **Checked with a bot** that stands still and strikes whatever comes close, 6 fights each against individuals. One zombie: never lost, no
  wounds with most weapons. Two: won, for 27 to 57 health points. Three: with a good weapon, barely. Four: hardly ever.
  The knife had been the best weapon against groups and was made weaker.
- A downed zombie twitches. Without that it looked like a corpse, which one can search.

### Stage 5: the body

- **Tiredness lowers the ceiling of stamina.** Slower blows, less running and longer rests all follow from that, without rules of their own.
- **It runs in game time,** unlike hunger and cold: whoever sets days of 30 minutes should also be tired in the evening. 13 quiet hours or
  about 11 busy ones, so that the first evening ends with looking for a bed.
- **It never wounds.** Somebody who cannot find a safe place shall be weak, not dead.
- **Save format 3.** Games from 0.2 and 0.3 load with a rested survivor and unlocked doors.

### Stage 6: sleeping and waiting

- **Time flies, it is not skipped.** 40 game minutes a second; the stove burns down, the room cools, thirst grows and the player watches it happen
  and can get up at any moment. All systems stay in their own hands.
- **Danger is made of what is there.** The risk of a night is the sum over living zombies nearby, times three with an open door, more with broken
  windows, less in a storm. With all ten zombies alive: ger A 27 %, ger B 36 %, a flat 13 % a night. Clearing the neighbourhood brings it to zero.
- **No way around danger:** nobody can lie down while hunted or in company, and a visitor keeps searching after the sleeper is awake.
- A visitor that started behind a fence had to walk 50 m around it, so starting points with a path longer than 28 m are not used.

### Stage 7: furniture as firewood

- **No menu, no recipe.** One hits the table with an axe. Strength, noise (9 to 12 m), wear and time are the price, all from systems that exist.
- **74 pieces of firewood** in 47 pieces of furniture, about as much as lies around as loot. It costs the place to sleep and the storage.
- **Loot is never lost:** contents fall out, and an unopened cupboard rolls the same loot it would have had.
- **Found by a test:** somebody standing where a bed was could not be reached, because the closest walkable point was in the room next door.
  Zombies now go to where the player entered the gap, take the last steps straight, and find their way out again.

### Stage 8: release 0.4.0

- **Balance of the night,** measured by letting the game sleep through it. At first quilts were worth 14 degrees, and one could sleep until morning in
  thin clothes at -16 °C. Now they are worth 7:

  | In a ger, -25 °C outside | Result |
  | --- | --- |
  | No fire, thin clothes | The cold wakes after 4.6 hours |
  | No fire, deel and fur hat | 7.7 hours, rested |
  | 3 pieces of firewood, thin clothes | 7.7 hours, rested, chilled in the morning |
  | 6 pieces of firewood, thin clothes | 7.7 hours, rested, 18 °C in the room |

  A night costs about 25 points of food and 40 of water.
- **A test that failed now and then** (sneaking past at night) was not a bug of the game: since stage 3 a zombie may turn away before it notices anybody.
  The test now holds its gaze. Twelve repetitions passed.

**What was tested.** All 20 suites pass on Godot 4.8 (24,735 checks) and on 4.7.2 (24,738). The numbers differ because worlds are random.
Saves of versions 1, 2 and 3 load from recorded files. The panels fit at both text sizes in both languages.

**Performance.** Versions 0.3 and 0.4 were measured in turns, three times each, with 200 zombies on the same machine. Script and physics per frame,
on average: calm 2.3 ms before and 3.1 ms now, all hunting 3.3 ms before and 3.6 ms now. Turning heads, groups and drifting cost about a third more
for calm zombies. The district has 10 of them, 17 at most, so it should hardly matter there. It has not been measured on a phone.

**Builds.** Windows `.exe` and Android `.apk` (arm64 and armv7, debug key) were exported; the signature and version of the APK were checked.
The game data of both packages was started on Linux, played, closed and started again: the position, bag, clock and weather were kept.

**What was not tested.** The `.exe` has not run on Windows and the `.apk` has not run on a phone. Nobody has listened to the sounds or played for hours.

## 2026-12-28 · Phase 3: living world

Version 0.3.0. Written after the [plan](PHASE_3_PLAN.md), one feature at a time, each with its tests before the next: sound,
day and night, winter. No existing system was replaced. The reasons behind the new parts are in [ARCHITECTURE.md](ARCHITECTURE.md).

### Decisions

- **One call for sound and noise.** Phase 2 emitted noises that nobody could hear. Now a sound event carries both ranges.
- **Generated sounds** like the art: original, no licences, replaceable one file at a time.
- **Zombies see less in the dark, but a light gives you away.** Otherwise night would only be a disadvantage or only an advantage.
- **The body is cold in real time, rooms and fuel in game time.** With short days nobody should freeze in half the time, but a log
  should still last for part of a night.
- **Rooms, not tiles, have a temperature.** It is enough to make doors and windows matter, and costs nothing on a phone.
- **A new world begins with nine calm hours,** and the survivor carries a lighter and a flashlight.
- **The gers became buildings.** A Mongolian stove needs a home, and a yard full of closed tents had been a pity since Phase 1.
- **Save format 2.** It was changed several times during this phase, but only the final form was ever released.

Different from the plan: overcast weather was added, and the lighter is the only way to light a fire. There are no matches.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Windows could not be broken | `a if x is WindowPane else b as Door`: the cast applied to the whole expression and gave `null` | Written as `if` and `return` |
| One could walk through the wall of a ger | `shape.polygon[i] = ...` in a loop did not reach the shape, so the walls stayed 5 pixels wide | Points are built first and assigned once. A test walks against the wall and asks for paths |
| Stoves heated a kitchen to 50 °C | Warmth and heat loss were guessed separately | A test prints the temperature hour by hour and sets limits |
| Furniture showed through a closed ger | Sorting by position cannot know that the tent covers it | Not drawn while the ger is closed |
| The chest in a ger could not be reached | The beds left too little room beside the stove | Beds moved. The test that walks to every container found it |
| Empty time display after loading | A loaded game starts paused, where the screen is not updated | It is refreshed once after loading |
| Godot reported leaked objects at the end | The sound thread still held what was playing | Everything is stopped a moment before the end |

### Testing

`tests/run.sh`: 15165 checks in 17 suites, all passing, no engine errors or warnings. Run on 4.8 and 4.7.2.

| New suite | Covers |
| --- | --- |
| sound | every event has its files, loops and numbers, every event reaches the `NoiseBus`, zombies react to it, muffling, limits, volumes, windows |
| day_night | clock, day length, light over a day, lamps, what zombies see, flashlight, saving |
| winter | weather and seeds, clothes in minutes outside, stages of cold, rooms, doors, windows, stoves and fuel, gers, saving |

Changed in existing tests: the item and combat tests now allow a hand-held item that is not a weapon (the flashlight), and the save
tests cover the new sections. Nothing was removed. `tests/data/save_v1.json`, a game from 0.2.0, still loads; `save_v2.json` is new.

The suites that depend on chance or timing (sound, day_night, winter, save, combat) were also repeated three times on both versions.

Measured by the winter suite, at the normal setting:

| Clear night, standing still outside | Minutes until shivering |
| --- | --- |
| No winter clothes | 3.3 |
| Leather jacket | 4.4 |
| Deel and fur hat | 17.5 |

Performance on the test machine (desktop CPU, no graphics card), script and physics per frame: 200 zombies calm 1.7 ms, all alerted 2.4 ms, as in
Phase 2. A frame needs 86 to 228 draw calls. A snowstorm adds up to eight screen-sized transparent layers, which is what a weak phone would feel first.

Exports:

- **Windows** and **Android** packages build, and the Android signature verifies. They have **not been run on Windows or on a phone**.
- The game data of both was run in Godot's Linux release build: start, walk with real key events, close the window,
  start again, continue. Place, world, bag, time and weather were kept.
- **Frame rate on real graphics hardware is unknown,** and **the sounds have not been judged by ear.**

## 2026-12-28 · Phase 2: a survival sandbox

Version 0.2.0. Built on Phase 1 in this order, each step tested before the next: items and inventory, looting, combat, saving.
The movement, camera, input, navigation and art pipeline were kept. The reasons behind the new parts are in [ARCHITECTURE.md](ARCHITECTURE.md).

### Decisions

- **Loot is rolled on first opening** from the world seed and the container's ID, instead of filling 23 containers at the start.
- **Hunger and thirst came with the inventory,** because food and drink would have had no purpose without them.
- **Attack and shove are separate.** With empty hands the attack button still shoves, as in Phase 1.
- **Zombies break doors only if they saw you.** A noise behind a door is not enough. Otherwise no door would last.
- **Death does not delete the save.** Losing hours to a bug in a prototype would be worse than the lost tension.
- **Session rebuilt in place** instead of `reload_current_scene()`. Loading needed it, and restarting could be tested for the first time.
- **9 zombies instead of 5** at the normal setting, because they can now be fought and searched.

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| A test overwrote `save_file.gd` | A static function called `get_path()`: every script already has a method of that name, and from outside that one wins and returns the path of the source file | Renamed; the test helper refuses to write outside the test folder |
| A zombie sometimes gave up the moment it was hit | The attack told it where the player was, but not that it had just seen them | `alert()` resets the time since the last sighting |
| A pile of items that was picked up kept its panel open | A freed object equals `null` in GDScript | A flag remembers that a container was open |
| A test suite could hang the whole run | A suite that does not compile never quits | The runner stops with an error, and every suite has a time limit |
| Shop shelf nobody could reach | It stood behind the counter | Counter moved. A test now walks to every container |
| A zombie would have started inside an outhouse | Coordinates chosen by eye | A test checks that every spawn point is walkable |

### Testing

`tests/run.sh`: 9735 checks in 14 suites, all passing, no engine errors or warnings. Run on 4.8 and 4.7.2.

All Phase 1 tests still run unchanged, with one exception: `test_inventory_button_is_honest_about_being_unfinished`
checked that the inventory button was disabled. It is now `test_inventory_button_opens_the_inventory`.

| New suite | Covers |
| --- | --- |
| items | every item file, icons, translations, published IDs |
| inventory | places, turning, stacking, weight, equipment, 3000 random operations without losing an item |
| inventory_screen | mouse and finger drag, buttons, using items, layout on 5 screen shapes |
| loot | tables, seeds, every container reachable and usable, dropping and picking up |
| combat | formulas, reach in 8 directions, arc, wear and breaking, death and corpses, doors from both sides |
| save | file damage, crashes while saving, versions, IDs, the whole session, menu, autosave, death |

The suites that involve chance (combat, save, session, zombie) were also repeated six times.

Exports:

- **Windows** and **Android** packages build. They have **not been run on Windows or on a phone**.
- The game data of both was run in Godot's Linux release build: start, walk with real key events, close the window,
  start again, continue. Place, world and bag were the same.
- **Frame rate on real graphics hardware is still unknown.**

## 2026-12-28 · Phase 1 prototype

Built from an empty repository on Godot 4.8. See [ARCHITECTURE.md](ARCHITECTURE.md) for the reasons behind the design.

### Decisions

- **Compatibility renderer (OpenGL).** 2D only, works on old PCs and cheap phones.
- **Metres for gameplay numbers.** Speeds can be compared with real life: walk 1.7 m/s, run 3.7, walker chase 1.35.
- **Generated art.** Consistent, original and quick to replace, instead of coloured boxes or borrowed sprites.
- **Own joystick** instead of the native one, which cannot convert to ground directions.
- **No plugins.** The only third-party file is the Tiny5 font (OFL).

### Problems worth remembering

| Problem | Cause | Fix |
| --- | --- | --- |
| Rooms unreachable for zombies | Navigation baking reads tile collision even when a layer has it switched off, so the upper storeys blocked the ground floor | Tileset without physics for those layers |
| 194 ms freeze when 200 zombies hear one noise | All asked for a path in the same frame | Shared queue, 6 paths per frame |
| Walking along walls was 11% slower | Default safe margin of 0.08 px | 0.01 px |
| Every tap on a phone shoved | Godot emulates mouse clicks from touches | Emulated clicks ignored |
| Errors on the first import of a fresh clone | The project-wide theme loaded before its font was imported | Theme set on the UI scenes instead |

### Testing

`tests/run.sh`: 1921 checks in 8 suites, all passing, no engine errors or warnings. Run on 4.8 and 4.7.2.

| Suite | Covers |
| --- | --- |
| project | every script and scene loads, input map, translations, resource links |
| iso | projection, facing |
| player | speed in 8 directions, sliding, stamina, animation matches direction |
| camera | follow, bounds, zoom at several resolutions |
| zombie | every state, sight, walls, hearing, every room reachable |
| touch | 8 screen shapes, notches, several fingers at once, pinch |
| session | doors, buildings, damage, death, restart, pause |
| performance | 200 zombies: about 2 ms of script and physics time per frame on a desktop CPU |

Also checked by hand: screenshots at 16:9, 20:9 and 4:3.

Exports:

- **Windows:** the .exe builds. It has **not been run on Windows**. The same game data was run in
  Godot's Linux release build without errors.
- **Android:** the .apk builds, its signature verifies, and it is set up for landscape and for 32- and
  64-bit ARM. It has **not been run on a device**. Its game data was run the same way with touch controls on.
- **Frame rate on real graphics hardware is unknown.** The test machine has no GPU.
