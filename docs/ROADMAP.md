# Roadmap

Everything under "done" is covered by the automated tests unless noted.

## Phase 1: done

- **World:** 40x40 tile district with a five-storey block (ground floor open), a shop, a fenced ger yard,
  a street and vehicles. Buildings open up when you enter or walk behind them.
- **Player:** 8 directions, walking and running at the same speed every way, stamina, health, shove,
  footstep noise, interaction prompt.
- **Zombie:** idle, roam, detect by sight and sound, chase around obstacles, attack, search the last
  known place, give up. Can be shoved away.
- **Camera, PC and touch controls,** notch-safe layout, pause, death.
- **English and Mongolian** interface.
- Export presets for Windows and Android.

## Phase 2: done

- **Inventory:** grid with turning, stacking, splitting and sorting; weight and capacity, a heavy load slows
  you down; slots for head, body, hand and back; bags add room. Mouse and finger drag.
- **31 items** in 7 categories as data files: food, drink, medicine, weapons, tools, clothes, bags.
- **Hunger and thirst.** Eating, drinking, bandaging and repairing take time and can be interrupted.
- **Looting:** refrigerator, kitchen cabinet, wardrobe, storage box, shop shelf and medical cabinet, each with
  its own loot table, plus chests and corpses. Items can be dropped on the ground and picked up again.
- **Combat:** 7 melee weapons with reach, arc, wear and noise; zombie health, critical hits, corpses to search;
  doors break under your blows and theirs.
- **Saving:** versioned file with a backup, one save slot, autosave. Player, bag, containers, items on the
  ground, zombies, corpses, doors and settings are kept.
- **Sandbox settings** for a new game: number and health of zombies, amount of loot, speed of hunger.

## Known gaps

- **Not tested on a real phone or a real Windows PC.** See the testing section of the [log](DEVLOG.md).
- **The balance is a first guess.** Damage, loot and hunger have been calculated and tested, not played for hours.
- The Mongolian texts need a check by a native speaker.
- Zombies and loot do not come back. A cleared district stays empty.
- Worn clothes and bags are not drawn on the survivor. Weapons are.
- Zombies cannot open doors, only break them, and windows cannot be opened or broken by anybody.
- There is one save slot. After death the last save can be loaded, so death is not final.
- No firearms, crafting, sound, day and night, weather, temperature, or settings for sound and graphics.
  Winter clothes protect against bites only.
- Upper storeys cannot be entered. Vehicles cannot be used or searched.
- Only the walker exists. There is one player look.
- Phones have no pause button on screen, only the system Back action.
- The whole map is loaded at once. That is fine for 40x40 tiles, not for a city.

## Recommended next

1. **Play it on two or three real Android phones** and tune button sizes, fight timing and frame rate.
2. **Sound.** Zombies react to noise the player cannot hear. This is now the largest hole.
3. **Day and night, and cold.** Winter in Mongolia should be an enemy of its own; the clothes are already there.
4. **Crafting and barricades,** using the materials, the doors and the save format that exist now.
5. **Respawning or wandering zombies,** so that a cleared area does not stay safe forever.
6. Later: map streaming, firearms, more zombie types, character creation.
