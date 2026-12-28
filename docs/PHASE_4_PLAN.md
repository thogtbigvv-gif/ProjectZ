# Phase 4 plan: dense district, deeper survival

Goal: the same 40x40 tiles, but every place has a reason to go there and every trip costs something.
Nothing is rebuilt. Each stage ends with tests, a save check, updated docs and a commit.

## What exists, what is missing

| Area | Exists (0.3) | Missing |
| --- | --- | --- |
| Places | Block with 2 flats, shop, 4 gers, 3 yards | Bathrooms, storage; all gers alike; vehicles, dumpsters and outhouses do nothing; the north-east is empty |
| Loot | One table per kind of container, seeded per container | Loot by room and place, rarity, looted and untouched places |
| Zombies | Sight, hearing, chase, search, door bashing, slow thinking when far | All identical; search is a random poke; no groups; they never leave their spot |
| Combat | Reach, arc, wear, stagger, noise, doors | Readable hits, knock-downs, buffered input, cost of swinging tired, warning before a weapon breaks |
| Survival | Hunger, thirst, cold, stamina, load | Fatigue; load and exertion hardly matter; water runs out for good |
| Rest | - | Sleeping and waiting |
| Environment | Containers, doors, windows, stoves | Locked doors, breaking up furniture, melting snow |

## Risks and how they are handled

- **IDs come from the kind of thing and its place.** Nothing published moves. New things are only added.
  `tests/data/entity_ids.txt` keeps checking that. New ger scenes keep the old ID prefix.
- **Room temperatures are saved by index.** New rooms go to the end of the list and cut into older ones.
- **Loot is decided at first opening.** Opened containers are in the save and stay as they are. Containers nobody
  has opened in an old game follow the new tables. This is the one visible change to old games.
- **New saved data** (tiredness, broken furniture, locks): save format 3 with a tested step from 2. Fixtures of
  versions 1 and 2 must keep loading.
- **Sleeping must not skip danger.** It uses up food, water, warmth and fuel, and existing zombies may find the sleeper.
- **More props cost frames.** Draw calls and 200 zombies are measured before and after.
- **Touch:** no new permanent buttons. Everything new uses attack, interact, or a panel with large buttons.

## Stages

1. **Loot and scarcity.** Rarity as a property of the item. Loot by place: a container can name its own table and how
   much of it was already taken. A test adds up what the whole district holds.
2. **District.** Bathrooms and storage in the block, four different gers, a garage, a kiosk, a bus stop, searchable vehicles
   and rubbish, metal and broken fences as shortcuts, deep snow that slows, locked doors, notes to read.
3. **Zombies.** Differences from a stable seed, search along the last seen direction, calling others, drifting to new
   areas, cheaper when far away. No new type.
4. **Combat.** Balance that gives way to blows, knock-downs, buffered input, slower blows when tired, hit feedback, wear warnings.
5. **Survival.** Fatigue, load and exertion, wounds, empty bottles, melting snow on a stove.
6. **Rest.** Sleep in beds, wait in shelter; safety check, interruptions, everything goes on meanwhile.
7. **Environment.** Breaking up furniture for wood. No crafting system.
8. **Release 0.4.0.** Balance run, both engine versions, performance, builds, documents.
