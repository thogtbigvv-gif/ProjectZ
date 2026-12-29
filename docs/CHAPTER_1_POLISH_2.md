# Chapter 1 polish, phase 2: inventory, crafting, HUD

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
