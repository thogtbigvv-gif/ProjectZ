class_name DeedsComponent
extends Node
## Keeps count of what he does, in all and since this morning: steps, blows, cupboards, pots of
## soup. What he learns from it is in SkillsComponent, what it means for the day in DayPlan.
## Whoever does the thing reports it, except for what the body says anyway, see watch().

signal done(deed: StringName, amount: float)

## A new day begins when it gets light, not at midnight.
const DAY_BEGINS_HOUR := 5.0
## Everything that is counted. For the tests, and so that nobody counts what does not exist.
const ALL: Array[StringName] = [&"walk", &"run", &"sneak", &"hit", &"kill", &"ambush", &"dodge", &"evade", &"faced", &"chop", &"search", &"crate", &"salvage", &"open_door",
	&"build", &"repair", &"make", &"mend", &"take_apart", &"cook", &"feed", &"moment", &"heal", &"gift", &"hare", &"errand", &"horde", &"storm_hours", &"home_by_dark",
	&"taught_endurance", &"taught_fight", &"taught_quiet", &"taught_search", &"taught_craft", &"taught_care"]

const STORM_WIND := 0.6

var totals: Dictionary[StringName, float] = {}
var today: Dictionary[StringName, float] = {}
## Item IDs of the books he has read.
var lessons: Array[StringName] = []

var _day := 0
var _was_light := false


## Counts what his own components tell. Called once by the player.
func watch(player: Player) -> void:
	player.melee.struck.connect(func(targets: int, _is_critical: bool) -> void:
		if targets > 0:
			add(&"hit", targets))
	player.melee.killed.connect(func(_zombie: Zombie) -> void: add(&"kill"))
	player.melee.ambushed.connect(add.bind(&"ambush"))
	player.melee.felled.connect(func(thing: Breakable) -> void: add(&"salvage" if thing.is_metal else &"chop", thing.yields.get(&"firewood", 1)))
	player.item_use.used.connect(func(item: ItemDefinition) -> void:
		var help := item.find(ConsumableProperties) as ConsumableProperties
		if help != null and help.health > 0.0 and item.category == ItemDefinition.Category.MEDICAL:
			add(&"heal"))
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked.bind(player))


## Out in a storm, or at home when it gets dark.
func _on_ticked(player: Player) -> void:
	var daylight := get_tree().get_first_node_in_group(&"daylight") as Daylight
	var is_light := daylight != null and daylight.is_day()
	if _was_light and not is_light and player.is_alive() and Home.find(self) != null and Home.find(self).is_inside(player.global_position):
		add(&"home_by_dark")
	_was_light = is_light
	var weather := Weather.find(self)
	if weather != null and weather.wind > STORM_WIND and player.is_alive() and District.building_at(player) == null:
		add(&"storm_hours", GameClock.TICK_MINUTES / 60.0)


func add(deed: StringName, amount := 1.0) -> void:
	assert(deed in ALL, "nobody counts " + deed)
	_turn_page()
	totals[deed] = totals.get(deed, 0.0) + amount
	today[deed] = today.get(deed, 0.0) + amount
	done.emit(deed, amount)


## Nobody learns the same thing twice.
func learn(book: ItemDefinition) -> void:
	var lesson := book.find(LessonProperties) as LessonProperties
	if book.id not in lessons:
		lessons.append(book.id)
		add(StringName("taught_" + lesson.skill), lesson.points)


func get_total(deed: StringName) -> float:
	return totals.get(deed, 0.0)


func get_today(deed: StringName) -> float:
	_turn_page()
	return today.get(deed, 0.0)


## The day that is running, counted from one morning to the next.
static func get_day(node: Node) -> int:
	var clock := GameClock.find(node)
	return floori((clock.minutes / 60.0 - DAY_BEGINS_HOUR) / 24.0) + 1 if clock != null else 0


func _turn_page() -> void:
	var day := get_day(self)
	if day != _day:
		_day = day
		today.clear()


func save_state() -> Dictionary:
	_turn_page()
	return {day = _day, totals = totals.duplicate(), today = today.duplicate(), lessons = lessons.duplicate()}


func load_state(state: Dictionary) -> void:
	_day = int(state.get("day", 0))
	_load(totals, state.get("totals", {}))
	_load(today, state.get("today", {}))
	lessons.clear()
	for id: Variant in state.get("lessons", []):
		lessons.append(StringName(str(id)))


static func _load(deeds: Dictionary[StringName, float], saved: Variant) -> void:
	deeds.clear()
	for id: String in saved if saved is Dictionary else {}:
		if StringName(id) in ALL:
			deeds[StringName(id)] = float(saved[id])
