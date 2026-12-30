# Loot and resources: audit for 0.7.6

**The report:** nearly everything can be looted before day 3. After that there is almost nothing left to find, and there are still not enough resources.

**The answer in short:** the report is right. It is not one bug but several rules that add up. Loot is not depleted globally, and no container empties another. Whoever is quick has searched every place by the evening of day 2. What was meant to come back came too late, came back to only part of the places, and was often nothing.

## How it was measured

- The tables, the places and the containers were read, and then counted: 171 containers, of which 11 are at home, 103 on the ground floors and in the streets, and 57 on the upper floors of the block. That leaves 160 to be searched.
- A simulated player lived seven days in the real game world, in 8 worlds each, in four ways:
  - *rushes*: is out all day from the first morning
  - *steady*: some hours every day
  - *careful*: short ways, takes much time
  - *late*: hardly leaves the house on the first two days
- He walks to the nearest closed place, takes what is useful, carries it home, eats, heats, treats wounds, repairs after the nights and builds what he can pay for.
- **What this is not:** he meets no zombies, never dies and does not get lost. The numbers show what the settlement has to offer, not how it feels to play.

**One mistake of my own, corrected.** In the first measurement the simulated player took only one plank at a time, because a plank is also a weapon to the game. That made planks look far scarcer than they are. All numbers below were measured again after that, for 0.7.5 as well.

## What was found in 0.7.5

| | Question | Answer |
| --- | --- | --- |
| – | Is loot depleted globally? | No. Every container has its own contents, decided by the world seed, its ID and its place |
| – | Does one container empty another? | No. There is a test for it now |
| – | Does saving or loading lose or reset anything? | No. There is a test for it now, on all floors |
| 1 | Is loot generated only once? | In effect yes, for the first four days. An emptied place stayed empty for three whole days, and then had a chance of 28 % per dawn. Whoever was quick found **nothing at all on days 3 and 4** |
| 2 | Are containers wrongly marked as looted for ever? | Yes. **All 57 places on the upper floors** were left out, because those floors do not exist while he is not on them |
| 3 | | Yes. **Whatever still held one unwanted thing** counted as not empty and was never filled again: 28 of 160 places after a week |
| 4 | | Yes. The distance kept from the player was that of the zombies, 26 m. He sleeps at home, so **22 of the 98 places on the ground** could hardly ever be filled |
| 5 | Do bugs lower the availability? | Yes. In a plundered or refilled place there were fewer finds, *and* the chance of finding nothing was raised by the same factor. About half of the refilled places were empty: one searched again for nothing |
| 6 | | Yes. "One or two planks" always gave one. Planks do not stack, and the second was dropped silently. The same for bottles, coal and frozen dumplings |
| 7 | Do the requirements match the loot? | For food, firewood, nails, felt and medicine yes. **For planks no:** everything there is to build takes 18, the repairs of a week about 11. In a week he found 9 to 12, and had none left on any evening |
| 8 | Does every building have its character? | Mostly. But 21 % of the warehouse was food and drink, and the garages had few tools |

So "there are not enough resources" was above all a matter of planks, and "there is nothing left" was causes 1 to 5 together.

## What was changed

| Cause | Change | Where |
| --- | --- | --- |
| 1 | A cleared place can be worth a look again after one whole day. **At most 14 places in one night**, and at most a quarter of the cleared ones | `world/renewal.gd` |
| | **It comes to an end:** at most three times per place, with 55 %, 41 % and 31 % of what was there at first. Whoever takes everything every day has seen the last of it after about a month | `world/renewal.gd` |
| | What others leave is rarely food (a weight of 0.4), rarely anything good, and little of each | `loot/loot_odds.gd`, `loot/loot_table.gd` |
| 2 | Upper floors are included, by what is known about them. Never the floor he is on | `world/renewal.gd`, `world/storeys/storeys.gd` |
| 3 | Up to two things left behind no longer block a place. **They stay in it.** Whoever keeps three or more things somewhere is left alone | `loot/loot_container.gd` |
| 4 | Its own distance of 12 m, and never anything he can see | `world/renewal.gd` |
| 5 | Fewer finds no longer mean a larger chance of none. A refilled place always holds something. To keep the first supply as it was, plundered places hold less (0.3 instead of 0.4) | `loot/loot_table.gd`, `loot/loot_place.gd` |
| 6 | As many stacks as it takes | `loot/loot_table.gd` |
| 7 | More planks where timber is kept: warehouse, sheds, yards, crates. No cost was changed | `data/loot/` (5 tables) |
| 8 | Warehouse: half the food, for it felt, tape, hammers and pipes. Garages: less food, for it hammers and crowbars | `data/loot/warehouse_goods.tres`, `garage_shelf.tres` |
| – | He says so when somebody has been in a place he had searched. Three lines, in both languages, through the thoughts he already has | `main/hero_teller.gd` |

**Not changed:** the inventory, the items, the costs, the number of containers, the locked doors, home, what belongs to the story, and everything that comes from the air, the trees and the snares.

## Before and after

Places that are closed and hold something, on the morning of each day, on average over 8 worlds:

| Player | | Day 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| rushes | 0.7.5 | 99 | 44 | **0** | **0** | 8 | 6 | 4 |
| | 0.7.6 | 105 | 48 | **14** | **14** | 14 | 14 | 14 |
| steady | 0.7.5 | 99 | 78 | 60 | 42 | 25 | 11 | 5 |
| | 0.7.6 | 105 | 82 | 70 | 61 | 52 | 40 | 31 |
| careful | 0.7.5 | 99 | 88 | 73 | 66 | 60 | 54 | 51 |
| | 0.7.6 | 105 | 93 | 82 | 81 | 78 | 76 | 72 |
| late | 0.7.5 | 99 | 95 | 83 | 66 | 48 | 32 | 12 |
| | 0.7.6 | 105 | 101 | 90 | 79 | 65 | 54 | 36 |

Share of all places searched, in the evening:

| Player | | Day 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| rushes | 0.7.5 | 53 % | 100 % | 100 % | 100 % | 100 % | 100 % | 100 % |
| | 0.7.6 | 53 % | 100 % | 100 % | 100 % | 100 % | 100 % | 100 % |
| steady | 0.7.5 | 23 % | 38 % | 54 % | 76 % | 91 % | 100 % | 100 % |
| | 0.7.6 | 23 % | 38 % | 51 % | 63 % | 73 % | 82 % | 89 % |
| careful | 0.7.5 | 12 % | 28 % | 34 % | 42 % | 48 % | 50 % | 53 % |
| | 0.7.6 | 12 % | 27 % | 32 % | 36 % | 39 % | 43 % | 45 % |
| late | 0.7.5 | 5 % | 17 % | 34 % | 50 % | 70 % | 89 % | 99 % |
| | 0.7.6 | 5 % | 17 % | 31 % | 46 % | 60 % | 77 % | 89 % |

One can still search the whole settlement in two days if one does nothing else. That was left as it is on purpose: it is a decision with a price, since the days after that yield little.

The week as a whole:

| Player | | Planks found | Works finished | Planks lacking on day 7 (of 4) | Food in stock on day 7 | Food brought home on days 3 to 7 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| rushes | 0.7.5 | 11.8 | 15.8 | 3.9 | 20.1 days | 1.0 days |
| | 0.7.6 | 18.1 | 17.6 | 2.4 | 19.6 days | 2.3 days |
| steady | 0.7.5 | 11.5 | 15.6 | 3.4 | 18.5 days | 10.5 days |
| | 0.7.6 | 19.0 | 16.8 | 1.1 | 16.5 days | 8.9 days |
| careful | 0.7.5 | 9.1 | 11.8 | 2.8 | 8.5 days | 4.3 days |
| | 0.7.6 | 11.8 | 10.8 | 2.1 | 7.4 days | 3.9 days |
| late | 0.7.5 | 11.0 | 15.0 | 3.4 | 18.0 days | 13.0 days |
| | 0.7.6 | 16.8 | 16.1 | 1.4 | 14.8 days | 11.0 days |

- **Scarcity is still there.** Food in stock is a little *less* than before for everybody. Food that comes back feeds the two of them for half a day per day. Planks are still short after a horde.
- **Nobody starves** in the week, in any of the four ways. Those who stay in on the first two days lack a little firewood (13 % on day 2) and medicine (9 %), the same as before. That is their price for staying in.
- **The careful one finished one work less** (10.8 instead of 11.8) although he found more planks. He always goes to the nearest closed place, and near by those are now more often places others have been to, which hold little. Going further is worth more, and that is as it should be.
- Stock is counted as cooked food. Eaten raw it lasts about half as long.

What the first supply is worth hardly changed: food for 8.2 days (8.2), cooked 17.1 (17.7), medicine 9.5 (9.8), weapons 11.5 (10.9), planks 16 (12); in brackets 0.7.5.

What the finds in each kind of building are:

| | Food and drink | Material | Tools | Medicine | Fuel | Household and other |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Flats | 35 % | 9 % | 7 % | 10 % | 8 % | 30 % |
| Gers | 42 % | 5 % | 10 % | 2 % | 21 % | 19 % |
| Shop | 70 % | 4 % | 4 % | 9 % | 0 % | 13 % |
| Clinic | 10 % | 0 % | 2 % | 57 % | 0 % | 31 % (mostly rags) |
| Warehouse | **12 %** (was 21) | **63 %** (55) | 8 % (7) | 0 % | 8 % | 9 % |
| Garages | **7 %** (was 10) | 29 % (30) | **10 %** (8) | 1 % | 44 % (the coal bins) | 10 % |

## Old saves

- They load as before. What was open is open, with what was in it. What 0.7.5 had filled again is still closed.
- New in a save is one optional word, `fresh`, for a place that others have been in since. The version of the format is the same.
- What he has not opened yet holds something else than in 0.7.5, since the tables have changed. Nothing he has seen or owns is touched.

## What makes sure of it

`tests/suites/test_economy.gd` (new) lives through the week on every test run, as somebody who rushes, somebody steady and somebody careful, and prints the table. It checks that there is a reason to go out every day, that nobody can live on what comes back, that no place empties another, and that saving and loading in the middle of the week change nothing. `test_renewal.gd` checks the rules: a day of rest, not more than so many a night, less every time and then an end, what he left stays, nothing near him, the upper floors.

## Still open

- **Only a person can say whether it feels right.** Walking, fighting and getting lost cost time that the simulation does not have.
- Rushing is still possible. If two days should not be enough for the whole settlement, the place to change is the time a search takes (0.6 to 1.4 seconds), not the loot.
- Food is plentiful for whoever cooks. It was left as it is, because the report was about too little, not too much.
