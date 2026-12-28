# Development log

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
