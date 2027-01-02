class_name LongNight
extends Node
## The days behind the shut door. Chapter 1 ends when he shuts it, chapter 2 when it can be opened
## again. In between there is only what was brought into the house.
##
## What happens and when is told in data/story (events "night_…", lines "trial_…"); this knows how
## to do it, and what it costs to have prepared badly. Nothing here ends a game by itself: whatever
## goes wrong leaves time to do something about it, and how much there is to do it with depends on
## the week before.

## The door is shut. `parts` are those of Readiness, as they were at that moment.
signal shut_in(parts: Array[Readiness.Part])
signal thawed(outcome: StringName)

## Chapters of the story that begin with it, see data/story/story.json.
const CHAPTER_SHUT := 6
const CHAPTER_THAW := 7
## Whoever does not run about all day needs less.
const QUIET_LIFE := 0.75
## Hunger takes weeks to kill somebody who lies under blankets, not minutes. So much is left of the harm
## it does, and of the harm of the cold, which comes more slowly to somebody who can move about indoors.
const SLOW_STARVING := 0.12
const SLOW_STARVING_HER := 0.3
const SLOW_FREEZING_HER := 0.3
const SLOW_ILLNESS_HER := 0.4
## Mood lost per hour on half a portion.
const GRUDGE := 0.6
## A door that was never mended lets the snow in through its gap.
const GAP := 0.15
## Taking snow lets the cold into the entrance.
const SNOW_CHILL := 5.0
const SNOW_SECONDS := 3.0
const SNOW_REACH_M := 1.6
## What the neighbour has to spare, by what is missing most: [item, number].
const BASKET: Dictionary[StringName, Array] = {&"food": [&"borts", 5], &"firewood": [&"coal", 4], &"supplies": [&"painkillers", 2]}
## Words of the story that are done here, see Story.run().
const WORDS: Array[String] = ["shut", "thaw", "tell", "draught", "spoil", "portions", "his", "her", "burst", "basket", "visitor", "chill"]
const LOOK_SECONDS := 0.4
## A question that he walked away from comes back after so many seconds.
const ASK_AGAIN_SECONDS := 10.0
## These stand in `to_tell` as well, so that they wait for the end of the talk in which they were decided.
const SHUT := &"do_shut"
const THAW := &"do_thaw"
## Eaten, not melted: [water, degrees of the body].
const SNOW_IN_MOUTH := Vector2(18.0, -0.8)
## Nobody is told anything in the middle of a fight.
const DANGER_M := 14.0

## Readiness.Part.id -> share, from 0 to 1, when the door was shut. Empty before.
var verdict: Dictionary[StringName, float] = {}
## How much they eat of what they would like to.
var his_portion := 1.0
var her_portion := 1.0
## Topics that he has to be told about as soon as he can listen.
var to_tell: Array[StringName] = []

## What he has been asked and has not answered yet.
var _asked: StringName = &""
var _main: Main
var _look_left := 0.0
var _door: Door
var _starving := 0.0
var _starving_her := 0.0
var _freezing_her := 0.0
var _illness_her := 0.0

@onready var season := Season.find(self)


func _ready() -> void:
	add_to_group(&"long_night")
	if season != null:
		season.phase_changed.connect(func(_phase: Season.Phase) -> void: refresh())


static func find(node: Node) -> LongNight:
	return node.get_tree().get_first_node_in_group(&"long_night") as LongNight


## True for somebody who stands at the door with the snow behind it.
static func is_at_the_snow(who: Node2D) -> bool:
	var season_now := Season.find(who)
	if season_now == null or not season_now.is_shut_in():
		return false
	var home := Home.find(who)
	var door := home.get_front_door() if home != null else null
	return door != null and door.is_snowed and Iso.distance(door.get_centre(), who.global_position) < SNOW_REACH_M


## A new session, once everybody is there. Before anything is loaded.
func bind(main: Main) -> void:
	_main = main
	_door = null
	_asked = &""
	_starving = main.player.needs.starving_damage_per_minute
	if is_instance_valid(main.sister):
		_starving_her = main.sister.needs.starving_damage
		_freezing_her = main.sister.needs.freezing_damage
		_illness_her = main.sister.needs.illness_damage
	var home := Home.find(main)
	if home != null:
		_door = home.get_front_door()
		_door.snow_wanted.connect(_take_snow)


## Listens to the story. Once, by Main.
func listen(story: Story, clock: GameClock, talk: TalkPanel) -> void:
	talk.answered.connect(func(_line: DialogueLine) -> void: _asked = &"")
	story.effect_wanted.connect(func(word: String, value: String) -> void:
		if word in WORDS:
			_do(word, value.split(" ", false)))
	clock.ticked.connect(_on_ticked)


func _process(delta: float) -> void:
	_look_left -= delta
	if not _asked.is_empty() and _main != null and not _main.talk_panel.is_open():
		to_tell.push_front(_asked)
		_asked = &""
		_look_left = ASK_AGAIN_SECONDS
	if _look_left > 0.0 or to_tell.is_empty() or _main == null:
		return
	_look_left = LOOK_SECONDS
	if not is_instance_valid(_main.player) or not _main.player.is_alive():
		return
	if _main.player.sleep.is_active():
		_main.player.sleep.wake("WOKE_HOUSE")
	elif _can_listen():
		_go_on(to_tell.pop_front())


func _go_on(topic: StringName) -> void:
	match topic:
		SHUT: shut()
		THAW: thaw()
		_:
			var line := _main.story.tell(topic, "LONG_NIGHT")
			if line != null and not line.choices.is_empty():
				_asked = topic


func _can_listen() -> bool:
	var player := _main.player
	return not _main.is_reading() and not player.interaction.is_active() and not player.task.is_busy() and player.is_free() \
			and Home.find(self).is_inside(player.global_position) and Shelter.get_threat(player, DANGER_M) != Shelter.Threat.HUNTED


# --- what the story asks for --------------------------------------------------------------------------

func _do(word: String, values: PackedStringArray) -> void:
	var home := Home.find(self)
	match word:
		"shut": to_tell.push_front(SHUT)
		"thaw": to_tell.push_front(THAW)
		"tell":
			if StringName(values[0]) not in to_tell:
				to_tell.append(StringName(values[0]))
		"draught": home.set_draught(maxf(home.draught, float(values[0])))
		"spoil": _spoil(home, float(values[0]))
		"portions":
			his_portion = float(values[0])
			her_portion = float(values[1])
			refresh()
		"his": _change_him(values[0], float(values[1]))
		"her":
			var needs := _main.sister.needs
			if values[0] == "satiety":
				needs.satiety = clampf(needs.satiety + float(values[1]), 0.0, SisterNeeds.MAXIMUM)
			elif values[0] == "warmth":
				needs.warmth = clampf(needs.warmth + float(values[1]), 0.0, SisterNeeds.MAXIMUM)
			needs.refresh()
		"burst": _burst(home)
		"basket": _pull_basket()
		"visitor": _main.home_watch.send()
		"chill":
			var climate := home.building.get_climate()
			for i in climate.temperatures.size():
				climate.temperatures[i] -= float(values[0])


func _change_him(what: String, amount: float) -> void:
	var player := _main.player
	match what:
		"rest": player.rest.refresh_by(amount) if amount > 0.0 else player.rest.set_value(player.rest.value + amount)
		"warmth": player.body_temperature.set_value(player.body_temperature.value + amount)
		"satiety": player.needs.satiety = clampf(player.needs.satiety + amount, 0.0, NeedsComponent.MAXIMUM)
		"health":                                   # a bruise, never the end
			if amount > 0.0:
				player.health.heal(amount)
			else:
				player.health.take_damage(minf(-amount, maxf(player.health.current - 5.0, 0.0)))


## The end of chapter 1. From now on there is only the house.
func shut() -> void:
	if season.is_shut_in():
		return
	var parts := Readiness.get_parts(self)
	verdict.clear()
	for part in parts:
		verdict[part.id] = part.share
	season.shut()
	var home := Home.find(self)
	if _main.horde.phase != Horde.Phase.QUIET:
		_main.horde.load_state({})
	for zombie: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if zombie.building == null and zombie.state_id not in Zombie.HUNTING:
			_main.population.send_away(zombie)
	if home.get_level(&"door") <= 0 or _door.is_broken:
		home.set_draught(maxf(home.draught, GAP))
	if _door.is_broken:                          # whatever there is of it, and the table in front
		_door.repair()
	refresh()
	Sounds.play(&"door_bolt", _door.get_centre(), null, 0.0)
	shut_in.emit(parts)
	_main.story.look(0.0)                        # the next chapter begins now and not in five minutes


## One can hear again. The door is dug free, and it is over.
func thaw() -> void:
	if not season.is_shut_in():
		return
	season.thaw()
	var outcome := get_outcome()
	_main.story.add(StringName("winter_" + outcome))
	his_portion = 1.0
	her_portion = 1.0
	Home.find(self).end_makeshift()
	to_tell.clear()
	refresh()
	thawed.emit(outcome)
	_main.story.look(0.0)


## How they have come through it: "good", "fair" or "hard".
func get_outcome() -> StringName:
	var needs := _main.sister.needs
	var worst := minf(minf(needs.health, 100.0 - needs.illness), _main.player.health.current / _main.player.health.maximum * 100.0)
	return &"hard" if worst < 40.0 else &"good" if worst >= 70.0 and needs.joy >= 40.0 else &"fair"


## More pages for the title card of a chapter, already translated.
func get_pages(chapter: int) -> Array[String]:
	var pages: Array[String] = []
	if chapter == CHAPTER_SHUT and not verdict.is_empty():
		pages.append(get_verdict_text())
		pages.append("VERDICT_" + String(Readiness.get_word(get_verdict())).to_upper())
	elif chapter == CHAPTER_THAW:
		pages.append("THAW_" + String(get_outcome()).to_upper())
		pages.append("THAW_LAST")
	return pages


func get_verdict() -> float:
	var sum := 0.0
	for id in verdict:
		sum += verdict[id] * Readiness.WEIGHTS[id]
	return sum


## One line for each of the six: what it is and how it stands.
func get_verdict_text() -> String:
	var lines := PackedStringArray([tr("VERDICT_TITLE")])
	for id in Readiness.PARTS:
		if verdict.has(id):
			lines.append("%s: %s" % [tr("READY_" + String(id).to_upper()), tr("READY_WORD_" + String(Readiness.get_word(verdict[id])).to_upper())])
	return "\n".join(lines)


# --- what it does ------------------------------------------------------------------------------------

## Makes everybody what the season and the portions say. Also after loading.
func refresh() -> void:
	if _main == null or not is_instance_valid(_main.player):
		return
	var is_in := season.is_shut_in()
	var rate := SandboxSettings.active.needs_rate * (QUIET_LIFE if is_in else 1.0)
	var needs := _main.player.needs
	needs.rate = rate
	needs.appetite = his_portion if is_in else 1.0
	needs.starving_damage_per_minute = _starving * (SLOW_STARVING if is_in else 1.0)
	if is_instance_valid(_main.sister):
		var hers := _main.sister.needs
		hers.rate = rate * (her_portion if is_in else 1.0)
		hers.starving_damage = _starving_her * (SLOW_STARVING_HER if is_in else 1.0)
		var is_slow := season.is_great_cold()        # from the day it comes: she wears everything she has
		hers.illness_damage = _illness_her * (SLOW_ILLNESS_HER if is_slow else 1.0)
		hers.freezing_damage = _freezing_her * (SLOW_FREEZING_HER if is_slow else 1.0)
	if _door != null:
		_door.is_snowed = is_in


## Small portions last longer, and everybody feels it.
func _on_ticked() -> void:
	if _main == null or not season.is_shut_in() or not is_instance_valid(_main.sister) or _main.sister.needs.is_paused:
		return
	var hours := GameClock.TICK_MINUTES / 60.0
	if her_portion < 1.0:
		_main.sister.needs.joy = maxf(_main.sister.needs.joy - GRUDGE * (1.0 - her_portion) * 2.0 * hours, 0.0)
	if his_portion < 1.0 and not _main.player.rest.is_asleep:
		_main.player.rest.set_value(_main.player.rest.value - GRUDGE * 2.0 * (1.0 - his_portion) * hours)


## Something has been at the food: a share of what is not in tins.
func _spoil(home: Home, share: float) -> void:
	var loss := 0.0
	var food: Array[StringName] = []
	var stores := home.get_stores()
	for grid in stores.grids:
		for stack in grid.stacks:
			if stack.item.id in [&"flour", &"boortsog", &"borts", &"aaruul", &"instant_noodles", &"onion"]:
				loss += stack.count * share
				for _i in stack.count:
					food.append(stack.item.id)
	food.shuffle()
	var lost := mini(roundi(loss), food.size())
	for i in lost:
		stores.take(food[i])
	if lost > 0:
		_main.notices.show_toast(tr("NOTICE_SPOILED") % lost, Condition.Level.WARN)


## One of the windows without boards gives way to the wind.
func _burst(home: Home) -> void:
	for window in home.get_windows():
		if not window.is_broken and not window.is_boarded:
			window.receive_hit(1000.0, _main.sister)
			return


## Over the rope between the two houses. She knows what it means to run out of something.
func _pull_basket() -> void:
	var worst := &"food"
	for id in BASKET:
		if Readiness.get_part(self, id).share < Readiness.get_part(self, worst).share:
			worst = id
	_give(BASKET[worst][0], BASKET[worst][1])
	_main.notices.show_toast(tr("NOTICE_BASKET_ROPE") % ["%d x %s" % [BASKET[worst][1], tr(ItemDatabase.get_item(BASKET[worst][0]).name_key)]])


func _give(item: StringName, number: int) -> void:
	for _i in number:
		var stack := ItemDatabase.make(item)
		if not Stores.around(_main.player).put(stack):
			_main.player.item_use.left_over.emit(stack)


## All empty bottles at once, and a pail for the barrel: nobody wants to open that door more often than he has to.
func _take_snow(by: Node2D) -> void:
	if not by is Player:
		return
	var player := by as Player
	var tank := Home.find(self).water
	if Stores.around(player).count(&"empty_bottle") <= 0 and tank.get_free() < 1.0:
		player.begin_task("ACTION_TAKE_SNOW", SNOW_SECONDS, func() -> void:
			player.needs.hydration = minf(player.needs.hydration + SNOW_IN_MOUTH.x, NeedsComponent.MAXIMUM)
			player.body_temperature.set_value(player.body_temperature.value + SNOW_IN_MOUTH.y)
			player.noticed.emit("NOTICE_ATE_SNOW"), &"rustle", 1.1)
		return
	player.begin_task("ACTION_TAKE_SNOW", SNOW_SECONDS, func() -> void:
		var stores := Stores.around(player)
		var number := stores.count(&"empty_bottle")
		for _i in number:
			stores.take(&"empty_bottle")
		_give(&"snow_bottle", number)
		tank.add_snow(HomeWater.PAIL)
		var climate := Home.find(self).building.get_climate()
		var room := climate.get_room(player.global_position)
		if room != RoomClimate.OUTSIDE:
			climate.temperatures[room] -= SNOW_CHILL, &"rustle", 1.1)


# --- saved games ------------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	var waiting := to_tell.duplicate()
	if not _asked.is_empty():
		waiting.push_front(_asked)
	return {verdict = verdict.duplicate(), his = his_portion, her = her_portion, to_tell = waiting}


## An empty state is a new game, or one from before.
func load_state(state: Dictionary) -> void:
	verdict.clear()
	to_tell.clear()
	var saved: Dictionary = state.get("verdict", {})
	for id: String in saved:
		verdict[StringName(id)] = float(saved[id])
	for topic: String in state.get("to_tell", []):
		to_tell.append(StringName(topic))
	his_portion = clampf(float(state.get("his", 1.0)), 0.3, 1.0)
	her_portion = clampf(float(state.get("her", 1.0)), 0.3, 1.0)
	refresh()
