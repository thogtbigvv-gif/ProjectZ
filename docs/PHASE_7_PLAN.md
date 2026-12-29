# Scavenging and zombie population (0.6.6 → 0.7.0)

What the code did before, what was measured, and what was decided. Only two systems are touched: what is found, and
who is out there.

## What was there

| System | Where | Kept |
| --- | --- | --- |
| Contents of a container: rolled at the first opening from the world seed and the container's ID | `loot/loot_container.gd` | yes |
| Tables per kind of container, some per place (`data/loot/`), a rarity on every item, `certain` finds for what the story needs | `loot/loot_table.gd`, `items/item_definition.gd` | yes, extended |
| How much others have left (`stock`), a fixed number per container in the blueprint | `tools/bake/blueprints.gd` | yes, as the base |
| Zombies: one per spawn point, once, at the start of a game | `main/main.gd`, `world/spawn_point.gd` | yes |
| Wandering, groups, visits to the house: moves those who are there | `zombie_roam_state.gd`, `home/home_watch.gd`, `game/shelter.gd` | yes |
| Saves: opened containers, living zombies, corpses, by ID | `save/session_state.gd` | yes, format 3 stays |

## What was measured in 0.6.6

200 worlds, every container outside the family's house opened (`Tenth` = the poorest and the richest tenth of worlds):

| Finding | Number |
| --- | --- |
| A building holds about the same in every world | the block 26 stacks (tenths 22 and 31), the shop 13 (9 and 17), the garages 17 (14 and 20) |
| The same lasting thing twice or more in one building | the block in 60 % of worlds, outdoors 50 %, garages 18 % |
| The same thing drawn twice for one container | 3 % |
| No medical place | the only medical cabinets hang in a flat and behind the shop; most bandages lie in cars and drawers |
| No warehouse | building materials come from sheds, vans and two garages |
| Killed zombies stay away for ever | after the last of 11 every night is safe (a known gap in the ROADMAP) |
| A zombie sent to the house could be set down 9 to 14 m from it, in view of somebody standing in the yard | `Shelter.lead_to()` |

## Decisions: loot

1. **Places.** Containers belong to a place (`LootPlace`): a flat, a ger, the sales floor, the rooms behind it, the clinic,
   the warehouse, the street. The kind of place (`data/places/*.tres`) says what may have become of it. The world seed
   decides which: untouched, searched or plundered. So the same flat is rich in one world and bare in the next.
2. **Two new places**, because the settlement had none of their kind: a **clinic** by the street and a **warehouse** at the
   end of the driveway. Both are made of the wall tiles and furniture that exist; only the two signs are new. What is
   behind a lock or boards is never plundered, so the trouble pays.
3. **Rarity** stays with the item: common, uncommon, rare, and the few exceptional ones above that. New is what it means:
   whoever came first took the best, so the rarer a thing, the less of it is left in a plundered place and the more in an
   untouched one. Rare finds are in good condition.
4. **No repeats.** A container never draws the same line twice (firewood in a woodpile may). Within a place every
   further one of the same thing is less likely, and there is a limit for lasting and for rare things.
5. **Totals stay.** The clinic and the warehouse take over what drawers and cars had too much of. The limits in
   `test_loot.gd` (days of food and water, medicine, weapons) stay as they are.
6. Loot does **not** come back. It is what makes one go further out.

## Decisions: zombies

1. One node, `Population`, looks around every quarter of a game hour. It knows how many there should be, who fell where
   and when, and lets newcomers in one at a time. It creates nobody that `Main.spawn_zombie()` could not.
2. **How many**: those of the start, growing slowly by the day, never beyond `SandboxSettings.zombie_maximum` (saved with
   the game).
3. **When**: each missing one takes days to be replaced on average, with a pause between two arrivals, and nobody comes
   during a hunt.
4. **Where**: at marked places in the blueprint: the ends of the roads and the forest, streets and yards, and
   buildings that stand open. Those from the edge walk in. A building with its doors shut stays empty.
5. **Never** near the player, on the screen or in their line of sight, in the house, its yard or around it, in a crowd,
   or where somebody fell not long ago.
6. Bodies are covered by the snow after some days, out of sight, unless somebody left things in them. Otherwise
   there would be more of them in every save.
7. The visitors of the house and those who roam while one sleeps follow the same rules about where nobody may
   turn up.

## Not part of this

New kinds of zombies, hordes, new items, new screens, loot that comes back, sounds, story.

## What came of it

The same 200 worlds in 0.7.0:

| | 0.6.6 | 0.7.0 |
| --- | --- | --- |
| Finds in the block, poorest to richest tenth | 22 to 31 | 15 to 37 |
| Finds in the shop | 9 to 17 | 8 to 20 |
| Finds in the garages | 14 to 20 | 14 to 26 |
| Clinic, warehouse | – | 2 to 11, 14 to 28 |
| The same thing twice in one container | 2.9 % | 0.9 % (firewood and what the story needs) |
| Containers with nothing in them | 31 % | 38 % |
| Rare and exceptional things in a world | 5 | 8 |
| Food outside the house, for one person | 4.8 days | 5.3 days |
| Water outside the house | 2.0 days | 2.3 days |
| Most bandages | block and shop | clinic |
| Most planks outside the house | woodpiles | warehouse |

How many zombies there are, every third day for 30 days, with the normal settings (12 at the start):

| The player | Day 3 | 6 | 9 | 12 | 15 | 18 | 21 | 24 | 27 | 30 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| never fights | 12 | 13 | 15 | 15 | 15 | 16 | 17 | 17 | 18 | 18 |
| kills one a day | 11 | 10 | 12 | 13 | 13 | 13 | 12 | 12 | 13 | 11 |
| kills three a day | 6 | 3 | 3 | 2 | 0 | 4 | 4 | 3 | 4 | 4 |
| kills eight a day | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

After all of them have been killed on one day, 1 or 2 are back a day later, 4 after three days, 9 after five and 12 after eight.
