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

## Phase 3: done

- **Sound:** 54 generated sound events: footsteps by floor, doors, blows, items, breaking glass, zombie voices,
  wind and rooms, dogs, ravens and shots far away. Walls muffle them. Volumes for four groups are kept on the device.
- **What you hear is what zombies hear.** One call plays a sound and reports it to the `NoiseBus`.
- **Windows can be broken,** which is loud and lets the cold in.
- **Day and night:** 24-hour clock with a day of 30, 60 or 120 minutes, daylight that changes with the hour, time and
  temperature on the screen, a flashlight. Zombies see less far in the dark, unless you carry a light or stand at a fire.
- **Weather:** clear, overcast, snowfall and snowstorm, different in every world. Storms cut sight by half and noise by half.
- **Temperature:** outside by hour and weather, and one for every room. Fires warm rooms; open doors share the warmth, broken windows lose it.
- **Body temperature:** cold costs stamina, then speed, then health. Wind makes it worse, moving and fires help.
- **Clothes insulate:** winter deel 16 degrees, leather jacket 7, fur hat 7.
- **Iron stoves, Mongolian ger stoves, a brick fireplace and fire barrels** burn firewood and planks and are lit with a lighter.
- **The four gers can be entered,** with stove, beds and chest.
- **Saving:** format 2 with time, weather, rooms, fires, windows and body temperature. Games from version 0.2.0 still load.

## Phase 4: done (0.4.0)

After the [plan](PHASE_4_PLAN.md).

- **Loot by place, rarity and scarcity.** Every kind of container has its own table; places can have been looted before. Water from snow.
- **A denser district on the same 40x40 tiles:** bathrooms, a caretaker's room, two garages, two more gers, sheds, a kiosk, a bus stop,
  searchable vehicles and bins, shortcuts through fences, deep snow, notes.
- **Locked and boarded-up doors:** a crowbar opens them quietly, blows loudly, a hand from the side with the bolt.
- **Zombies differ** in speed, senses, patience, strength and restlessness. They follow the way their prey went, search in wider
  circles, call their neighbours, form small groups and slowly drift through the district.
- **Combat:** zombies lose their balance and fall, weapons differ in weight and not only in damage, blows follow each other in rhythm,
  tired arms are slow, hits can be felt, and a worn weapon gives a warning.
- **Tiredness** builds up over the day and with exertion, and limits stamina. A heavy load makes running expensive, the badly wounded limp,
  the hungry freeze sooner. Tea keeps awake for a while.
- **Sleep and waiting** in beds, on mattresses and armchairs, on benches and in the bus shelter. Sleep needs closed doors; how safe it is depends on
  the zombies that are left nearby. Cold, thirst, hunger, pain and visitors wake the survivor.
- **Wooden furniture can be broken up** with an axe, hammer, crowbar or pipe: firewood, planks and rags against strength, noise and wear, and the bed
  or cupboard is gone for good. 47 pieces hold as much firewood as the rest of the district together.
- **Saving:** format 3. Games from 0.2 and 0.3 still load, with a rested survivor and the doors they knew unlocked.

## Quality release: done (0.5.0)

After the [audit](QUALITY_AUDIT.md). No new items, places, enemies or mechanics, and no change to the balance.

- **One look for every screen,** in one theme and one set of colours that mean something.
- **HUD:** quiet gauges, words for what is wrong, daylight left, a sign when hunted, the target of an action marked with what will happen.
- **Bag:** gauges stay visible, food shows what it would bring, reasons why something cannot be used, a summary when nothing is selected.
- **Menus:** title, pause with the state of the survivor and the notes read so far, death with its cause. A pause button for phones.
- **Feedback:** the reach of a blow, gasping when out of breath, wind-up of a zombie's attack, zombies that stare before they come, gains and losses on the bars.
- **Atmosphere:** no brown evenings, a dimmed street while indoors, moonlit edges on people at night, readable snow in the dark.
- **Layout tests** for 8 devices in both languages.

## Phase 6, "The Beginning": done (0.6.0), chapter 5 left out

After the [plan](PHASE_6_PLAN.md). (There is no phase 5; the quality release took its place.)

- **Nomin,** the seven-year-old sister: 16 activities with places in the house, six needs, illness, trust, moods; she hears, hides, greets, waits up.
- **What one can do with her:** talk (with answers that matter to her), hug, feed, give toys and medicine, tell stories, sit together, ask her to do something safe, tuck her in.
- **The family house** in a settlement grown by 16 tiles to the east: five rooms, yard, shed, neighbours. Photographs, mother's list, the telephone, coats.
- **Heating and cooking** on the brick stove, which also warms the rooms behind it. Five recipes. Food and wood from bag and cupboards alike.
- **Repairs and nine upgrades** that cost material, can be seen and do something: door, shutters, felt, stove, beds, chest, nail boards, bottle line, snares.
- **Visitors:** zombies find the house by smoke, light and chance, less often if it is well kept.
- **Story:** prologue and chapters 1 to 4 with 19 thoughts, 9 events, a neighbour nobody sees, a radio, a letter. 161 lines depend on what is going on.
- **Saving:** format 3 with new optional sections. Games from 0.2 to 0.5 load, and the story begins in them.
- 14 new items, 6 new sounds, 489 texts in English and Mongolian.

**Left out, and nothing in the game pretends otherwise:** chapter 5, "Beyond the Village" (expanded exploration), needs a second map and map streaming.
The parents' fate is open on purpose. There are no survivors to meet face to face, no hunting besides snares, no electricity.

## 0.6.1, a body for the survivor: done

Only the survivor changed. Zombies, Nomin, story, home, items and saves are as they were.

- **Weight:** getting going, turning through the directions between, coming to a stop, digging in the heels to run back. A heavy load and wounds make all of it slower.
- **37 movements in 8 directions,** drawn anew. Steps follow the ground covered, blows the moment they land.
- **Crouching and sneaking:** 0.95 m/s, heard from 1.2 metres instead of 3.5.
- **Dodging** forward, back and aside, for stamina and with a pause, without protection.
- **Two punches,** a stance and a movement for each kind of weapon, being hit from the front and from behind.
- PC and touch controls for it, in English and Mongolian.

## 0.6.2, footprints: done

A small one: the snow remembers where one went.

- **Footprints** where a foot comes down on snow, in the direction of the way, deeper when running and in drifts. None on paving, asphalt, dirt and floors, none from standing.
- **They fade** in game time, faster in snowfall, within minutes in a storm.
- **Zombies may notice fresh ones** close by and follow them a few steps, with the search they already had.
- One node and one draw call for all of them, never more than 512.

## 0.6.3, using things: done

Another small one: what the survivor uses, he uses with his hands.

- **One key, and the thing says what it does:** doors open, close, are unbolted or pried; cupboards are searched; single things picked up; windows looked through; beds and benches lain and sat on.
- **He turns and takes the missing step,** only when it is needed, and says so when he cannot get there.
- **13 movements for the hands** in 8 directions, with ways in and out: pushing, pulling, taking, searching, looking, kneeling, prying, working, sitting, lying.
- **Searching takes a moment, once,** and can be stopped. **Windows** show the street before one goes out, or the room before one goes in.
- **Nothing is reached through a window any more,** and the photographs at home can be looked at.
- Doors swing in the moment the hand arrives. Signs fade in, say why something cannot be used now, and the thing brightens.
- Rules, loot, saves and controls are as they were.

## 0.6.4, chapter 1 polished: done

After the [audit](CHAPTER_1_POLISH.md). No new mechanics, items, places, enemies or story. The save format is the same.

- **The day hangs together:** hot food warms, the morning tells how things stand, the stove how long it lasts, Nomin that it goes out, and supplies at home count for two.
- **The house can really be built:** felt and metal are to be found in every world. The bench tells what is damaged and how visible the house is, comes back after each piece of work, and doors tell before they give way.
- **The bag:** what material is good for, put away with its kind, sorted cupboards, a reason when something does not fit, and nothing sticks out of the screen.
- **Eating, drinking and bandaging** have movements.
- **Fighting:** nails do not betray him any more, and without a cursor he does not strike at somebody behind a wall.
- **Nomin** runs from danger in the middle of a sentence, looks at her brother, and goes under the blankets when the fire is out.
- **Interface:** finished thoughts are told, a tap anywhere reads on, one thing at a time.

**Not in it, and to be decided:** a limit of seven days and an approaching horde. See the questions at the end of the [audit](CHAPTER_1_POLISH.md#questions).

## 0.6.5, bag, crafting and HUD polished: done

After a second [audit](CHAPTER_1_POLISH_2.md). No new mechanics, items, recipes or numbers. The save format is the same.

- **The bag:** kinds of things can be told apart, the load has a bar, texts can be read on the phone, nothing moves under the finger, and what would be wasted is said beforehand.
- **Cooking and building:** what is possible stands first, what is missing is named, the price says how much is at hand, and a double click cooks once.
- **The HUD:** words and gauges share their icons, the cold is never hidden by being out of breath, and what is deadly glows.
- **One truth:** a new suite holds bag, body, screens and saves together.

## 0.6.6, details of the survivor: done

After an [audit](CHARACTER_DETAILS.md). Nothing about the rules has changed; what the game knew about him can now be seen on him.

- **What he wears and carries** is what is in the slots: no bag without a bag, two bags, two hats, jacket and deel, and pan, crowbar and plank have pictures of their own.
- **Wounds and bandages** stay on him until he is well, also after loading.
- **Exhausted, badly hurt or tired** he stands differently, and he limps when he is slower for it.
- **The figure** has hair, ears, eyes, cuffs and soles. His breath comes out of his mouth in every posture.

## 0.7.0, scavenging and zombies that come back: done

After a [plan](PHASE_7_PLAN.md) with measurements of 0.6.6. No new items, enemies, screens or sounds. The save format is the same.

- **What is where:** food, clothes and household things in flats and gers, food and drinks in the shop, medicine in the new **clinic**, planks, felt and metal in the new **warehouse**.
- **Every world is another one:** a flat can be untouched, searched or plundered, and one cannot tell from outside. What is behind a lock or boards is always worth it.
- **Rare things feel rare:** others took the best first, what is left is in good condition, and no place holds the same lasting thing over and over.
- **Zombies come back,** one at a time and over days, along the roads and out of the forest, a few more than before by the week, never above a maximum.
- **What was cleared stays quiet** for more than a day and recovers slowly. A cleared house with its doors shut stays empty.
- **Nobody appears** near the survivor, on the screen, in his line of sight, or at the house. That goes for those who were sent to the house, too: they walk now.
- Bodies are covered by the snow after a few days, out of sight.

## 0.7.1, the interface: done

Only how the game looks, reads and answers. [What was found and what was decided](UI_0_7_1.md). No rule, item, zombie or story line was changed, and saves are the same.

- **Every panel is built alike:** title and ornament on top, a cross in the corner, one bright button for what one came for.
- **Readable on snow,** in the daylight, in red as well.
- **HUD:** the day as a line with light, dark and now; bars that fade while all is well; messages with an edge in their colour; no keys behind open panels.
- **Bag:** what a thing is, without a click; whether it is better than what one has; the load below the bag, with a word when it is too much.
- **Menus:** a title of its own, the report on a card, rules with arrows, a question before a save is loaded.
- **Settings:** language, full screen, sound.
- **Phone:** new icons, words at the buttons for the first seconds, and a page that explains them.

## 0.7.2, the abandoned floors: done

After a [plan](PHASE_7_2_PLAN.md). Two systems. Combat, bag, movement, Nomin and the streets are as they were, and the save format is the same.

- **Four floors above the ground** in the five-storey block, with corridors, eleven flats, balconies, stairs and a view of the settlement. Each has a story: those who left within the hour, those who barricaded themselves,
  what became of them, and somebody with a radio.
- **Doors** that are open, closed, locked, nailed up or broken in; a key; a way down over knotted sheets.
- **Zombies upstairs** and on the stairs: hunters follow, noise goes through ceilings, closed doors hold them.
- **Rooms are dark until one can look in,** cold where the windows are gone, and everything stays as one left it.
- **19 world events** as data, drawn at uneven times: shots, a blast, fronts and squalls, voices on two radios, tracks, opened doors, moving herds, steps overhead, a street lamp.
- **All of them do something:** they move zombies, change the weather, lead somewhere or leave something to be found.

**Not in it:** a power outage, because there is no power that could fail; a street lamp that comes on for some minutes takes its place. Nobody is met face to face.

## 0.7.3, what is there, better: done

After a [plan](PHASE_7_3_PLAN.md) made from the list of known gaps below. No new system, no new place, and the save format is the same.

- **A third of the draw calls:** walls and props share one sheet. The upper floors need about 100 instead of up to 449.
- **Furniture opens** when it is searched and stays ajar afterwards.
- **Zombies smash windows and climb in,** if that is a good deal shorter, if the door is crowded, or if it holds too long. Boards hold off one, not two.
- **They are seen on the stairs,** coming up out of the stairwell or down the flight.
- **They leave footprints,** with one foot that drags.
- **Every work at the bench has a picture.**

## 0.7.4, Nomin: done

After a [plan](PHASE_7_4_PLAN.md) made by watching her for four parts of a day. Only she changed; her needs, the balance and the save format are the same.

- **One can see how she is:** a blanket round her shoulders when she is cold, head and shoulders down when she is sad, hungry or ill. She yawns, waves and jumps for joy.
- **A real hug,** and sitting side by side. The two are drawn as one picture, in eight directions, with whatever he wears.
- **She lives with him:** comes to where he is, helps with what he does, runs to meet him, comes to him after a fright. At the window she keeps watch for him.
- **Together:** draw a picture, and race the horses with ankle bones.
- **Her face,** with ten expressions, in her panel, in talks and in the game. Every entry has a picture.
- **More than a hundred new lines,** talks for the time after the letter, and she remembers what he promised. She hums when she is well.

## 0.7.5, Temuulen, and always something to do: done

After a [plan](PHASE_7_5_PLAN.md) that began with counting: in 0.7.4 the zombies, the finds and the reasons all ran out within two weeks.

- **The zombies do not run out.** Whoever falls is replaced sooner, and every few days a **horde** comes at night, with signs on the day before.
- **The settlement gives again:** searched places far away hold a little after some days, storms bring branches down, crates fall from an aeroplane, and cars, wrecks and barrels can be taken apart.
- **Temuulen learns by doing:** endurance, fighting, stealth, scavenging, craft, care, with five levels each. Books help.
- **Crafting is a trade:** 14 things to make and two new dishes, mending of tools and weapons, taking old things apart. 14 new items, among them a nailed club, a spear, a hatchet, mittens and felt boots.
- **The house goes on:** a tool wall, a drying rack, onions in jars, stakes in front of the fence, more snares, and a flue that wants to be swept.
- **Three plans every morning,** out of 25, chosen by how things stand, and errands for the neighbour behind the door.
- **His own page and face,** with eight expressions, also in talks. He shivers, looks around, and thinks aloud when he is alone.

## 0.7.6, loot that lasts: done

After an [audit](LOOT_AUDIT_076.md): whoever was quick had searched everything by the evening of day 2, and found nothing at all on days 3 and 4.

- **What others leave behind** comes sooner, also on the upper floors, near home and where something unwanted was left lying. At most 14 places a night, less every time, and after about a month it is over.
- **A place that is closed again is never empty,** and he says that somebody has been there.
- **Planks** are found where timber is kept, and "two planks" are two. There is not more food or medicine than before.
- **Warehouse and garages** hold material and tools, less food.
- **A test lives through the week** as three different players, every time the tests run.

## 0.7.7, the logo: done

- **The game has its logo:** on the title screen, while it loads, and as the icon on Android (round, square and in one colour) and on Windows.
- The name in it is always *LAST DAWN*. In Mongolian, the line below it says *Сүүлчийн үүр*.

## 0.7.8, the systems of chapter 1: done

After an [audit](GAMEPLAY_AUDIT_078.md) with simulated players. Nothing new was added; what was there works together better.

- **Zombies do not vanish after the first days.** They are replaced sooner, come in from the edges, and move on from street to street.
- **They listen:** a faint noise makes them stop and turn their heads before they come.
- **Searching takes a moment,** so a settlement is not searched in a day and a half.
- **Being away for long** matters to Nomin, and so does a broken door. Her trust can be seen.
- **The state of the house** decides how many visitors come.
- **Plans, goals and thoughts** are about her and about home. The three that were only exercises are gone.
- **Subtitles** instead of words above the heads: one voice at a time, two rows, the name in front.

## 0.7.9, Temuulen learns to fight: done

Only about him. On day 1 he is exactly who he was before.

- **Blows that flow:** two in a row from level 1 of fighting, three from level 3, each with a movement of its own. Not with the axe.
- **His body learns with every deed,** not only with every level: recovering from a blow, dodging, keeping his balance, getting going.
- **Eyes and hands:** he watches whoever is closest and raises his hands before it begins.
- **Not perfect:** breath, cold, tiredness, wounds and too many of them take part of it away again.
- **He learns from getting out of it,** not only from killing: making them miss, and every encounter survived.
- **His page** says what he can do, what comes next, and why it does not work just now. He says some of it himself.

## 0.8.0, a new interface: done

The world stays pixel art; text, plates, bars and icons are smooth and sharp on every screen. No new rules. See [UI_0_8_0.md](UI_0_8_0.md).

- **HUD:** health first, breath below it, and hunger, thirst, warmth and tiredness as four small rings that warn with colour and glow.
- **Skills:** level, points of the way to the next one, what makes him better and how much, what it brings now and next, and what today has brought.
- **One language** for the bag, the stove, the bench, talks, notes, notices, menu and settings, and for the buttons of the phone.
- **Temuulen's portrait** is untouched, and a test keeps it so.

## 0.8.1, the house: done

Every upgrade grows in steps one can see, does what one expects of it, and says so. See [HOUSE_0_8_1.md](HOUSE_0_8_1.md).

- **46 steps** instead of 19, the best of them out of **five books** that have to be found.
- **Electricity** that is made by the sun and used up, a **lookout** one can climb and that shows who comes from where, a boiler, a rack for weapons.
- **Seven parts** that fit what they are for: solar panels off the gers, batteries out of cars, copper pipe out of fridges, locks, bulbs, bricks, a camel bell.
- **The page of the house:** the house itself, how good it is, what a step does and brings, where to look for what is missing.

## 0.8.1.1, emptied bodies: done

- A dead zombie from which everything has been taken is gone the next day. One with something left in it stays.

## 0.8.1.2, errors of logic: done

Every script was read; eleven errors were shown by tests and fixed, from bodies in the wall to a crate that nobody could find twice. The list is in [DEVLOG.md](DEVLOG.md).

## 0.9.0, chapter 1 as a whole, and chapter 2: done

After the [plan](CHAPTER_1_0_9_0.md).

- **Seven days to prepare,** with a main goal each, a countdown and six parts that tell how ready the two are.
- **The great cold:** from day 8 on colder, windier and whiter every day, until nobody can be outside on day 10. Seen on the ground, the roof, the windows and the walls, heard in the wind and the rafters, felt by body, rooms, fire and zombies.
- **The end of chapter 1:** he shuts the door, or the snow does. What the week has brought is counted.
- **Chapter 2, six days inside:** rations, stove, snow for water, repairs, makeshift work and a dozen questions that depend on how well he has prepared. Then the thaw.
- **One more step for the house:** the wood rack. **Saves** from all older versions load and get their winter.

## 0.10.0, the house and what one has to know for it: done

After the [audit and plan](HOUSE_0_10_0.md).

- **Books in chapters** that take an hour each and open works and recipes, with a page of their own. Two new books.
- **Four new upgrades and a third bench:** inner doors, water, kitchen, medicine, parts cabinet. Shutters, beds and electric light do more.
- **Indoors during the great cold:** outdoor work waits for the thaw, and there is learning, making, cooking and building to do.
- **The list of the house in groups,** with knowledge, skill and time.

## Known gaps

- After the thaw the settlement goes on as before. There is no chapter 3 yet.
- Deep snow lies on the ground and on the family's house, not on other roofs, cars and trees.
- He walks through the drifts beside the house without sinking in. Snow is not cleared anywhere but at the door.
- The seven days and the great cold were balanced with simulated players (good, modest, careless, poor). Nobody has played them by hand yet.

- The logo comes from a small picture with a ground of its own. A larger one would make the icons sharper.

- Only the block has floors above the ground. The far side of a floor cannot be looked at from behind: the camera does not turn.
- Zombies are seen on the last two metres of the stairs. The survivor himself takes them behind a dark curtain.
- Those who shoot, call and lose their things are never seen.

- The letters have one size on a PC and another on a phone. Neither can be chosen.
- Keys cannot be changed, and there is no support for a controller.

- Clothes and bags look the same new or worn, empty or full. Snow and dirt do not stick to anybody.
- The survivor's hunger has no posture; Nomin's has. She and the zombies have no layers: what they wear is painted on.
- Putting clothes on is a click, not a movement.

- Furniture has two pictures, open and closed, with nothing in between. What is in it cannot be seen in the picture.
- Whatever he eats, drinks or ties on looks the same: a bite, a bottle, a bandage. Reading or picking something up, his hand is empty. More needs a picture of every item in 8 directions.
- Zombies climb in, never out: once inside, they need a door again. They do not climb through the windows of closed buildings or of the upper floors.
- What the whole house needs is there on average, but not everything in every world at once. The rest turns up in the days after.
- He climbs the lookout without a movement of his own: he is up there, and down again. Nobody can attack him there; he comes down by himself.
- Tucking her in, he kneels beside the bed. He never carries her, and they do not walk hand in hand.
- Playing with the ankle bones they sit side by side. The bones lie in the panel, not on the floor of the room.
- A door seen from the edge shows its half open leaf as a thin strip. Drawn doors have one picture on the way, no more.
- Windows show what is there in one short remark. There is no view of its own behind the glass.

- Zombies that are far away leave no footprints, so a trail may begin in the middle of a street. All walkers have the same feet.
- Footprints are not saved: after loading, the snow is untouched. They lie on the ground only, not on snowy roofs or cars, and wheels and doors leave no marks.
- **Nobody has held the controls yet.** How walking feels was tuned by numbers and by looking at films of the game, not by hand on a keyboard or a phone.
- Sneaking is quiet, but not harder to see: that would be a change to the zombies.
- Walking always turns the body along. There is no walking sideways or backwards with the eyes on an enemy, only dodging.

- **Not tested on a real phone or a real Windows PC.** See the testing section of the [log](DEVLOG.md).
- **Nobody has listened to the sounds yet.** Their length and level were checked by a program (none is clipped), not by ear.
- **The balance is a first guess.** Damage, loot, hunger and cold have been calculated and tested, not played for hours. Life with Nomin was simulated
  for one to four days with and without upgrades, not lived.
- Nomin stays indoors, always. She has one dress and one look.
- Conversations have no voices. The neighbour behind her door has no face.
- After chapter 4 the days go on with plans, errands, hordes and events, but the story itself does not.
- What can be built has its place in the house or the yard: there is no free placement of furniture or walls.
- His face always wears the knitted cap, whatever he has on his head.
- The Mongolian texts need a check by a native speaker.
- Broken furniture leaves a hole in the walkable map. Zombies that do not hunt walk around it.
- Clothes do not get wet.
- The flashlight needs no batteries. Lights cast no shadows and shine through the walls between rooms.
- The survivor cannot climb through a window. Only the windows and doors of the family house can be repaired or boarded up.
- Ordinary cold does nothing to zombies, only the great cold makes them stiff. A fire attracts them only at the family house.
- Quitting in the middle of a sound, such as a burning stove, writes a "resources still in use" line to the log. It has no effect.
- Nearly the whole settlement (about 90 %) can still be searched in two days by somebody who does nothing else.
- Nobody is seen refilling the cupboards, and the aeroplane is only heard.
- Whoever comes from the edge of the map appears there. It is out of sight, but nobody walks in from beyond it.
- Zombies cannot open doors, only break them.
- There is one save slot. After death the last save can be loaded, so death is not final.
- No firearms and no graphics settings except full screen.
- Vehicles can be searched, not driven.
- Only the walker exists. There is one player look.
- The whole map is loaded at once. That is fine for 40x40 tiles, not for a city.

## Recommended next

0. **Play the ten days of 0.9.0 and the house of 0.10.0 by hand** and say whether the week is too short or too long, and whether the days inside are tense or only long.
1. **Play it on two or three real Android phones and a Windows PC,** with sound. Tune volumes, button sizes, fight timing, the weight of walking (`PlayerConfig`), the speed of the cold
   and the frame rate, above all in a snowstorm. Watch somebody who has never seen the game: do they find Nomin, the stove and the bench without help, and do they care?
2. **Have the Mongolian read by a native speaker,** now that there is a story in it: how a brother and a sister really talk.
3. **Chapter 3, "Beyond the Village":** a second map with map streaming, and a reason to be away for a night. The question it asks is already there: who stays with her?
4. **Wet clothes** that have to be dried at the stove.
5. Later: Nomin in the yard, for a snowman or the swing, once it is safe enough; firearms, more zombie types.
