class_name Story
extends Node
## Remembers what has happened and lets the story go on: chapters begin, thoughts come and
## go, small things happen. It gives reasons; it never locks anything. What is told is in
## data/story, how it is shown is up to the interface.

## Somebody says something in passing. `who` is "her", "him" or "radio".
signal remarked(who: StringName, text_key: String)
## A conversation, something one looked at, the radio.
signal told(line: DialogueLine, title: String)
signal chapter_began(chapter: StoryBook.Chapter)
signal objective_added(objective: StoryBook.Objective)
## Only for what was on his mind before; what was done already is nothing new.
signal objective_done(objective: StoryBook.Objective)
signal noticed(text_key: String, level: Condition.Level)
signal note_found(text_key: String)
## Something in the world has to change: see Main._on_story_effect().
signal effect_wanted(name: String, value: String)
## A title and its pages, over everything else.
signal card_wanted(title: String, pages: Array[String])

## Game minutes between two looks at how things stand.
const LOOK_MINUTES := 5.0

## 0 = the prologue has not been shown.
var chapter := 0
var flags: Dictionary[StringName, bool] = {}
var counts: Dictionary[StringName, int] = {}
## Name -> day on which it was. See Facts "days.<mark>".
var marks: Dictionary[StringName, int] = {}
## Objective ID -> whether it is done. Those that never came up are missing.
var objectives: Dictionary[StringName, bool] = {}
## Event ID -> game minutes at which it last happened.
var happened: Dictionary[StringName, float] = {}
var book := DialogueBook.new()
var rng := RandomNumberGenerator.new()
## Nothing happens by itself, as in tests about something else.
var is_paused := false

var _until_look := 0.0


func _ready() -> void:
	add_to_group(&"story")
	rng.randomize()
	book.rng.randomize()
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)


## The story of the running session, or null, as in small tests.
static func find(node: Node) -> Story:
	return node.get_tree().get_first_node_in_group(&"story") as Story


func get_minutes() -> float:
	var clock := GameClock.find(self)
	return clock.minutes if clock != null else 0.0


# --- memory -------------------------------------------------------------------------------------

func has_flag(id: StringName) -> bool:
	return flags.get(id, false)


func set_flag(id: StringName, value := true) -> void:
	if has_flag(id) == value:
		return
	flags[id] = value
	for part: UpgradePart in get_tree().get_nodes_in_group(&"upgrade_parts"):
		if part.upgrade == id:
			part.show_level(int(value))
	_until_look = 0.0


func get_count(id: StringName) -> int:
	return counts.get(id, 0)


func add(id: StringName, number := 1) -> void:
	counts[id] = get_count(id) + number
	_until_look = 0.0


# --- telling ------------------------------------------------------------------------------------

## A line about `topic` for a panel, or null if there is nothing to say.
func tell(topic: StringName, title := "") -> DialogueLine:
	var line := book.pick(topic, Facts.of(self), get_minutes())
	if line != null:
		book.remember(line, get_minutes())
		run(line.does)
		told.emit(line, title)
	return line


## Something said in passing. Silent if everything about it was said not long ago.
func remark(topic: StringName) -> bool:
	var line := book.pick(topic, Facts.of(self), get_minutes(), false)
	if line == null:
		return false
	book.remember(line, get_minutes())
	run(line.does)
	for text in line.texts:
		remarked.emit(&"her" if text.begins_with("HER_") else &"radio" if text.begins_with("RADIO_") else &"him", text)
	return true


## He looks at something in the house.
func look_at(memento: Memento, _by: Player) -> void:
	set_flag(StringName("looked_" + memento.id))
	add(StringName("look_" + memento.id))
	if memento.id == &"radio":
		_listen(memento)
	else:
		tell(StringName("look_" + memento.id), memento.name_key)


## Silence, music and voices. A battery lasts for a few of them, unless it runs on those of the house.
func _listen(radio: Memento) -> void:
	const PROGRAMMES_PER_BATTERY := 4
	var home := Home.find(self)
	var has_current := home != null and home.get_value(&"current") > 0.0
	if get_count(&"radio_power") <= 0 and not has_current:
		var stores := Stores.around(get_tree().get_first_node_in_group(&"player") as Player)
		if not stores.take(&"battery"):
			tell(&"radio_dead", radio.name_key)
			return
		add(&"radio_power", PROGRAMMES_PER_BATTERY)
		noticed.emit("NOTICE_NEW_BATTERY", Condition.Level.FINE)
	if has_current:
		home.power.take(HomePower.RADIO)
	else:
		add(&"radio_power", -1)
	add(&"radio_heard")
	Sounds.play(&"radio_noise", radio.global_position, null, 0.0)
	tell(&"radio", radio.name_key)


## Lets things happen. Every entry is a name and what belongs to it:
##   flag <id>, unflag <id>, count <id> [n]   remember something
##   mark <id>                                remember the day
##   joy|fear|bond|energy|illness <n>         her feelings
##   moment <id>                              he took the time for something
##   remark <topic>                           somebody says something about it
##   note <key>                               one more page among his notes
##   card <id>                                a page of the story, see StoryBook
##   notice <key>                             a line on the screen
##   anything else                            the world, see `effect_wanted`, LongNight.WORDS, EventWork.WORDS
func run(does: Array[String]) -> void:
	for entry in does:
		var words := entry.split(" ", false)
		var value := words[1] if words.size() > 1 else ""
		var sister := Sister.find(self)
		match words[0]:
			"flag":
				set_flag(StringName(value))
			"unflag":
				set_flag(StringName(value), false)
			"count":
				add(StringName(value), int(words[2]) if words.size() > 2 else 1)
			"mark":
				marks[StringName(value)] = GameClock.find(self).day
			"remark":
				remark.call_deferred(StringName(value))
			"note":
				note_found.emit(value)
			"notice":
				noticed.emit(value, Condition.Level.FINE)
			"joy", "fear", "bond", "energy", "illness":
				if sister != null:
					_feel(sister, words[0], float(value))
			"moment":
				if sister != null:
					sister.remember_moment(StringName(value))
			"card":
				var pages: Array[String] = StoryBook.get_card(value)
				card_wanted.emit("CARD_" + value.to_upper(), pages)
			_:
				effect_wanted.emit(words[0], " ".join(words.slice(1)))


func _feel(sister: Sister, what: String, amount: float) -> void:
	match what:
		"joy": sister.needs.cheer(amount)
		"bond": sister.needs.trust(amount)
		"fear": sister.needs.fear = clampf(sister.needs.fear + amount, 0.0, SisterNeeds.MAXIMUM)
		"energy": sister.needs.energy = clampf(sister.needs.energy + amount, 0.0, SisterNeeds.MAXIMUM)
		"illness": sister.needs.illness = clampf(sister.needs.illness + amount, 0.0, SisterNeeds.MAXIMUM)
	sister.needs.refresh()


# --- going on -----------------------------------------------------------------------------------

## The first chapter, after the prologue. An old game without a story also starts here.
func begin() -> void:
	start_chapter(1)


func start_chapter(number: int) -> void:
	var next := StoryBook.find_chapter(number)
	if next == null:
		return
	chapter = number
	run(next.does)
	chapter_began.emit(next)
	_until_look = 0.0


## What is on his mind, the newest last. Without what is out of reach behind a door that stays shut.
func get_open_objectives() -> Array[StoryBook.Objective]:
	var season := Season.find(self)
	var is_in := season != null and season.is_shut_in()
	return StoryBook.get_objectives().filter(func(objective: StoryBook.Objective) -> bool:
		return objectives.has(objective.id) and not objectives[objective.id] and not (is_in and objective.is_outside))


func count_done(in_chapter: int) -> int:
	return StoryBook.get_objectives().filter(func(objective: StoryBook.Objective) -> bool: return objective.chapter == in_chapter and objectives.get(objective.id, false)).size()


func _on_ticked() -> void:
	_until_look -= GameClock.TICK_MINUTES
	if _until_look <= 0.0:
		_until_look = LOOK_MINUTES
		look(LOOK_MINUTES)


## `minutes` is how much time has passed since the last look.
func look(minutes: float) -> void:
	if is_paused or chapter == 0:
		return
	var facts := Facts.of(self)
	counts[&"done"] = count_done(chapter)
	for objective in StoryBook.get_objectives():
		if objective.chapter > chapter or objectives.get(objective.id, false):
			continue
		var was_on_his_mind := objectives.has(objective.id)
		var is_open := was_on_his_mind
		# What belongs to an earlier chapter and never came up does not come up any more, unless it lasts. 0 = any.
		if not is_open and (objective.chapter in [0, chapter] or objective.is_lasting) and Conditions.are_met(objective.when, facts):
			objectives[objective.id] = false
			is_open = true
			if not Conditions.are_met(objective.done, facts):
				objective_added.emit(objective)
		if is_open and Conditions.are_met(objective.done, facts):
			objectives[objective.id] = true
			run(objective.does)
			if was_on_his_mind:
				objective_done.emit(objective)
	counts[&"done"] = count_done(chapter)
	for event in StoryBook.get_events():
		if _is_due(event, minutes, facts):
			happened[event.id] = get_minutes()
			run(event.does)
	var chapters := StoryBook.get_chapters().duplicate()
	chapters.reverse()                           # the winter does not wait until he has read the others
	for next: StoryBook.Chapter in chapters:
		if next.number > chapter and (next.number == chapter + 1 or next.is_from_any) and Conditions.are_met(next.when, facts):
			start_chapter(next.number)
			return


func _is_due(event: StoryBook.Event, minutes: float, facts: Facts) -> bool:
	if happened.has(event.id) and (event.again_hours <= 0.0 or get_minutes() - happened[event.id] < event.again_hours * 60.0):
		return false
	if not Conditions.are_met(event.when, facts):
		return false
	return event.chance >= 1.0 or rng.randf() < 1.0 - pow(1.0 - event.chance, minutes / 60.0)


# --- saving -------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {chapter = chapter, flags = flags.duplicate(), counts = counts.duplicate(), marks = marks.duplicate(), objectives = objectives.duplicate(), happened = happened.duplicate(), said = book.save_state()}


## An empty state is the start of a new game.
func load_state(state: Dictionary) -> void:
	chapter = clampi(int(state.get("chapter", 0)), 0, StoryBook.get_chapters().size())
	flags.clear()
	counts.clear()
	marks.clear()
	objectives.clear()
	happened.clear()
	_until_look = 0.0
	for id: String in state.get("counts", {}):
		counts[StringName(id)] = int(state.counts[id])
	for id: String in state.get("marks", {}):
		marks[StringName(id)] = int(state.marks[id])
	for id: String in state.get("objectives", {}):
		objectives[StringName(id)] = bool(state.objectives[id])
	for id: String in state.get("happened", {}):
		happened[StringName(id)] = float(state.happened[id])
	book.load_state(state.get("said", {}))
	for id: String in state.get("flags", {}):
		set_flag(StringName(id), bool(state.flags[id]))
