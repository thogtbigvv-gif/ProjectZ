class_name Facts
extends RefCounted
## What is true in the world at this moment, by name, for everything that is told: dialogue,
## objectives, events, the radio, what she does. This is the only place where the story looks
## at the rest of the game. A snapshot is cheap: nothing is computed before it is asked for.
##
##   hour, day, part (morning, afternoon, evening, night), chapter, storm, outside (°C)
##   weather (clear, overcast, snowfall, squall, snowstorm), dark, outdoors, storey (of the block, 0 = elsewhere)
##   horde (quiet, coming, here), horde_hours (until it comes)
##   home, away (is he in the house), alone_hours, house (°C), fire, fire_hours, zombies_near
##   her_food, her_warmth, her_health, her_joy, her_fear, her_energy, her_illness, bond, doing, asleep
##   her_happy (1 or 0), her_meals (what there is that she can take herself), zombies_around (near the house, not only right outside)
##   his_food, his_water, his_health, his_rest
##   he_stays (seconds in the same place at home), he_rests, he_does (work, stove, eat, search, treat, rest or nothing)
##   crate, errand (one lies out there that he has not opened yet; the neighbour waits for something)
##   barrel, barrel_ice (bottles of water, and of snow and ice, that stand in the kitchen)
##   food_days, firewood, drawings, broken_windows
##   books_unread (in reach of his hands at home, and not read to the end)
##   repairs, unbuilt, worn (what there is to mend, to build where he can get to now, and tools and weapons that need mending)
##   winter_in (whole days until the great cold, today included), winter (days since it began, negative before), season (prepare, freeze, shut_in, thaw)
##   shut_in (nobody can go out), held (days since the door was shut), thaw_in (days until it eases off)
##   awake (he is not asleep), bare_windows, draught, soot, portions (the smaller of the two), ready.<part>, ready.all  see Readiness, 0 to 100
##   flag.<id>, count.<id>       what the story remembers, see Story
##   has.<item>                  how many are in the bag and the cupboards
##   built.<upgrade>, door.<name key>  levels; share of its strength a door has left
##   note.<text key>             he has read it
##   deed.<id>, today.<id>       how often he did something, in all and since this morning, see DeedsComponent
##   skill.<id>                  how good he is at it, 0 to 5
##   days.<mark>                 how many days ago the story made a mark, -1 if it did not
##   gift.<item>, moment.<id>, since.<id>  what she got, how often and how many hours ago

const PARTS: Array[Array] = [[5.0, "morning"], [11.5, "afternoon"], [17.0, "evening"], [21.5, "night"]]

## So near to the house they will be at the windows sooner or later.
const AROUND_M := 28.0
const HAPPY_AGAIN := 55.0

var _node: Node


static func of(node: Node) -> Facts:
	var facts := Facts.new()
	facts._node = node
	return facts


static func get_part(hour: float) -> String:
	var part := "night"
	for entry in PARTS:
		if hour >= entry[0]:
			part = entry[1]
	return part


func get_value(name: String) -> Variant:
	var dot := name.find(".")
	if dot > 0:
		return _get_from_list(name.left(dot), StringName(name.substr(dot + 1)))
	var clock := GameClock.find(_node)
	var hour := clock.hour if clock != null else 12.0
	var home := Home.find(_node)
	var sister := Sister.find(_node)
	var player := _node.get_tree().get_first_node_in_group(&"player") as Player
	var story := Story.find(_node)
	var season := Season.find(_node)
	match name:
		"winter_in": return season.get_days_left() if season != null else 99
		"winter": return season.get_days() if season != null else -99.0
		"season": return (Season.Phase.find_key(season.phase) as String).to_lower() if season != null else "prepare"
		"shut_in": return season != null and season.is_shut_in()
		"held": return season.get_days_held() if season != null else 0.0
		"thaw_in": return season.get_days_until_thaw() if season != null else 0.0
		"awake": return player != null and not player.sleep.is_active()
		"portions":
			var night := LongNight.find(_node)
			return minf(night.his_portion, night.her_portion) if night != null else 1.0
		"hour": return hour
		"day": return clock.day if clock != null else 1
		"part": return get_part(hour)
		"chapter": return story.chapter if story != null else 0
		"storm":
			var weather := Weather.find(_node)
			return weather != null and weather.wind > 0.6
		"weather":
			var weather := Weather.find(_node)
			return String(weather.type.id) if weather != null else ""
		"dark": return Daylight.brightness_at(_node) < HomeLamp.DARK_BELOW
		"outdoors": return player != null and Storeys.level_of(player, player.global_position) == 0 and District.building_at(player) == null
		"storey": return _get_storey(player)
		"horde":
			var horde := Horde.find(_node)
			return "quiet" if horde == null else ["quiet", "coming", "here"][horde.phase]
		"horde_hours":
			var horde := Horde.find(_node)
			return horde.get_hours_left() if horde != null else 0.0
		"crate": return _node.get_tree().get_nodes_in_group(&"ground_piles").any(func(pile: GroundPile) -> bool: return pile.kind == &"crate" and pile.is_unopened() and not pile.is_falling)
		"errand": return story != null and not Neighbour.get_errand(story).is_empty()
		"outside":
			var weather := Weather.find(_node)
			return weather.outdoor_temperature if weather != null else 0.0
	if player != null:
		match name:
			"his_food": return player.needs.satiety
			"his_water": return player.needs.hydration
			"his_health": return player.health.current
			"his_rest": return player.rest.value
	if home != null:
		match name:
			"home": return player != null and home.is_inside(player.global_position)
			"away": return player != null and not home.is_inside(player.global_position)
			"house": return home.get_temperature()
			"fire": return home.get_stove() != null and home.get_stove().is_burning
			"fire_hours": return home.get_stove().get_minutes_left() / 60.0 if home.get_stove() != null else 0.0
			"drawings": return home.drawings
			"broken_windows": return home.get_windows().filter(func(window: WindowPane) -> bool: return window.is_broken).size()
			"barrel": return home.water.water
			"barrel_ice": return home.water.snow
			"firewood": return _count(&"firewood")
			"bare_windows": return home.get_windows().filter(func(window: WindowPane) -> bool: return not window.is_boarded).size()
			"draught": return home.draught
			"soot": return home.get_stove().soot if home.get_stove() != null else 0.0
			"repairs": return home.get_work().filter(func(work: Work) -> bool: return work.deed == &"repair").size()
			"her_meals": return _count_meals(home)
			"zombies_around": return Population.count_near(_node, home.get_centre(), AROUND_M)
			"unbuilt": return Home.get_upgrades().filter(func(upgrade: HomeUpgrade) -> bool: return home.can_reach(upgrade)).size()
			"books_unread": return LessonProperties.get_all().filter(func(book: ItemDefinition) -> bool: return player != null and book.id not in player.deeds.lessons and _count(book.id) > 0).size()
			"worn": return Crafting.get_mending(player).size() if player != null else 0
			"food_days": return _get_food_days(home, player)
	if sister != null:
		match name:
			"her_food": return sister.needs.satiety
			"her_warmth": return sister.needs.warmth
			"her_health": return sister.needs.health
			"her_joy": return sister.needs.joy
			"her_happy": return int(sister.needs.joy >= HAPPY_AGAIN)
			"her_fear": return sister.needs.fear
			"her_energy": return sister.needs.energy
			"her_illness": return sister.needs.illness
			"bond": return sister.needs.bond
			"alone_hours": return sister.needs.hours_alone
			"zombies_near": return sister.senses.zombies_near
			"asleep": return sister.needs.is_asleep
			"he_stays": return sister.company.stays_for
			"he_rests": return sister.company.is_he_resting()
			"he_does": return sister.company.get_his_work()
			"doing": return String(sister.mind.activity.id) if sister.mind.activity != null else ""
	return 0


## True if get_value() knows the name. For the tests.
static func is_known(name: String) -> bool:
	const NAMES: Array[String] = ["hour", "day", "part", "chapter", "storm", "outside", "weather", "dark", "outdoors", "storey", "horde", "horde_hours", "crate", "errand", "home", "away", "alone_hours", "house", "fire", "fire_hours", "zombies_near",
		"her_food", "her_warmth", "her_health", "her_joy", "her_fear", "her_energy", "her_illness", "bond", "doing", "asleep",
		"his_food", "his_water", "his_health", "his_rest", "food_days", "firewood", "drawings", "broken_windows", "repairs", "unbuilt", "books_unread", "worn", "her_happy", "her_meals", "zombies_around", "he_stays", "he_rests", "he_does",
		"winter_in", "winter", "season", "shut_in", "held", "thaw_in", "awake", "portions", "barrel", "barrel_ice", "bare_windows", "draught", "soot"]
	const LISTS: Array[String] = ["flag", "count", "has", "built", "door", "gift", "moment", "since", "note", "days", "deed", "today", "skill", "ready"]
	return name in NAMES or name.get_slice(".", 0) in LISTS and name.contains(".")


## As one counts them there: 1 is the ground floor.
func _get_storey(player: Player) -> int:
	var storeys := Storeys.find(_node)
	if player == null or storeys == null:
		return 0
	return storeys.level + 1 if storeys.level > 0 or District.building_at(player) == storeys.get_block() else 0


func _get_from_list(list: String, id: StringName) -> Variant:
	match list:
		"flag":
			var story := Story.find(_node)
			return story != null and story.has_flag(id)
		"count":
			var story := Story.find(_node)
			return story.get_count(id) if story != null else 0
		"has":
			return _count(id)
		"ready":
			return 100.0 * (Readiness.get_total(Readiness.get_parts(_node)) if id == &"all" else Readiness.get_part(_node, id).share)
		"note":
			var player := _node.get_tree().get_first_node_in_group(&"player") as Player
			return player != null and String(id) in player.notes_read
		"deed", "today", "skill":
			var player := _node.get_tree().get_first_node_in_group(&"player") as Player
			if player == null:
				return 0
			return player.deeds.get_total(id) if list == "deed" else player.deeds.get_today(id) if list == "today" else player.skills.get_level(id)
		"days":
			var story := Story.find(_node)
			var clock := GameClock.find(_node)
			return clock.day - story.marks[id] if story != null and clock != null and story.marks.has(id) else -1
		"built":
			var home := Home.find(_node)
			return home.get_level(id) if home != null else 0
		"door":
			var home := Home.find(_node)
			for door in home.get_doors() if home != null else [] as Array[Door]:
				if home.get_door_name(door) == String(id):
					return door.health.current / door.health.maximum
			return 0.0
	var sister := Sister.find(_node)
	if sister == null:
		return 0
	match list:
		"gift": return id in sister.gifts
		"moment": return sister.moments.get(id, 0)
		"since": return minf(sister.get_hours_since(id), 9999.0)
	return 0


## In the bag, and in all cupboards wherever he is: one knows what one has at home.
func _count(id: StringName) -> int:
	var player := _node.get_tree().get_first_node_in_group(&"player") as Player
	var home := Home.find(_node)
	return (player.inventory.grid.count_of(id) if player != null else 0) + (home.get_stores().count(id) if home != null else 0)


## Portions in the cupboards that need no stove and no brother.
func _count_meals(home: Home) -> int:
	var sum := 0
	for grid in home.get_stores().grids:
		for stack in grid.stacks:
			sum += stack.count if SisterMind.is_meal(stack.item) else 0
	return sum


## How many days the food in the house and in the bag lasts for both of them.
func _get_food_days(home: Home, player: Player) -> float:
	var stores := home.get_stores()
	if player != null:
		stores.grids.append(player.inventory.grid)
	return Readiness.get_food_left(home, stores)


static func get_food_days(stores: Stores) -> float:
	var sum := 0.0
	for grid in stores.grids:
		for stack in grid.stacks:
			var food := stack.item.find(ConsumableProperties) as ConsumableProperties
			if food != null:
				sum += maxf(food.satiety, 0.0) * stack.count
	var settings := SandboxSettings.active
	if settings.needs_rate <= 0.0:
		return 99.0
	# Who sleeps for a third of the day needs less.
	return sum / (settings.day_minutes * settings.needs_rate * SisterNeeds.MAXIMUM * 0.82 * (1.0 / NeedsComponent.SATIETY_MINUTES + 1.0 / SisterNeeds.SATIETY_MINUTES))
