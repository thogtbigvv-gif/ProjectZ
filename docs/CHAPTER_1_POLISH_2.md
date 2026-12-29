# Chapter 1 polish, phase 2: inventory, crafting, HUD (0.6.4 → 0.6.5)

Task: improve what is there. No new features, items, recipes or statistics. The findings came first, then the changes. What was only suspected was tried out with a throwaway test before it was written down here.

"Proven" means a test showed the fault in 0.6.4. "Seen" means it is visible in a picture of 0.6.4.

## 1. Inventory

| # | Finding | How sure |
| --- | --- | --- |
| I1 | What kind of thing something is stands only as one grey word among the numbers. In the grid nothing shows it | seen |
| I2 | On the phone, beside a chest, the text about an item breaks off ("Everything for one ..."), and there is no way to read the rest | seen |
| I3 | On the phone the bag grows upwards when the text needs a fifth line. The grid moves under the finger between two taps | seen |
| I4 | Beside a chest the gauges disappear. One can eat from it, but not see what that does | seen |
| I5 | The number of a stack is missing in its description, and the weight does not say whether it is for one or for all | seen |
| I6 | The load turns amber without a word, and nothing shows what taking something would add | seen |
| I7 | What is selected has only a thin frame. What is being dragged stays where it was as if it were there twice. Nothing answers to the mouse | seen |
| I8 | If only a part of a stack fits, a part moves and nobody says so | proven |
| I9 | Food from a cupboard goes on being eaten after one has walked away from it | proven |
| I10 | Bandages without a wound and food on a full stomach are gone for nothing, without a warning | proven |
| I11 | A weapon that breaks while it is being dragged leads to "Empty the bag first" | proven |

## 2. Crafting (stove and work bench)

| # | Finding | How sure |
| --- | --- | --- |
| C1 | **A double click on "Cook" ends the cooking**: the panel is gone after the first click, and the second one swings the weapon, which stops the work. On the phone the button lies above the one for blows | proven |
| C2 | What cannot be made is only a little darker. What is missing is seen only after choosing it | seen |
| C3 | "Bottle of water 3 / 1" does not say which number is which | seen |
| C4 | The button is grey without a reason | seen |
| C5 | "Borts soup x2 ... Food +26": for one bowl or for both? | seen |
| C6 | If the material is gone when the work is done, nothing happens and nothing is said | proven |
| C7 | Fire, frozen food and recipes stand in one list without order | seen |
| C8 | On the phone four recipes fill the list, because every row is 57 pixels high | seen |

## 3. HUD

| # | Finding | How sure |
| --- | --- | --- |
| H1 | **"Shivering" is missing** when four other things are wrong: "Out of breath" takes its place, although the bar above already shows it | proven |
| H2 | The icon for food looks like a balloon | seen |
| H3 | Something that kills looks as calm as something that only bothers | seen |
| H4 | The words below do not say which of the small icons above they belong to | seen |

## 4. Consistency

Food and water, the price of a recipe, stacks and saving are right; the tests for that existed or were added. What was wrong is I8 to I11, C1 and C6.

## What became of the findings

All of it is in 0.6.5. The save format is still 3, and no item, recipe or number of the rules has changed.

![Before and after: the bag beside a chest, the stove, the work bench, the HUD when everything is wrong](screenshots/polish_2.png)

| # | Now |
| --- | --- |
| I1 | Every kind of thing has a muted tint in the grid and an icon before its name |
| I2 | What matters most stands first (why it cannot be used, what it does), then the description. A tap on the text shows all of it |
| I3 | The text has a fixed height, on the phone and on the PC, in both languages. The buttons have fixed places, also when one of them has nothing to do |
| I4 | The gauges move closer together and stay, also beside the biggest chest |
| I5 | "Bandage x3", and on the PC, where there is room for it, "0.15 kg (0.05 kg each)" |
| I6 | A bar under the weight, with a notch from which on the load slows him down. What lies in a chest shows beforehand how full the bag would be |
| I7 | A filled frame that closes around what is chosen, a brighter cell under the mouse, and what is being dragged fades where it was |
| I8 | "Not everything found room", and the rest stays chosen |
| I9 | Whoever walks more than 2.4 m away from the cupboard has stopped eating |
| I10 | "Not needed right now", as long as less than a fifth of it would be of use. It is only said, not forbidden |
| I11 | What is broken or used up falls out of the hand, and nothing else happens |
| C1 | For 0.4 s after a panel has closed a click is not taken for a blow, unless somebody is hunting him |
| C2, C7 | Fire, "Possible now 4", "Something is missing 3", "Done": in this order. What is missing stands under each name |
| C3 | "✓ 1 x Borts … 1 at hand", "✕ 2 x Sheet of metal … 1 at hand" |
| C4 | The button says "Something is missing" or "Needs a fire", otherwise "Cook", "Build" or "Repair" instead of "Do it" |
| C5 | "2 portions. Each one:", and what it takes from the fire |
| C6 | "The material is gone". Nothing is taken |
| C8 | Rows of 40 pixels, still enough for a finger, and what is chosen is scrolled into view |
| H1 | What passes by itself (out of breath) or was chosen (a heavy load) is named last. If there is more than fits, the last row says "+2" |
| H2 | A bowl that steams |
| H3 | The icon of what is deadly glows up slowly. Only the icon, and only then |
| H4 | Every word has the icon and the colour of its gauge |

### Found on the way

| Finding | Now |
| --- | --- |
| A list was built anew every half second, also under the finger that was just pressing it | Not while something is pressed |
| What found no room anywhere fell to the floor without a word | "No room. At your feet: Boortsog" |
| The icon for nails looked like a brush | A box of nails |

### Looked at and left alone

- **Food, water, prices, stacks, saving.** No fault found beyond those above. A new suite, `consistency`, now holds all of it: every food, dish and building, on every screen, before and after loading.
- **Six troubles at once** do not fit on the HUD. Four rows and a number are a decision: a phone needs the room for the world.
- **Touch size of the grid,** the order of the buttons and dragging are as they were. They work, and hands have learnt them.
