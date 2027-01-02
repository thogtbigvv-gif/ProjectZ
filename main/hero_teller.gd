class_name HeroTeller
extends RefCounted
## Brings onto the screen what becomes of him: what he has learned, what he has set himself, and
## what goes through his head when nobody is with him. One for every session, as StoryTeller is
## for his sister and WorldTeller for the settlement.

## So many of the works that a book opens are named when he has read it.
const TOLD_OF_A_BOOK := 3
## So many minutes of the game after his last word he thinks aloud again.
const THINKS_EVERY := 75.0
## A fight is over when it has been quiet for so many real seconds, and counts from so many on.
const AFTER_FIGHT_SECONDS := 6.0
const FIGHT_FROM := 3
const HURT_FROM := 8.0
## A day with so many encounters is still in his bones the next morning.
const SORE_FROM := 3

var _main: Main
## -1 until the session stands: a saved game sets the clock after this has begun.
var _last_words := -1.0
var _felled := 0
## He has just searched something, and not only opened what he knows.
var _has_searched := false
var _fight := Timer.new()
var _day := 0
var _encounters := 0


func _init(main: Main) -> void:
	_main = main


func follow(player: Player) -> void:
	player.set_meta(&"hero_teller", self)        # lives as long as he does
	player.skills.learned.connect(_on_learned)
	player.item_use.used.connect(_on_read)
	_connect(_main.day_plan.planned, _on_planned)
	_connect(_main.day_plan.finished, func(entry: DayPlan.Entry) -> void:
		_main.notices.show_toast(_main.tr("NOTICE_PLAN_DONE") % entry.text))
	_begin_silence.call_deferred()
	_fight.one_shot = true
	_fight.wait_time = AFTER_FIGHT_SECONDS
	_fight.timeout.connect(_on_fight_over)
	player.add_child(_fight)
	player.melee.killed.connect(func(_zombie: Zombie) -> void:
		_felled += 1
		_fight.start())
	player.melee.weapon_broke.connect(func(_item: ItemDefinition) -> void: _think(&"weapon_broke"))
	player.health.damaged.connect(func(amount: float, source: Node2D) -> void:
		if source != null and amount >= HURT_FROM and player.is_alive():
			_think(&"hurt"))
	player.body_temperature.stage_changed.connect(func(stage: BodyTemperatureComponent.Stage) -> void:
		if stage == BodyTemperatureComponent.Stage.CHILLED or stage == BodyTemperatureComponent.Stage.COLD:
			_think(&"chilled"))
	player.rest.stage_changed.connect(func(stage: RestComponent.Stage) -> void:
		if stage == RestComponent.Stage.WORN_OUT:
			_think(&"worn_out"))
	player.container_opened.connect(func(container: LootContainer) -> void:
		if _has_searched and container.get_grid().stacks.is_empty():        # not what he has emptied himself
			_think(&"empty")
		elif _has_searched and container.refills > 0:
			_think(&"been_here")
		_has_searched = false)
	player.deeds.done.connect(func(deed: StringName, _amount: float) -> void:
		if deed == &"search":
			_has_searched = true
		elif deed == &"make":
			_think(&"made")
		elif deed == &"mend":
			_think(&"mended")
		elif deed == &"evade":
			_think(&"evaded")
		_encounters += int(deed == &"kill" or deed == &"faced"))
	_day = DeedsComponent.get_day(player)
	_connect(_main.clock.ticked, _on_ticked)


## Whoever has just come into the world does not think aloud at once.
func _begin_silence() -> void:
	if _last_words < 0.0:
		_last_words = _main.clock.minutes


func _think(topic: StringName) -> void:
	if not _main.story.is_paused and _main.story.remark(topic):
		_last_words = _main.clock.minutes


## Outdoors, on his own, with nobody after him and nothing else to read.
func _on_ticked() -> void:
	var player := _main.player
	if DeedsComponent.get_day(player) != _day and player.is_alive() and not player.sleep.is_active() and Condition.get_threat(player) == Shelter.Threat.NONE:
		_day = DeedsComponent.get_day(player)
		if _encounters >= SORE_FROM:
			_think(&"practised")
		_encounters = 0
	_begin_silence()
	if _main.clock.minutes - _last_words < THINKS_EVERY or not player.is_alive() or player.sleep.is_active() or player.is_crouching or _main.is_reading():
		return
	if District.building_at(player) == null and Condition.get_threat(player) == Shelter.Threat.NONE:
		_think(&"alone")


func _on_fight_over() -> void:
	if _felled >= FIGHT_FROM and Condition.get_threat(_main.player) != Shelter.Threat.HUNTED:
		_think(&"after_fight")
	_felled = 0


## To things that outlive the session, without leaving anything behind.
func _connect(source: Signal, target: Callable) -> void:
	source.connect(target)
	_main.player.tree_exiting.connect(func() -> void: source.disconnect(target))


func _on_planned(entries: Array[DayPlan.Entry]) -> void:
	_main.notices.show_toast(_main.tr("NOTICE_PLANS") % ", ".join(PackedStringArray(entries.map(func(entry: DayPlan.Entry) -> String: return entry.text))))


## What a book is good for, as long as there is something of it to be built.
func _on_read(item: ItemDefinition) -> void:
	var home := Home.find(_main)
	var opened := home.get_opened_by(item.id) if home != null and item.find(LessonProperties) != null else PackedStringArray()
	if not opened.is_empty():
		var more := opened.size() - TOLD_OF_A_BOOK
		_main.notices.show_toast(_main.tr("NOTICE_BOOK_OPENS") % ", ".join(opened.slice(0, TOLD_OF_A_BOOK)) + (" +%d" % more if more > 0 else ""))


func _on_learned(skill: Skill, level: int) -> void:
	_main.notices.show_toast(_main.tr("NOTICE_LEARNED") % [_main.tr(skill.name_key), level])
	_main.story.remark(StringName("learned_" + skill.id))
