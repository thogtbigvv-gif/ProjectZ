class_name StoryTeller
extends RefCounted
## Brings what happens to the sister, the house and the story onto the screen, and what the
## story wants into the world. One for every session; Main only starts it.

## Below this distance one hears what she says.
const HEARD_M := 14.0
const NIGHTMARE_FEAR := 45.0
const LOOKS_BACK_SECONDS := 4.0
## Remarks after which a brother who is asleep wakes up.
const LOUD: Array[StringName] = [&"scared_intruder", &"nightmare", &"harmed"]

var _main: Main
var _sister: Sister
var _home: Home
var _new_objective: StoryBook.Objective
## The one that talked last. Nobody interrupts it.
var _is_urgent := false
## The last day that was told how it begins.
var _told_day := 1
## From the door to the moment in which he thinks of what he leaves behind.
var _on_the_way: Timer


func _init(main: Main) -> void:
	_main = main


func follow(sister: Sister, home: Home) -> void:
	_sister = sister
	_home = home
	sister.set_meta(&"teller", self)             # lives as long as she does
	sister.senses.startled.connect(_on_startled)
	sister.senses.brother_left.connect(func() -> void:
		_remark(&"left")
		sister.mind.see_him_off()
		_on_the_way.start())
	sister.senses.brother_came.connect(_on_brother_came)
	_on_the_way = Timer.new()
	_on_the_way.one_shot = true
	_on_the_way.wait_time = LOOKS_BACK_SECONDS
	_on_the_way.timeout.connect(_look_back)
	sister.add_child(_on_the_way)
	sister.needs.trouble_changed.connect(_on_trouble)
	sister.company.brother_looked_in.connect(_on_looked_in)
	sister.lookout.spotted.connect(_on_spotted)
	sister.mind.began.connect(func(activity: SisterActivity) -> void:
		if not activity.says.is_empty() and sister.senses.is_with_brother:
			_remark(activity.says))
	sister.mind.finished.connect(_on_finished)
	sister.harmed.connect(func() -> void: _remark(&"harmed", true))
	sister.died.connect(func() -> void:
		var pages: Array[String] = ["ENDING_1", "ENDING_2"]
		_main.end_story(pages))
	home.power.switched.connect(_on_power)
	home.built.connect(func(upgrade: HomeUpgrade) -> void:
		_main.notices.show_toast.call_deferred(_main.tr(upgrade.get_use_key(home.get_level(upgrade.id))))
		sister.needs.cheer(6.0)
		sister.needs.trust(2.0)
		_remark(&"built"))
	home.get_stove().burned_low.connect(_on_fire.bind(true))
	home.get_stove().went_out.connect(_on_fire.bind(false))
	_connect(_main.clock.ticked, _on_ticked)
	for door in home.get_outer_doors():
		door.failing.connect(func(by: Node2D) -> void:
			if by is Zombie:
				_warn_of("NOTICE_DOOR_FAILING", door, Condition.Level.WARN))
		door.broken.connect(_warn_of.bind("NOTICE_DOOR_BROKEN", door, Condition.Level.DANGER))
	for window in home.get_windows():
		window.failing.connect(func(_by: Node2D) -> void: _call_out("NOTICE_BOARDS_FAILING", Condition.Level.WARN))
		window.smashed.connect(_on_window_smashed)
		window.entered.connect(func(_who: Zombie) -> void: _call_out("NOTICE_IN_THE_WINDOW", Condition.Level.DANGER))
	for trap: Trap in _main.get_tree().get_nodes_in_group(&"traps"):
		_watch_trap(trap)
	_main.get_tree().node_added.connect(_on_node_added)
	sister.tree_exiting.connect(func() -> void: _main.get_tree().node_added.disconnect(_on_node_added))
	_connect(_main.story.remarked, _on_remarked)
	_connect(_main.story.effect_wanted, _on_effect)
	_connect(_main.story.note_found, func(key: String) -> void: _main.player.remember_note(key))
	_connect(_main.story.objective_added, func(objective: StoryBook.Objective) -> void:
		if _new_objective == null:
			_say_objective.call_deferred()
		_new_objective = objective)
	_connect(_main.story.objective_done, func(objective: StoryBook.Objective) -> void:
		_main.notices.show_toast(_main.tr("NOTICE_OFF_HIS_MIND") % _main.tr(objective.text)))
	_connect(_main.home_watch.visited, _on_visited)
	_connect(_main.home_watch.approached, _on_approached)
	_connect(_main.player.worked, func(_work: Work) -> void:
		if sister.company.is_helping():
			sister.needs.cheer(3.0)
			sister.needs.trust(1.0)
			_remark(&"helped_him"))
	_connect(_main.talk_panel.finished, _on_talk_finished)


## Of several at once only the last, which is also the one on the HUD. The menu has them all.
func _say_objective() -> void:
	if not _main.menu.visible:
		_main.notices.show_toast(_main.tr("NOTICE_ON_HIS_MIND") % _main.tr(_new_objective.text))
	_new_objective = null


## In the morning, or as soon as he is up: how things stand. Also when an old game goes on.
func _on_ticked() -> void:
	var daylight := _main.get_tree().get_first_node_in_group(&"daylight") as Daylight
	if _main.clock.day <= _told_day or _sister.needs.is_paused or not daylight.is_day() or _main.player.sleep.is_active() or not _main.player.is_alive():
		return
	_told_day = _main.clock.day
	var line := Condition.get_morning_line(_main.player, _home)
	_main.notices.show_toast(line.text, line.level)


## Whoever is awake in the house notices. She says it before it is too late.
func _on_fire(is_only_low: bool) -> void:
	if not _home.is_inside(_main.player.global_position):
		return
	if _main.player.sleep.mode in [SleepComponent.Mode.WAIT, SleepComponent.Mode.READ] and _main.season.is_great_cold():      # nobody watches the last log burn in this
		_main.player.sleep.wake("WOKE_FIRE")
	if _main.player.sleep.is_active():
		return
	if is_only_low:
		if not _sister.needs.is_asleep:
			_remark(&"fire_low")
	else:
		_main.notices.show_toast(_main.tr("NOTICE_FIRE_OUT"), Condition.Level.WARN)


func _warn_of(key: String, door: Door, level: Condition.Level) -> void:
	_call_out(key, level, _home.get_door_name(door))


## About a door or a window of theirs. He has to be there to hear it.
func _call_out(key: String, level: Condition.Level, what := "") -> void:
	if _home.is_in_yard(_main.player.global_position) or _home.is_inside(_main.player.global_position):
		_main.notices.show_toast(_main.tr(key) if what.is_empty() else _main.tr(key) % _main.tr(what), level)


## To things that outlive the session, without leaving anything behind.
func _connect(source: Signal, target: Callable) -> void:
	source.connect(target)
	_sister.tree_exiting.connect(func() -> void: source.disconnect(target))


## `is_urgent`: it cannot wait until somebody has finished a sentence.
func _remark(topic: StringName, is_urgent := false) -> void:
	if not _sister.needs.is_paused:
		_is_urgent = is_urgent
		_main.story.remark(topic)
		_is_urgent = false


func _on_remarked(who: StringName, text_key: String) -> void:
	if who == &"him":
		_main.speech.say(_main.player, _main.tr(text_key), _is_urgent)
	elif who == &"radio":
		_say_on_the_radio(text_key)
	elif Iso.distance(_sister.global_position, _main.player.global_position) < HEARD_M:
		_main.speech.say(_sister, _main.tr(text_key), _is_urgent)


## From the one that he can hear: father's at home, or that of the man on the fifth floor.
func _say_on_the_radio(text_key: String) -> void:
	for radio: Node2D in _main.get_tree().get_nodes_in_group(&"radios"):
		if Iso.distance(radio.global_position, _main.player.global_position) < HEARD_M:
			_main.speech.say(radio, _main.tr(text_key))
			return


func _on_startled(reason: StringName) -> void:
	if _sister.mind.get_urgent() == &"hide":     # nobody finishes a sentence now
		_main.break_off_talk()
	_remark(reason, true)
	if reason in LOUD:
		_main.player.sleep.wake("WOKE_SISTER")


## Every time he goes he leaves her alone: what is not in order at home, or why it is hard anyway.
func _look_back() -> void:
	var player := _main.player
	if not _sister.senses.is_with_brother and player.is_alive() and not player.sleep.is_active() and Condition.get_threat(player) == Shelter.Threat.NONE:
		_remark(&"leaving")


func _on_brother_came(hours: float) -> void:
	if hours < 0.4:
		return
	var needs := _sister.needs
	needs.welcome(hours)
	if needs.is_asleep:
		return
	if not _is_promise_due(hours):
		_remark(&"greet_late" if hours > SisterNeeds.LONG_HOURS else &"greet")
	elif _is_dark():
		_remark(&"promise_late")
	else:
		_remark(&"promise_kept")
	if _sister.mind.activity == null or _sister.mind.activity.id != &"hide":
		_sister.mind.begin(&"greet")


## He said that he would be back before dark, and went out that day.
func _is_promise_due(hours: float) -> bool:
	if not _main.story.has_flag(&"will_be_back"):
		return false
	var left_on := floori((_main.clock.minutes - hours * 60.0) / GameClock.MINUTES_PER_DAY) + 1
	if left_on == _main.story.marks.get(&"will_be_back", 0):
		return true
	_main.story.set_flag(&"will_be_back", false)  # that was another day
	return false


func _is_dark() -> bool:
	return Daylight.brightness_at(_sister) < HomeLamp.DARK_BELOW


## His face at the glass. Whoever is in bed or under it does not see it.
func _on_looked_in() -> void:
	var is_there := _sister.mind.activity == null or _sister.mind.activity.id != &"hide"
	if _sister.needs.is_asleep or not is_there or _sister.senses.has_intruder:
		return
	_sister.make_gesture(&"wave")
	_remark(&"looked_in")


## What she sees from the window, for him as long as he can hear her.
func _on_spotted(number: int, side: StringName) -> void:
	if not _sister.senses.is_with_brother or _main.player.sleep.is_active():
		return
	_remark(&"spotted")
	_main.story.add(&"spotted")
	var text := _main.tr("NOTICE_WATCH_ONE" if number == 1 else "NOTICE_WATCH_SOME")
	_main.notices.show_toast(text.format({number = number, where = _main.tr("SIDE_" + side.to_upper())}), Condition.Level.WARN)


func _on_window_smashed(by: Node2D) -> void:
	if by is Zombie:
		_main.story.set_flag(&"window_broke")
		_sister.senses.hear_window_break()


func _on_trouble(trouble: StringName, level: Condition.Level) -> void:
	if level == Condition.Level.FINE:
		return
	if level == Condition.Level.DANGER and _main.player.sleep.is_active() and _sister.senses.is_with_brother:
		_main.player.sleep.wake("WOKE_SISTER")
	if not _sister.needs.is_asleep and _sister.senses.is_with_brother:
		_remark(StringName("trouble_" + trouble))


func _on_finished(activity: SisterActivity) -> void:
	match activity.id:
		&"draw":
			_home.add_drawing()
			_remark(&"drawing_done")
		&"sweep", &"help":
			_main.story.add(&"helped")
			_sister.needs.trust(0.5)


func _on_visited(_zombie: Zombie) -> void:
	if _sister.senses.is_with_brother and not _sister.needs.is_asleep:
		_remark(&"visitor")


## He hears the bell in the house and in the yard, also in his sleep.
func _on_power(has_come_back: bool) -> void:
	_main.notices.show_toast(_main.tr("NOTICE_POWER_BACK" if has_come_back else "NOTICE_POWER_OUT"), Condition.Level.FINE if has_come_back else Condition.Level.WARN)


func _on_approached(_zombie: Zombie, side: StringName) -> void:
	var at := _main.player.global_position
	if not _home.is_inside(at) and not _home.is_in_yard(at):
		return
	_main.player.sleep.wake("WOKE_BELL")
	Sounds.play(&"lookout_bell", _home.get_centre(), null, 0.0)
	_main.notices.show_toast(_main.tr("NOTICE_BELL") % _main.tr("BELL_" + side.to_upper()), Condition.Level.WARN)


func _on_node_added(node: Node) -> void:
	if node is Trap:
		_watch_trap(node as Trap)


func _watch_trap(trap: Trap) -> void:
	trap.sprung.connect(func(_trap: Trap, _zombie: Zombie) -> void:
		if trap.kind != &"tins" or not _home.is_inside(_main.player.global_position):
			return
		_main.player.sleep.wake("WOKE_TINS")
		_main.notices.show_toast(_main.tr("NOTICE_TINS"), Condition.Level.WARN)
		if not _sister.needs.is_asleep:
			_remark(&"tins"))


func _on_talk_finished(line: DialogueLine) -> void:
	if line.topic != &"tale":
		return
	var care := SisterCare.new(_sister, _main.player)
	care.finish_story()
	if _sister.needs.energy < 35.0 or _sister.mind.is_bedtime():
		_main.story.remark(&"tale_end")
		_sister.mind.begin(&"sleep")
	else:
		_main.story.remark(&"tale_end")


## See Story.run() for the rest.
func _on_effect(effect: String, value: String) -> void:
	match effect:
		"storm":
			_main.weather.set_type(WeatherType.find(&"snowstorm"), float(value), false)
		"give":
			for _i in maxi(int(value.get_slice(" ", 1)) if value.contains(" ") else 1, 1):
				var stack := ItemDatabase.make(StringName(value.get_slice(" ", 0)))
				if not Stores.around(_main.player).put(stack):
					_main.player.item_use.left_over.emit(stack)
		"learn":
			var words := value.split(" ")
			_main.player.deeds.add(StringName("taught_" + words[0]), float(words[1]))
		"nightmare":
			_sister.needs.scare(NIGHTMARE_FEAR)
			_sister.mind.interrupt()
			_remark(&"nightmare")
			_main.player.sleep.wake("WOKE_SISTER")
