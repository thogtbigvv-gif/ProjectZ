extends Node2D
## Autoload "Sounds". The one way to make a sound in the world.
##
## play() lets the player hear a sound and reports it to NoiseBus in the same call, so
## that what the player hears and what zombies hear cannot drift apart. The report never
## depends on volume, free voices or a sound card.
##
## This node is the listener's head. Voices are placed around it in ground space, where
## up the screen is as far as across; screen pixels would make it twice as close.

## A sound got a voice, i.e. it is near enough to be heard.
signal played(event: SoundEvent, at: Vector2)

const VOICES := 24
const INTERFACE_VOICES := 3
const MUFFLED_BUS := &"Muffled"
## Sounds fall silent faster than in a straight line, but not as fast as in reality.
const FALLOFF := 1.7
const EXIT_MS := 120
const MUFFLE_CHECK_SECONDS := 0.25
## A ceiling counts as so many metres.
const FLOOR_M := 5.0
## A closed door must not muffle the knocking on itself.
const WALL_TOLERANCE_M := 0.6

## Whose ears the player hears with. Without one the world is silent, but zombies still hear.
var listener: Node2D

var _rng := RandomNumberGenerator.new()
var _voices: Array[Voice] = []
var _interface: Array[AudioStreamPlayer] = []
var _loops: Dictionary[int, Voice] = {}
var _last_played: Dictionary[StringName, int] = {}
var _muffle_check_left := 0.0
var _next_interface := 0


class Voice:
	extends AudioStreamPlayer2D

	var event: SoundEvent
	## Where it sounds: at a node, at a point in the world, or at a fixed place around the head.
	var follow: Node2D
	var at := Vector2.ZERO
	var is_around_head := false
	var started_ms := 0


func _ready() -> void:
	var ears := AudioListener2D.new()
	add_child(ears)
	ears.make_current()
	for _i in VOICES:
		_voices.append(_add_voice())
	for _i in INTERFACE_VOICES:
		var player := AudioStreamPlayer.new()
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_interface.append(player)


## The sound thread needs a moment to let go of what is still playing when the game ends.
func _exit_tree() -> void:
	stop_all()
	for player in _interface:
		player.stop()
	OS.delay_msec(EXIT_MS)


func _physics_process(delta: float) -> void:
	_muffle_check_left -= delta
	var check_walls := _muffle_check_left <= 0.0
	if check_walls:
		_muffle_check_left = MUFFLE_CHECK_SECONDS
	for owner_id: int in _loops.keys():
		if not is_instance_valid(_loops[owner_id].follow):
			_loops[owner_id].queue_free()
			_loops.erase(owner_id)
		else:
			_place(_loops[owner_id], check_walls)
	for voice in _voices:
		if voice.playing:
			_place(voice, false)


## `at` is a screen position like every node position. `noise_m` replaces the event's own
## noise radius, for callers whose noise depends on more than the kind of sound.
func play(id: StringName, at: Vector2, source: Node = null, noise_m := -1.0, gain_db := 0.0) -> void:
	var event := SoundBank.get_event(id)
	if event == null:
		push_error("No such sound: " + id)
		return
	NoiseBus.emit_noise(at, event.noise_m if noise_m < 0.0 else noise_m, source)
	if not is_audible(at, event.range_m) or not _is_due(event):
		return
	var voice := _claim(event)
	if voice == null:
		return
	voice.at = at
	voice.follow = source as Zombie         # others stay where they were, or are the listener
	voice.is_around_head = false
	_start(voice, event, gain_db)
	_place(voice, true)
	voice.play()
	played.emit(event, at)


## Breaks off what is still sounding of a kind, e.g. a tune when somebody is frightened.
func hush(id: StringName) -> void:
	for voice in _voices:
		if voice.playing and voice.event.id == id:
			voice.stop()


## Something far away, outside the map: it has a direction but no place, and nobody but
## the player hears it.
func play_around(id: StringName, bearing: float, distance_m: float) -> void:
	var event := SoundBank.get_event(id)
	var voice := _claim(event)
	if voice == null:
		return
	voice.at = Vector2.from_angle(bearing) * distance_m
	voice.follow = null
	voice.is_around_head = true
	_start(voice, event, 0.0)
	_place(voice, false)
	voice.bus = event.bus
	voice.play()
	played.emit(event, voice.at)


## Buttons and menus: no place in the world, and also heard while the game is paused.
## Works for any sound, e.g. to try out a volume.
func play_interface(id: StringName) -> void:
	var event := SoundBank.get_event(id)
	var player := _interface[_next_interface]
	_next_interface = (_next_interface + 1) % _interface.size()
	player.stream = event.pick(_rng)
	player.volume_db = event.volume_db
	player.bus = event.bus
	player.play()


## A sound that goes on for as long as `owner` wants, e.g. a fire. One per owner.
func start_loop(id: StringName, owner_node: Node2D) -> void:
	if _loops.has(owner_node.get_instance_id()):
		return
	var voice := _add_voice()
	voice.follow = owner_node
	_loops[owner_node.get_instance_id()] = voice
	_start(voice, SoundBank.get_event(id), 0.0)
	_place(voice, true)
	voice.play(_rng.randf() * voice.stream.get_length())


func stop_loop(owner_node: Node2D) -> void:
	var voice: Voice = _loops.get(owner_node.get_instance_id())
	if voice != null:
		_loops.erase(owner_node.get_instance_id())
		voice.queue_free()


func has_loop(owner_node: Node2D) -> bool:
	return _loops.has(owner_node.get_instance_id())


func is_audible(at: Vector2, range_m: float) -> bool:
	return is_instance_valid(listener) and Iso.distance(listener.global_position, _hear_at(at)) < range_m


## Silence, e.g. before another game is loaded.
func stop_all() -> void:
	for voice in _voices:
		voice.stop()
	for voice: Voice in _loops.values():
		voice.queue_free()
	_loops.clear()
	_last_played.clear()


## Number of world sounds being heard right now.
func count_playing() -> int:
	return _voices.reduce(func(sum: int, voice: Voice) -> int: return sum + int(voice.playing), 0)


func _add_voice() -> Voice:
	var voice := Voice.new()
	voice.attenuation = FALLOFF
	voice.area_mask = 0                     # no Area2D changes the bus; do not search for one
	add_child(voice)
	return voice


func _start(voice: Voice, event: SoundEvent, gain_db: float) -> void:
	voice.event = event
	voice.stream = event.pick(_rng)
	voice.volume_db = event.volume_db + gain_db
	voice.pitch_scale = 1.0 + _rng.randf_range(-event.pitch_spread, event.pitch_spread)
	voice.max_distance = event.range_m * Iso.PX_PER_M
	voice.started_ms = Time.get_ticks_msec()


func _place(voice: Voice, check_walls: bool) -> void:
	if voice.is_around_head:
		voice.position = voice.at * Iso.PX_PER_M
		return
	if not is_instance_valid(listener):
		return
	if is_instance_valid(voice.follow):
		voice.at = voice.follow.global_position
	var at := _hear_at(voice.at)
	voice.position = Iso.to_ground(at - listener.global_position) * Iso.PX_PER_M
	if check_walls:
		voice.bus = MUFFLED_BUS if at != voice.at or _is_behind_wall(at) else voice.event.bus


## Where a sound comes from as far as the ears are concerned. What happens on another floor of the
## block, or below it in the street, is further away by some metres of concrete.
func _hear_at(at: Vector2) -> Vector2:
	var storeys := Storeys.find(self)
	if storeys == null:
		return at
	var floors := absi(storeys.level_at(at) - storeys.level_at(listener.global_position))
	if floors == 0:
		return at
	var here := storeys.fold(at, storeys.level_at(listener.global_position))
	var away := Iso.to_ground(here - listener.global_position)
	return listener.global_position + Iso.to_screen(away + (away.normalized() if away.length() > 0.1 else Vector2.DOWN) * FLOOR_M * floors)


func _is_behind_wall(at: Vector2) -> bool:
	var to_head := Iso.to_ground(listener.global_position - at)
	if to_head.length() <= WALL_TOLERANCE_M:
		return false
	var near := at + Iso.to_screen(to_head.normalized() * WALL_TOLERANCE_M)
	var query := PhysicsRayQueryParameters2D.create(listener.global_position, near, CollisionLayers.SIGHT)
	return not listener.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Twenty zombies hit in one frame are not twenty times as loud.
func _is_due(event: SoundEvent) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(event.id, -100000) < event.gap_seconds * 1000.0:
		return false
	_last_played[event.id] = now
	return true


## A free voice, or the one that matters least. Null if all are more important.
func _claim(event: SoundEvent) -> Voice:
	var same: Array[Voice] = []
	var free_voice: Voice = null
	var weakest: Voice = null
	for voice in _voices:
		if not voice.playing:
			free_voice = voice
			continue
		if voice.event == event:
			same.append(voice)
		if weakest == null or voice.event.priority < weakest.event.priority \
				or (voice.event.priority == weakest.event.priority and voice.started_ms < weakest.started_ms):
			weakest = voice
	if same.size() >= event.max_voices:
		same.sort_custom(func(a: Voice, b: Voice) -> bool: return a.started_ms < b.started_ms)
		return same[0]
	if free_voice != null:
		return free_voice
	return weakest if weakest.event.priority <= event.priority else null
