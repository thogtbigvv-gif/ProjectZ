# The house in 0.10.0: audit and plan

"The family house is the heart of LAST DAWN." The brief asks for a deeper house and for knowledge
that is earned by reading, on top of what there is. This file says what there was before a line of
code was changed, what was missing, and what 0.10.0 does about it. What was really built, and how it
was tested, stands at the end.

## 1. What there was (0.9.0)

The brief names nine upgrades. There were 18 with 47 steps, all data in `data/home/upgrades/`,
shown by `ui/home/work_panel.gd`, run by `home/home.gd`, `home/work.gd`.

| Upgrade | Step | Costs | Effects | Book |
|---|---|---|---|---|
| Door | 1/3 | wooden_plank×2 sheet_metal×2 nails×1 | door 1.5 hidden 0.15 calm 4.0 | – |
| Plated door | 2/3 | sheet_metal×2 lock×1 steel_pipe×1 nails×1 | door 2.5 hidden 0.15 calm 6.0 | – |
| Steel door | 3/3 | sheet_metal×4 lock×1 steel_pipe×2 nails×2 | door 4.0 hidden 0.2 calm 8.0 | book_smith |
| Shutters | 1/3 | wooden_plank×4 nails×2 | calm 3.0 | – |
| Ironbound shutters | 2/3 | wooden_plank×4 lock×2 sheet_metal×1 nails×2 | boards 1.0 calm 5.0 | – |
| Steel shutters | 3/3 | sheet_metal×4 nails×2 steel_pipe×1 | boards 2.5 calm 7.0 | book_smith |
| Felt insulation | 1/3 | felt×4 nails×1 | warmth 0.4 | – |
| Felt rugs | 2/3 | felt×4 rag×2 nails×1 | warmth 0.7 | – |
| Carved panelling and parquet | 3/3 | wooden_plank×6 felt×2 nails×3 | warmth 0.9 joy 2.0 | book_carpentry |
| Stove repair | 1/4 | sheet_metal×2 duct_tape×1 | + stove type | – |
| Brick wall behind the stove | 2/4 | bricks×6 sheet_metal×1 rag×1 | warmth 0.1 kitchen 0.15 + stove type | – |
| Tiled stove | 3/4 | sheet_metal×3 bricks×2 wire×2 duct_tape×1 | warmth 0.2 kitchen 0.3 + stove type | book_stoves |
| Copper boiler and radiators | 4/4 | copper_pipe×3 sheet_metal×4 wire×1 duct_tape×2 | warmth 0.3 calm 2.0 kitchen 0.45 water 1.0 + stove type | book_stoves |
| Beds | 1/3 | felt×2 rag×4 | bedding 5.0 | – |
| Nomin’s corner | 2/3 | felt×1 rag×4 wire×1 | bedding 8.0 calm 3.0 | – |
| Carved beds | 3/3 | wooden_plank×4 hare_pelt×2 nails×2 | bedding 11.0 calm 4.0 joy 2.0 | book_carpentry |
| Mended roof | 1/3 | sheet_metal×3 nails×2 duct_tape×1 | warmth 0.15 | – |
| Clad walls | 2/3 | wooden_plank×6 nails×3 felt×1 | warmth 0.35 | – |
| Blue roof and painted walls | 3/3 | sheet_metal×3 wooden_plank×4 nails×2 rag×3 | warmth 0.45 joy 3.0 | book_patterns |
| Higher fence | 1/3 | wooden_plank×4 wire×2 nails×1 | hidden 0.2 calm 3.0 | – |
| Iron fence | 2/3 | sheet_metal×5 steel_pipe×2 nails×2 | hidden 0.35 calm 5.0 | book_smith |
| Fortified yard | 3/3 | wire×5 sheet_metal×2 steel_pipe×3 rag×4 | hidden 0.45 calm 7.0 | book_smith |
| Lookout | 1/2 | wooden_plank×8 nails×3 camel_bell×1 | calm 3.0 watch 10.0 | – |
| Armoured lookout | 2/2 | sheet_metal×4 wooden_plank×3 nails×2 rag×4 | calm 5.0 watch 20.0 | book_smith |
| Curtains and a cloth | 1/3 | rag×4 felt×1 | joy 6.0 dim 0.35 | – |
| Paper flags | 2/3 | wooden_plank×2 nails×1 wire×1 | joy 10.0 dim 0.35 calm 2.0 | – |
| Carpet, cloth flowers and the horse-head fiddle | 3/3 | felt×2 rag×6 wooden_plank×2 | joy 13.0 dim 0.45 calm 3.0 | book_patterns |
| Electric light | 1/3 | car_battery×1 light_bulb×2 wire×3 duct_tape×1 | joy 3.0 calm 2.0 | book_electric |
| Solar panels | 2/3 | solar_panel×2 wire×4 battery×2 steel_pipe×1 | joy 5.0 calm 4.0 warmth 0.1 current 1.0 | book_electric |
| Live wire | 3/3 | solar_panel×2 car_battery×1 wire×5 steel_pipe×1 | joy 5.0 calm 6.0 warmth 0.1 current 1.0 | book_electric |
| Chest | 1/2 | wooden_plank×4 nails×1 | none as a number, see below | – |
| Wood rack | 2/2 | wooden_plank×2 nails×1 | none as a number, see below | – |
| Nail boards | 1/2 | wooden_plank×1 nails×2 | none as a number, see below | – |
| Bottle line | 1/1 | empty_bottle×3 rag×1 | calm 2.0 | – |
| Snares | 1/5 | wire×1 firewood×1 | none as a number, see below | – |
| Proper workbench | 1/2 | wooden_plank×4 nails×2 sheet_metal×1 | quality 0.12 | – |
| Master’s bench | 2/2 | light_bulb×1 steel_pipe×1 sheet_metal×2 nails×2 | quality 0.2 | book_smith |
| Drying rack | 1/1 | wooden_plank×2 wire×2 | none as a number, see below | – |
| Onions in jars | 1/1 | empty_bottle×3 onion×1 | none as a number, see below | – |
| Stakes | 1/3 | firewood×4 wire×1 | none as a number, see below | – |
| Stakes at the back gate | 2/3 | steel_pipe×4 wire×2 | calm 2.0 | book_smith |

"None as a number": the chest and the wood rack are containers, nail boards, snares, stakes, rack and
jars are things in the world with rules of their own (`Trap`, snares, `Ripener`).

**How they look.** Every step could already be seen: props (`UpgradePart`), walls and floors
(`UpgradeTiles`), the roof (`UpgradeRoof`, `UpgradeOnRoof`), iron on doors and boards on windows. The
panel shows a ghost before, and the part rises when it is built. A test demands it for every step.

**Who keeps the numbers.** `Home.get_value(effect)` adds up all steps; climate, doors, windows, beds,
exposure, Nomin and cooking ask there. Saved: `levels`, electricity, draught, makeshift works.

**Books.** Nine. Five open house steps and lie at a certain place in every world (carpentry, electric,
patterns, smith, stoves). Four only give points in a skill (first aid, hunter, mountains, wrestler).

**Skills.** Six with five levels, by deeds and books. Craft makes work quicker and things better;
recipes ask for a level, steps of the house never did.

**Chapter 2.** The door is snowed in for six days. Cooking, mending, making, sweeping the flue, two
makeshift works, sleeping, waiting, time with Nomin and the events of the long night.

## 2. What was incomplete or not connected

1. **Outdoor work from inside.** With the door snowed in the panel still built fences, stakes, a
   lookout and a new roof. Readiness named them as missing when nobody could do anything about it.
2. **Reading cost nothing.** 14 seconds of real time, no time of the day, all or nothing, and it said
   little about what had been learned.
3. **First aid, hunter, mountains and wrestler opened nothing.** There was no book about food at all.
4. **Recipes could not ask for a book**, only for a skill and an upgrade.
5. **Shutters kept no warmth**, whatever they were made of.
6. **Beds did not help one to rest**, only to stay warm.
7. **The passage between kitchen and living room** was always open to the cold, and nothing could be
   done about it.
8. **Water** was as much as there were bottles.
9. **Food storage** was a chest that keeps mice away; the kitchen had no step of its own; **medicine**
   had no place; **tools** wore out at the same rate at the finest bench.
10. **Chapter 2 had no production.** What ran out was gone, although firewood and rags lay in heaps.
11. **The list** was flat, 18 entries in order of urgency, and did not say how long a work takes.

Not changed, because it exists and works: roof insulation (`shell`), floor insulation (felt rugs and
parquet are steps of `insulation`), heat distribution (radiators, stove 4), fuel storage (stove 1,
chest 2), electric light (`power`), nail boards, bottle line, snares, stakes, fence, lookout.

## 3. The plan

**Reading.** A book has chapters. One is an hour of the day: he sits down, the clock runs, he gets
hungry and can be disturbed, and where he stopped is remembered. It needs light. Each chapter gives
its share of the skill points and says what it was about and what he can do now. Everything that needs
knowledge names book and chapter, so that the first evening with a book already opens something.
A page "Knowledge" beside the skills lists the books: what is read, what each chapter opens, where
to look for those he has not found.

**Two new books.** "Houses That Stay Warm" in the corner shop, and mother's kitchen notebook, which
lies in the kitchen from the first day, so that everybody meets reading early. First aid now lies for
certain in the clinic and opens the medicine corner.

**Skill.** The finest steps ask for a level in craft as well. Books and building give it.

**New and deeper upgrades, all indoors.**

| Upgrade | Steps | What for |
|---|---|---|
| Shutters | as before | now keep the warmth in |
| Beds | as before | now one is rested sooner |
| Inner doors | felt curtains; padded doors | rooms separated, the cold of the entrance stays there |
| Water | barrel; copper tank with a tap | snow melts by itself, water without bottles and without firewood |
| Kitchen and larder | hooks and boards; jars; masonry worktop | portions, mice, room |
| Medicine corner | cabinet; sickbed | medicine works better, fever goes sooner |
| Workbench | third step: grindstone | tools last, mending goes further |

**Chapter 2.** What lies outside is marked "after the thaw". Firewood can be split into planks, rags
quilted into felt, wire cut into nails, old cloth boiled into bandages, each after reading, at a loss,
never endless. New dishes stretch what there is. Plans of the day name reading and the flue.

**Panel.** Groups instead of one list, each with how much of it is built, and a row of pictures to see
only one of them. Beside it: what it does, what it needs (knowledge, skill, material), how long it takes.

## 4. What was built

**57 steps of 22 upgrades** in six groups, 14 of which lie entirely indoors and can go on with the door snowed in.

| New | Costs | Needs | Brings |
|---|---|---|---|
| Felt curtains | 6 rags, firewood, wire | – | 45 % of the draught between the rooms stays out |
| Quilted doors | 2 sheets, 4 rags, 3 firewood, nails | Houses That Stay Warm 1 | 80 %, Nomin sleeps behind a door |
| Water barrel | 4 firewood, 3 wire, rag | – | 8 bottles; snow melts while the kitchen is warm, and freezes with the house |
| Copper tank | 2 pipes, 3 bricks, 3 sheets, wire | Stoves 2, craft 1 | 16 bottles, twice as fast |
| Kitchen rail | 2 firewood, 3 wire | – | an extra portion out of 15 % of the pots |
| Jar shelves | 4 firewood, 3 rags, nails, wire | mother's notebook 1 | 30 %, 20 pockets, the mice stay hungry |
| Brick cooking place | 4 bricks, 4 firewood, 2 sheets, nails | Houses 2, craft 1 | 50 %, a little warmth |
| Medicine chest | 3 firewood, nails, 2 rags, lock | – | medicine does a quarter more at home, 16 pockets |
| Sickbed corner | 5 rags, 3 firewood, sheet | Until the Doctor Comes 2 | 60 % more, colds pass sooner |
| Parts cabinet (bench 3) | 2 sheets, 2 bricks, 3 wire, 3 firewood, nails | Iron and Fire 3, craft 2 | what he makes lasts longest, tools wear half as fast, 15 pockets |

**Deepened:** shutters keep warmth (+0.1, 0.2, 0.3), beds give more rest (+10, 20, 35 %), electric light
makes reading a quarter faster. The dearest steps ask for craft 1 or 2 as well as for a book.

**Reading.** 11 books, 31 chapters; 22 of them open something of the house or a recipe. A chapter is an hour,
read in a chair, on a bed or where he stands, by daylight, a lamp or a fire. He can be disturbed, stop and go on.
If Nomin is with him she listens: trust, joy, less fear. In old saves a book that was read counts as read to the end, and
mother's notebook turns up in the kitchen.

**Made indoors, each at a loss:** planks out of firewood, felt out of rags, nails out of wire, bandages out
of rags and water. Dishes: sea buckthorn tea, bantan, the big pot.

**Chapter 2.** Outdoor works say "after the thaw" and count neither as a plan nor as something missing. New: two
scenes (mother's notebook, teaching Nomin to read), three remarks, and plans to read and to fill the barrel.

**Panel.** Six groups with what is built of each, a row of pictures to see only one. Within a group: what can be
done, what lacks material, what lacks knowledge, what lies outside, what is done. Beside it what it does, brings,
how long it takes, what it needs and where that might be. The page "Knowledge" lists the books.

**Left as it is, on purpose:** hunter, mountains and wrestler teach only their skill. No free placement of walls or
rooms. Food does not rot anywhere in the game, so "preservation" means jars, dried meat and no mice.

## 5. How it was tested

`test_knowledge.gd` covers all of the above; `test_house`, `test_home`, `test_crafting`, `test_save` and others were
extended. The winters of four players (`test_shut_in`) and the weeks of looting (`test_economy`) hold with the new
costs. Numbers of the last full run are in [DEVLOG.md](DEVLOG.md).
