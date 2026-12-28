# Development log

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
