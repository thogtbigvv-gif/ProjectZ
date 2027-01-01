class_name RacePanel
extends WorldPanel
## The game with the ankle bones, between him and Nomin. See HorseRace for the rules. It keeps to
## the side, so that one sees the two of them sit there.

enum Phase { HIS_TURN, ROLL, MOVE, HER_TURN, OVER }

const SIDES: Array[Texture2D] = [preload("res://assets/prototype/ui/together/bone_horse.png"), preload("res://assets/prototype/ui/together/bone_camel.png"),
	preload("res://assets/prototype/ui/together/bone_sheep.png"), preload("res://assets/prototype/ui/together/bone_goat.png")]
const SIDE_KEYS: Array[String] = ["SHAGAI_HORSE", "SHAGAI_CAMEL", "SHAGAI_SHEEP", "SHAGAI_GOAT"]
const WIDTH_PC := 250.0
const WIDTH_TOUCH := 320.0
const ROLL_SECONDS := 0.55
const TUMBLE_SECONDS := 0.07
const HER_SECONDS := 0.9
## From here on a throw is worth a word.
const GOOD_THROW := 2
const FACES: Dictionary[StringName, StringName] = {&"race_start": &"happy", &"race_her_good": &"laugh", &"race_her_none": &"calm", &"race_his_good": &"afraid", &"race_his_none": &"cheeky",
	&"race_won": &"laugh", &"race_lost": &"calm", &"race_let": &"cheeky"}

var race: HorseRace

var _phase := Phase.OVER
var _left := 0.0
var _until_tumble := 0.0
var _horses := 0
var _thrower := HorseRace.Who.HER
var _care: SisterCare
var _bones: Array[TextureRect] = []
var _names: Array[Label] = []

@onready var _face: SisterFace = %Face
@onready var _speech: Label = %Speech
@onready var _track: RaceTrack = %Track
@onready var _throws: HBoxContainer = %Bones
@onready var _throw: Button = %Throw
@onready var _gently: Button = %Gently


func _ready() -> void:
	super()
	for _i in HorseRace.BONES:
		var place := VBoxContainer.new()
		place.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bone := TextureRect.new()
		bone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bone.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		bone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place.add_child(bone)
		place.add_child(label)
		_throws.add_child(place)
		_bones.append(bone)
		_names.append(label)
	_throw.pressed.connect(_on_throw)
	_gently.pressed.connect(func() -> void:
		if _phase == Phase.OVER:
			close()
		else:
			throw_bones(true))


func set_touch(enabled: bool) -> void:
	_speech.custom_minimum_size.x = (WIDTH_TOUCH if enabled else WIDTH_PC) - SisterFace.CELL * (2 if enabled else 1)
	_face.set_size_factor(2 if enabled else 1)
	_track.set_touch(enabled)
	super(enabled)


func open(sister: Sister) -> void:
	_care = SisterCare.new(sister, _player)
	if not _care.sit_down_to_play():
		return
	_start()
	_open_at(sister)


## What one can do: throw, or throw so badly that she gets ahead.
func throw_bones(is_held_back := false) -> void:
	if _phase == Phase.HIS_TURN:
		_roll(is_held_back)


func get_phase() -> Phase:
	return _phase


func get_speech() -> String:
	return _speech.text


func _start() -> void:
	race = HorseRace.new()
	_track.show_steps(race.steps, true)
	for i in _bones.size():
		_show_bone(i, i as HorseRace.Fall)
		_names[i].modulate = UiStyle.DIM
	_say(&"race_start")
	_wait(Phase.HER_TURN, HER_SECONDS * 1.6)


func _on_throw() -> void:
	if _phase == Phase.OVER:
		_start()
		_refresh()
	else:
		throw_bones()


func _process(delta: float) -> void:
	super(delta)
	if not is_open():
		return
	if not _care.sister.hold.is_active():        # one of them got up
		close()
		return
	_left -= delta
	match _phase:
		Phase.HER_TURN:
			if _left <= 0.0:
				_roll(false)
		Phase.ROLL:
			_until_tumble -= delta
			if _left <= 0.0:
				_land()
			elif _until_tumble <= 0.0:
				_until_tumble = TUMBLE_SECONDS
				for i in _bones.size():
					_show_bone(i, randi() % SIDES.size() as HorseRace.Fall, false)
		Phase.MOVE:
			if _left <= 0.0 and not _track.is_moving():
				_go_on()


func _roll(is_held_back: bool) -> void:
	_thrower = race.turn
	_horses = race.throw(is_held_back)
	_until_tumble = 0.0
	Sounds.play(&"bones", _player.global_position, _player, 0.0)
	_wait(Phase.ROLL, ROLL_SECONDS)


func _land() -> void:
	for i in _bones.size():
		_show_bone(i, race.thrown[i])
	_track.show_steps(race.steps)
	if not race.is_over() and (_horses == 0 or _horses >= GOOD_THROW):
		_say(StringName("race_%s_%s" % ["his" if _thrower == HorseRace.Who.HIM else "her", "none" if _horses == 0 else "good"]))
	_wait(Phase.MOVE, 0.5)


func _go_on() -> void:
	if race.is_over():
		_say(_care.finish_race(race))
		_wait(Phase.OVER, 0.0)
	elif race.turn == HorseRace.Who.HER:
		_wait(Phase.HER_TURN, HER_SECONDS)
	else:
		_wait(Phase.HIS_TURN, 0.0)


func _wait(phase: Phase, for_seconds: float) -> void:
	_phase = phase
	_left = for_seconds
	_refresh()


func _refresh() -> void:
	if _head != null:
		_head.title = tr("RACE_TITLE")
	var is_over := _phase == Phase.OVER
	_throw.text = tr("RACE_AGAIN" if is_over else "RACE_THROW")
	_gently.text = tr("RACE_ENOUGH" if is_over else "RACE_GENTLY")
	_throw.disabled = not is_over and _phase != Phase.HIS_TURN
	_gently.disabled = _throw.disabled


func _show_bone(place: int, side: HorseRace.Fall, is_named := true) -> void:
	_bones[place].texture = SIDES[side]
	_names[place].text = tr(SIDE_KEYS[side]) if is_named else " "
	_names[place].modulate = UiStyle.WARN if side == HorseRace.Fall.HORSE else UiStyle.DIM


## Silent if everything about it was said a moment ago.
func _say(topic: StringName) -> void:
	var line := _care.pick_words(topic)
	if line == null:
		return
	_speech.text = tr(line.texts[0])
	_face.expression = FACES[topic]
	_face.speak(_speech.text)
	_shrink()


## "E" throws, as it goes on with a talk.
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed(&"interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _phase != Phase.OVER:
			throw_bones()
