# The survivor's appearance (0.6.5 → 0.6.6)

Task: small details that make the existing protagonist believable. No new mechanics, no changed rules, no new figure. Every detail shows something the game already knows
about him.

## 1. What was there

| Detail | Where | State behind it |
| --- | --- | --- |
| 65 movements in 8 directions, mixed from poses | `survivor_moves.py`, `survivor_hands.py`, `PlayerAnimation` | what he does |
| The thing in his hand, correct behind the body | `HeldItemSprite`, `held/*.png` | the hand slot, by `WeaponProperties.look` |
| Food, bottle and bandage in his hands while he uses them | `eat`, `drink`, `treat` | `ItemUseComponent` |
| Chest goes faster when standing out of breath | `PlayerAnimation._breath` | stamina |
| Clouds of breath, quicker when running and exhausted | `Breath` | air temperature, stamina |
| Thrown back by a blow, falls when he dies | `hurt`, `hurt_back`, `death` | damage |
| Slower with little health, cold, tired, loaded | `Player.get_speed_factor()` | health, warmth, rest, load |
| A pale edge in the dark | `moonlit.gdshader` | time of day |

## 2. What was wrong or missing

| # | Finding in 0.6.5 | How sure |
| --- | --- | --- |
| A1 | **The brown rucksack is painted onto him.** He has it with nothing but pockets, and it does not change when he finds the green hiking pack | seen, and the rule is in `InventoryComponent`: "Without a bag there are only pockets" |
| A2 | Hats, the leather jacket and the deel change numbers, but nothing on him | seen |
| A3 | The frying pan looks like a hammer. Crowbar and plank look like the steel pipe, and that is brown, although its icon is grey | seen |
| A4 | With 5 health he looks like with 100. After bandaging the bandage is gone | seen |
| A5 | "Limping" is a lower speed with the steps of a healthy man | seen |
| A6 | Exhausted, tired and well rested he stands the same, only the chest is faster | seen |
| A7 | The breath of somebody crouching or sitting comes out of the air above him: its height is a constant | read in the code |
| A8 | Hair is a black band around the head, the eyes are a bar, sleeves and boots have no ends | seen |

## 3. What was done

**Layers.** The body wears only his own clothes. Everything that can change lies over it as a sheet of its own, with the same movements, and contains only the pixels that would be
visible in that pose (`OverlaySprite`). That was the way the thing in the hand worked already; now clothes, bags and wounds do too.

| Layer | Shows | When it changes |
| --- | --- | --- |
| `LegWound` | dark blood on the right thigh | below 30 health (limping), if a blow was the reason |
| `Coat` | leather jacket, deel with sash and border | body slot |
| `Hat` | fur hat, hard hat | head slot |
| `Bag` | rucksack, hiking pack with bed roll, straps in front; nothing with pockets only | back slot. Taken off for lying down |
| `ArmWound` | torn sleeve, bandage, bandage bled through | see below |
| `HeldItem` | eight looks instead of five: pan, crowbar and plank are new, the pipe is grey | hand slot. Looking W, NW or N it lies below the clothes, because the right hand is behind him |

**Wounds** (`InjuriesComponent`) only watch. A blow opens one, and it is seen below 60 health, where the bar turns amber. Bandage, rag, antiseptic and first aid kit put a dressing on.
Another blow bleeds through. It comes off when he is well. Hunger and cold leave no marks. Two keys in the save file, `wound_open` and `wound_dressed`; a save without them still loads.

**Bearing** (`PlayerAnimation._get_bearing`): standing at ease he is `winded` (hands on the thighs) while `is_exhausted`, else he `nurse`s his side while limping, else stands `weary`
while tired. Walking with the limp he already had is now drawn (`limp`). Speeds, stamina and rules are the same, and a test holds them to it. A raised guard, crouching, work and
food come first.

**The figure:** brown hair instead of a black band, ears, two separate eyes, a folded edge on the cap, cuffs, a hem on the jacket, dark soles. Same size, colours and poses.

**Breath** starts at the mouth. Where that is comes with the sheet (`mouth` in `sheet.json`).

**Performance.** Five more sprites on one figure cost nothing that can be measured. Loading a sheet takes 20 to 30 ms, which would have been felt in the moment of a blow, so the wounds are
loaded together with the player. Clothes are loaded when they are put on, as weapons always were.

![0.6.5 above, 0.6.6 below: pockets only, dressed for the winter, dressed for work, wounded, bandaged, out of breath](screenshots/character.png)

## 4. Left out on purpose

- Snow, dirt or blood that nobody tracks: decoration without a state behind it.
- A scratch in the face: one pixel, tried and thrown away.
- How full the bag is: would need every bag two or three times.
- Putting clothes on as a movement: that would be a new action.
- Shivering: the cold has its frost at the edge of the screen, its clouds and its slower steps.
