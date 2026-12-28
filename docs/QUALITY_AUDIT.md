# Quality audit and plan (0.4.0 → 0.5.0)

A refinement release: no new items, places, enemies or mechanics. This is what was found by reading all interface scenes and scripts, the
gameplay code behind them, and 69 pictures of 24 moments (PC 1280x720, touch 1280x720, wide phone 2400x1080 in Mongolian,
4:3 in Mongolian), before any code was changed.

## What is good and stays

- Gameplay does not know the interface; components report through signals. Every screen keeps clear of cutouts (`ScreenArea`).
- Mouse and finger use the same inventory code. All texts exist in both languages.
- The palette of the world, its scale and its pixel grid.
- The balance. The formulas for hunger, cold, tiredness and combat are tested and coherent. The problem is that the player cannot see them.

## Findings

**A: hurts decisions. B: inconsistent or awkward. C: atmosphere.**

| # | Area | Finding |
| --- | --- | --- |
| A1 | HUD | Six bars of the same shape, each in a colour of its own, 5 px high with 7 px icons. Full and empty are equally loud, on snow they vanish, and on a phone the icons are smaller than 2 mm |
| A2 | HUD | Nothing says what is wrong or why, apart from a line that is gone after 2.4 seconds. The warmth bar turns white when losing warmth, without a reason: wind, clothes, hunger? |
| A3 | Notices | There is one slot. "The cold wakes you up" erases "You are freezing" |
| A4 | Fatigue | Tiredness lowers the most stamina one can have, but the bar only looks "not full yet". Being out of breath is not shown at all: running and blows are just refused |
| A5 | Inventory | It covers the bars. One eats without seeing how hungry one is, and an item says "Water +35" but not what that leads to |
| A6 | Planning | Nobody tells how long it stays light, how long food and water will last, or how warm it is here compared with outside. All of it is known to the game |
| A7 | Interaction | What will be used is not marked in the world. The prompt says "Desk", not what happens. Containers searched before look like new ones |
| A8 | Danger | Whether one is hunted or being looked for is only visible in the bed panel. At night zombies are dark red on dark blue |
| A9 | Death | No word on the cause. A tap anywhere restarts at once, in the moment when everybody is still hammering the attack button |
| A10 | Touch | No pause button. The bed panel lies over the action buttons, which stay active below it |
| B1 | Style | 58 different colour values in 17 files, five panel styles, seven button heights, and Godot's round focus frame between square buttons |
| B2 | Code | Six scripts each loop over their labels to change the font for touch |
| B3 | Menus | Title screen, pause and death are the same picture. The HUD shines through behind the text |
| B4 | Inventory | A quarter of the panel is empty until something is selected, then text, bar and buttons squeeze together |
| B5 | Bed panel | The reason why one cannot sleep looks like every other line, and disabled buttons fill the panel |
| B6 | Sound | Only the menu clicks. Refusals, notes, bed and bag buttons are silent |
| B7 | Pixels | In windows that are not a multiple of 640x360 (1366x768, 1600x900) letters have uneven strokes |
| B8 | Controls hint | One line of text over the whole width, once at the start, and nowhere to be found later |
| C1 | Evening | The evening light multiplies snow into mud brown |
| C2 | Rooms | Indoors by day, the snow around the house is the brightest thing in the picture |
| C3 | Hits | A blow paints the whole screen red, in the moment one has to see most. Low health has no sign |
| C4 | Blows | A swing that misses shows nothing, so nobody learns how far a weapon reaches |
| C5 | Eating | The bar jumps. What it brought cannot be seen |

## Design language

- **Quiet when all is well.** What is fine is bone grey. Amber means "soon a problem", red "now a problem", pale blue "cold". No other colours carry meaning.
- **A colour never speaks alone.** Whoever is in trouble also gets a word.
- **Three surfaces:** a panel (things one works with), a strip (information over the world), paper (what people in the city wrote).
- **One button:** flat, square, hairline frame. The chosen one has a bone-coloured frame. No round corners, glow or gradients.
- **Type:** Tiny5 in multiples of 8 px, nothing between. Phones use one step more.
- **Spacing** in steps of 4 px. Panels are left-aligned; only what floats over the world is centred.
- Values live in `ui/theme.tres` and `ui/ui_style.gd`, nowhere else.

## Plan

One area at a time, each with its tests before the next.

1. **Foundation:** theme variants, `UiStyle`, one switch for touch sizes, whole device pixels, one place for button sounds (B1, B2, B6, B7).
2. **HUD and notices:** quiet gauges, words for trouble, stacked notices, prompt with a verb, marked target, daylight under the clock, hunted sign
   (A1–A4, A6–A8, B8).
3. **Inventory and containers:** gauges inside, effect of an item on the present state, condition and supplies when nothing is selected,
   what was searched (A5–A7, B4, C5).
4. **Menus:** title, pause with the state of the survivor, death with its cause, rules, sound, bed panel, notes that were read, pause button (A9, A10, B3, B5, B8).
5. **Game feel:** swing arc, red edge instead of a red screen, breath, staring zombies, gains on the bars (A4, A8, C3–C5).
6. **Atmosphere:** evening light, contrast indoors and at night (A8, C1, C2).
7. **Release:** both engine versions, performance, comparison pictures, documents, builds.

**Left out on purpose:** balance changes, new screens for new systems, a quest log or map, replacement of the art, a language menu.

**Compatibility:** no change to item IDs, entity IDs, controls or the map. The save file may get optional fields that older saves lack.

## What became of the findings

All 23 are dealt with in 0.5.0. How, where the finding does not say it:

| # | Solution | Tests |
| --- | --- | --- |
| A1, A2 | `NeedGauges`, `StatBar`, and `Condition` for words and causes | condition, combat, rest |
| A3 | Up to three notices, none twice | condition |
| A4 | The closed part of the stamina bar; "Out of breath", gasping, the bar blinks when refused | combat, rest |
| A5, C5 | Gauges in the bag with a preview; bars show gains and losses | inventory_screen, condition |
| A6 | Daylight under the clock; supplies, cold and its cause in bag and pause menu | condition, day_night |
| A7 | Frame around the target, verb and state in the prompt; no signs over a fight | loot, district |
| A8 | "Hunted" and "Searched for" in the HUD; moonlit edges at night | condition, day_night |
| A9 | Cause and time survived; input is ignored for a moment | session, save |
| A10 | Pause button; the bed panel hides the action buttons | touch, rest |
| B1, B2 | One theme, `UiStyle` | condition, touch |
| B3 | A column at the side; the HUD is hidden behind menus | touch |
| B4 | Summary while nothing is selected | inventory_screen |
| B5 | Reasons in their colour, only choices that exist | rest |
| B6 | Clicks on every button, a dull sound for what is refused | sound, inventory_screen |
| B7 | Whole device pixels per letter pixel | condition |
| B8 | Keys as keys, and always in the pause menu | touch |
| C1, C2 | New evening and dawn colours of the same brightness; the street is dimmed from inside | day_night |
| C3 | Red at the edges only, and a faint edge while badly wounded | combat |
| C4 | An arc as wide and long as the reach of the weapon, brighter if it hit | combat |
