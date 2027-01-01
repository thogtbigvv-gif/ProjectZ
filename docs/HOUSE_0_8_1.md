# The house 0.8.1: audit, design, check

The task: make the house of the two better, inside and outside; more upgrades that look like something and grow mightier with every step, because this is a
world with zombies; books to find that open the best of them; and above all **logic**: what is built has to do what one would expect of it, work together with the rest,
need the parts one would expect, and say so.

## What there was

| Part | Findings before |
| --- | --- |
| Upgrades | 13 of them with 19 steps, most with one level. Several changed a number and nothing one could see |
| Where they showed | Small things in the yard. The roof, the walls, the doors and windows always looked the same |
| Building | A bar filled up, and then something stood there |
| The panel | A list with costs. Nothing said how good the house is, or what a level would bring |
| Electricity | "As long as the sun rises" there was some. Lamps, radio and wire never ran out |
| Lookout | A higher number for Nomin's calm. Nobody could climb it |
| Parts | Planks, sheet metal, wire. A stove of bricks was built from sheet metal and rags |

## What there is now

**17 upgrades with 46 steps.** Each has its data (`HomeStep`: costs, time, picture, effects, stove, book) and its look: things, tiles, strips on the roof, iron on doors and windows.

| Step | What it is about |
| --- | --- |
| First | Put together from what lies around |
| Second | Made with care: bricks, shutters, a fence of iron |
| Third (and fourth) | **Needs a book.** Steel door, steel shutters, tiled stove with a boiler, a fence with horns and wire, a lookout with a roof and sandbags |

- **Five books** (stoves, iron, electricity, ornaments, joinery) lie in certain places of every world, and the panel says who used to own them.
- **Building is seen:** the chosen step stands there as a ghost, the camera looks at it, it rises in dust, and the room is lit by lamps that burn.
- **The page of the house** shows the house itself, bars for how good it is, and "now › then" for every number of a step.

## Logic

**Every step says first what it does** (`USE_…`), then the numbers, the book, the costs and where to look for what is missing, what it works together with, and last how it looks.
The same sentence comes up when it has been built.

### Electricity (`HomePower`)

| | Level 1 | 2 | 3 |
| --- | --- | --- | --- |
| The batteries hold, in hours of light | 30 | 48 | 60 |
| The panels on the roof give in an hour of bright sun | nothing | 4 | 8 |

- **Taken by** the lamps (1 in an hour), the live wire (0.6 in an hour of the night, 0.5 for each strike) and the radio (1 for each time).
- Clouds, snow and dusk leave little of the sun. In the test a clear winter day fills in 23 more than a night takes at level 2, and 27 at level 3.
- **Empty** means: lamps out, wire dead, fan still, radio on batteries again, and Nomin is not glad about it any more. The oil lamp burns on. A message says so, and so does the one when it comes back.
- The **rack of batteries** beside the bench shows how much there is. A battery from the cupboard adds 10, a car battery 30.

### The lookout (`LookoutPost`)

- He climbs up, the camera steps back and leans towards the nearest of them, and everybody in sight gets a mark: 32 m from the first, 46 m from the second, a third of that in a dark night, less in snow. Nobody is seen through walls.
- He says how many there are on which side and how far the nearest is. **On the day of a horde he sees on which side it gathers** and how many hours are left. So the side is chosen in the morning now and not when they come.
- As soon as somebody who hunts him is 3 m away he is down again.
- The bell goes on ringing by itself, as before.

### Others

- The **rack for weapons** at the better bench is a store. What hangs there is "at home" for all work.
- The **boiler** of the last stove melts snow in a third of the time and without wood of its own.

### Parts that fit

| Part | For | Where |
| --- | --- | --- |
| Solar panel | Panels on the roof | Stands beside the gers: one sees it and takes it off |
| Car battery | Electricity, or into the rack | Cars that are taken apart |
| Light bulb | Lamps | Shop, sideboards, boxes in the flats |
| Copper pipe | The boiler | Fridges and washing machines |
| Camel bell | The lookout | A herder's chest |
| Lock and hinges | Better doors and shutters | Wardrobes, benches, the warehouse |
| Bricks | The stove | Piles in the yards and behind the garages |

Sheet metal, wire and pipe come out of machines and steel shelves as well now. A test counts what three worlds hold and compares it with what the whole house needs:
at least nine tenths of everything have to be there, without what turns up later. Only the onion (grown) and the pelts (snares) are left out.

## What was repaired on the way

- Long things are made of strips, and the strips stood in the dark beside a lamp: they were not on the layer that light falls on.
- The panels stood on the ground, in the shadow of the house. Now they lie on the southern slope of the roof.
- Somebody standing behind the lookout made it transparent; whoever stands *on* it does not.
- The test of the seven days let the first world run on beside the second one.

## Check

`test_house.gd` (steps, pictures, numbers, books, defences) and `test_functions.gd` (electricity, lookout, parts, what everything says) are new.
How it was tested and what was not: [DEVLOG.md](DEVLOG.md).

![The lookout: who is where](screenshots/lookout.png)

![The house at its best](screenshots/house_081.png)
