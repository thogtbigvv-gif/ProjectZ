# Roadmap

## Phase 1: done

Everything here is covered by the automated tests unless noted.

- **World:** 40x40 tile district with a five-storey block (ground floor open), a shop, a fenced ger yard,
  a street and vehicles. Buildings open up when you enter or walk behind them.
- **Player:** 8 directions, walking and running at the same speed every way, stamina, health, shove,
  footstep noise, interaction prompt.
- **Zombie:** idle, roam, detect by sight and sound, chase around obstacles, attack, search the last
  known place, give up. Can be shoved away.
- **Camera:** smooth follow, zoom, map bounds.
- **PC and touch controls**, notch-safe layout, pause, death and restart.
- **English and Mongolian** interface. The Mongolian texts need a check by a native speaker.
- Export presets for Windows and Android.

Taken from Phase 2 because Phase 1 needed them to be playable: health, damage and death, the shove, and doors.

## Known gaps

- **Not tested on a real phone or a real Windows PC.** See the testing section of the [log](DEVLOG.md).
- Zombies cannot be killed, only pushed away. There are no weapons.
- Zombies cannot open or break closed doors, so a closed door is perfect safety.
- The inventory button and key are placeholders.
- Furniture and vehicles cannot be used or searched. Upper storeys cannot be entered.
- No sound, saving, day and night, weather, or settings menu.
- Only the walker exists. There is one player look.
- Phones have no pause button on screen, only the system Back action.
- The whole map is loaded at once. That is fine for 40x40 tiles, not for a city.

## Recommended next

1. **Play it on two or three real Android phones** and tune joystick size, button size and frame rate.
2. **Phase 2 core:** inventory with weight, containers in furniture, then food, water and weapons.
3. **Combat:** zombie health, melee weapons, corpses, doors that break.
4. **Saving**, early, while there is little to save. Items and containers need stable IDs from the start.
5. **Sound.** The noise system is there, but the player cannot hear it.
6. Later: day and night, weather, map streaming, more zombie types.
