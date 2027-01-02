class_name Player
extends IsoBody
## The survivor. Owns the small action state machine and ties the parts together: how the
## body moves is in PlayerMotion, blows are in PlayerStrikes, how one gets a hand to things is
## in PlayerInteraction, what is shown of it all is in PlayerAnimation; health, stamina and
## the rest are components too.

signal died
## The player opened something that holds items.
signal container_opened(container: LootContainer)
signal note_opened(note: Note)
## The player wants to lie or sit down. The answer comes from the screen, see RestPanel.
signal rest_requested(spot: RestSpot)
signal stove_opened(stove: HomeStove)
signal toolbox_opened(toolbox: Toolbox)
signal sister_addressed(sister: Sister)
## Something was built, mended or cooked.
signal worked(work: Work)
## Something the player should be told, as a translation key.
signal noticed(key: String)
## Something he says to himself, already translated.
signal spoke(text: String)
## The same, but it cannot wait until others have finished.
signal called_out(text: String)
signal crouch_changed(is_crouching: bool)

enum State { MOVE, SHOVE, HURT, DEAD, ATTACK, REST, DODGE, INTERACT }

const FOOTING_SECONDS := 0.1
## Off the map by more than this counts as standing in a gap, see get_reachable_point().
const OFF_MAP_M := 0.05
const DEEPEST_GAP_M := 1.6
## A blow or a dodge asked for this shortly before the last one is over follows it at once.
const BUFFER_SECONDS := 0.22
## So long after a panel has closed, a click is still taken for the second one on its button.
const SECOND_CLICK_SECONDS := 0.4
## The dodge: the push takes this share of it, and this much of the speed is left at the end.
const DODGE_PUSH := 0.12
const DODGE_COAST := 0.5
const DODGE_END_SPEED := 0.35
const PRY_SECONDS := 3.0
## Prying wears the tool as much as this many blows.
const PRY_WEAR := 4.0
## The last metre up to something slows down from here, but never to a crawl.
const STEP_SLOW_M := 0.4
const LEAST_STEP := 0.35
## What somebody does instead who wants to stay down.
const LOW_POSTURES: Dictionary[StringName, StringName] = {&"eat": &"use_low", &"drink": &"use_low", &"treat": &"kneel", &"work": &"kneel"}

@export var config: PlayerConfig

var state := State.MOVE
var facing: int = Facing.S
var is_running := false
var is_crouching := false
var motion: PlayerMotion
## Translation keys of the notes read so far, in the order in which they were found.
var notes_read: Array[String] = []
## What he stays in for somebody beside him, as long as he does not walk off. See SisterHold.
var company: StringName = &""

var _state_time := 0.0
## What was asked for a moment too early, and how long that still counts.
var _next_action := Callable()
var _next_action_left := 0.0
var _second_click_left := 0.0
## Until then the arms are still on their way back, though the legs may walk.
var _recovery_left := 0.0
var _guard_left := 0.0
var _dodge_direction := Vector2.ZERO
var _dodge_ready_in := 0.0
var _invulnerable_left := 0.0
var _way_in := Vector2.INF
var _footing_left := 0.0
var _rest_posture: StringName = &"sit"
## How long the last hit throws him off, see PracticeComponent.
var _hurt_seconds := 0.0

@onready var health: HealthComponent = $Health
@onready var stamina: StaminaComponent = $Stamina
@onready var input: PlayerInput = $Input
@onready var interactor: InteractionDetector = $Interactor
@onready var animator: DirectionalAnimator = $Animator
@onready var inventory: InventoryComponent = $Inventory
@onready var needs: NeedsComponent = $Needs
@onready var rest: RestComponent = $Rest
@onready var sleep: SleepComponent = $Sleep
@onready var item_use: ItemUseComponent = $ItemUse
@onready var injuries: InjuriesComponent = $Injuries
@onready var task: TaskComponent = $Task
@onready var melee: MeleeComponent = $Melee
@onready var body_temperature: BodyTemperatureComponent = $BodyTemperature
@onready var exposure: ExposureComponent = $Exposure
@onready var strikes: PlayerStrikes = $Strikes
@onready var animation: PlayerAnimation = $Animation
@onready var interaction: PlayerInteraction = $Interaction
@onready var deeds: DeedsComponent = $Deeds
@onready var skills: SkillsComponent = $Skills
@onready var practice: PracticeComponent = $Practice


func _ready() -> void:
	motion = PlayerMotion.new(config)
	face(Facing.to_ground(facing))
	input.attack_requested.connect(try_attack)
	input.shove_requested.connect(try_shove)
	input.interact_requested.connect(try_interact)
	input.dodge_requested.connect(try_dodge)
	input.crouch_requested.connect(func() -> void: set_crouching(not is_crouching))
	input.run_requested.connect(set_crouching.bind(false))
	animation.stepped.connect(_on_stepped)
	health.died.connect(_on_died)
	deeds.watch(self)
	health.damaged.connect(func(_amount: float, _source: Node2D) -> void: sleep.wake("WOKE_PAIN"))
	sleep.ended.connect(func(_reason: String) -> void:
		if state == State.REST:
			_enter(State.MOVE))
	item_use.started.connect(func(_stack: ItemStack) -> void:
		_guard_left = 0.0
		task.cancel())


func _physics_process(delta: float) -> void:
	_state_time += delta
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_recovery_left = maxf(_recovery_left - delta, 0.0)
	_dodge_ready_in = maxf(_dodge_ready_in - delta, 0.0)
	_guard_left = maxf(_guard_left - delta, 0.0)
	_next_action_left -= delta
	_second_click_left -= delta
	_footing_left -= delta
	if _footing_left <= 0.0:
		_footing_left = FOOTING_SECONDS
		update_footing()
		_remember_way_in()
	if interaction.is_active():
		if get_wanted_move().is_zero_approx():
			interaction.advance(delta)
		else:
			interaction.stop()
	match state:
		State.MOVE:
			_process_move(delta, config.recovering_speed if _recovery_left > 0.0 else 1.0)
			_follow_up()
		State.HURT:
			_process_move(delta, config.hurt_speed_factor)
			if _state_time >= _hurt_seconds:
				_enter(State.MOVE)
		State.SHOVE, State.ATTACK:
			_process_strike(delta)
		State.DODGE:
			_process_dodge(delta)
		State.REST:
			ground_velocity = Vector2.ZERO
			motion.turn(deg_to_rad(config.turn_rate_deg), delta)
			facing = Facing.from_ground(motion.heading, facing)
			if not input.get_move().is_zero_approx():
				sleep.wake()
		State.DEAD:
			ground_velocity = Vector2.ZERO
	animation.update(delta)


## Where furniture has been broken up, the walkable map still has a hole, and what is closest
## to somebody in there may be the room next door. So this is where they went in.
func get_reachable_point() -> Vector2:
	return _way_in if Iso.distance(_way_in, global_position) <= DEEPEST_GAP_M else global_position


func _remember_way_in() -> void:
	if Iso.distance(PathFollower.nearest_walkable(self, global_position), global_position) <= OFF_MAP_M or Iso.distance(_way_in, global_position) > DEEPEST_GAP_M:
		_way_in = global_position


func try_interact() -> bool:
	if sleep.is_active():
		sleep.wake()
		return true
	return interaction.press()


## Swings the weapon in hand, or punches with empty hands. `aim` is a ground direction;
## zero means "ahead, or at the closest threat".
func try_attack(aim := Vector2.ZERO) -> bool:
	return _try_strike(PlayerStrikes.Kind.PUNCH if melee.get_weapon() == null else PlayerStrikes.Kind.WEAPON, aim, try_attack.bind(aim))


func try_shove(aim := Vector2.ZERO) -> bool:
	return _try_strike(PlayerStrikes.Kind.SHOVE, aim, try_shove.bind(aim))


## A quick step in the direction of walking, or back if standing. It only helps by getting
## the body out of the way, and costs too much to be a way of travelling.
func try_dodge() -> bool:
	sleep.wake()
	if _is_too_early(try_dodge) or not is_free() or _dodge_ready_in > 0.0 or not stamina.demand(config.dodge_stamina * practice.get_factor(&"footwork")):
		return false
	var move := input.get_move()
	_dodge_direction = -motion.heading if move.is_zero_approx() else move.normalized()
	if not is_on_guard() and not move.is_zero_approx():
		motion.aim(_dodge_direction)            # nobody to keep an eye on
		animation.dodge(0.0)
	else:
		motion.aim(motion.heading)
		animation.dodge(motion.heading.angle_to(_dodge_direction))
	stop_work()
	if is_on_guard():
		_guard_left = config.guard_time
	set_crouching(false)
	is_running = false
	if Condition.get_threat(self) == Shelter.Threat.HUNTED:
		deeds.add(&"dodge")
	stamina.spend(config.dodge_stamina * get_load_effort() * practice.get_factor(&"footwork"))
	practice.on_dodged()
	_enter(State.DODGE)
	Sounds.play(&"rustle", global_position, self, config.dodge_noise)
	animation.update(0.0)
	return true


## At once, for whoever puts the survivor somewhere. Walking and blows turn the body in time.
func face(direction: Vector2) -> void:
	motion.face(direction)
	facing = Facing.from_ground(direction, facing)
	interactor.look = motion.heading


## Slower and much quieter. Running, fighting and being hit put an end to it.
func set_crouching(value: bool) -> void:
	if value == is_crouching or (value and not is_free()):
		return
	is_crouching = value
	crouch_changed.emit(value)


## Hands up, because there was a fight just now.
func is_on_guard() -> bool:
	return _guard_left > 0.0 and not is_running and not is_crouching


## Hands up for so long at least, because somebody is coming.
func raise_guard(duration: float) -> void:
	_guard_left = maxf(_guard_left, duration)


## Works on a locked door, if there is something in hand to do it with. Quieter than blows.
func pry(door: Door) -> bool:
	if not can_pry():
		noticed.emit("NOTICE_BOARDED" if door.is_boarded else "NOTICE_LOCKED")
		return false
	return begin_task("TASK_PRY", PRY_SECONDS, func() -> void:
		door.unlock()
		door.set_open(true)
		Sounds.play(&"pry", door.get_centre(), self)
		melee.wear(PRY_WEAR), &"pry", INF, &"pry")


## Whether what is in hand is good for prying things open.
func can_pry() -> bool:
	var weapon := melee.get_weapon()
	return weapon != null and weapon.pries


## See TaskComponent.start().
func begin_task(name_key: String, seconds: float, work: Callable, sound := &"", sound_gap := INF, posture := &"work") -> bool:
	if state != State.MOVE:
		return false
	item_use.cancel()
	_guard_left = 0.0
	return task.start(name_key, seconds, work, sound, sound_gap, posture)


# --- for PlayerInteraction ----------------------------------------------------------------------

## Nothing has begun yet that has to be finished first.
func is_free() -> bool:
	return state == State.MOVE or state == State.INTERACT


## Where the keys or the stick want to go. Those that were down when he turned to something
## do not count until they are let go of.
func get_wanted_move() -> Vector2:
	return interaction.filter_move(input.get_move())


func begin_interaction() -> void:
	_guard_left = 0.0
	_recovery_left = 0.0
	_enter(State.INTERACT)


func end_interaction() -> void:
	if state == State.INTERACT:
		_enter(State.MOVE)


## Goes on towards something `left_m` away, as quickly as he was going.
func step_towards(direction: Vector2, left_m: float, delta: float) -> void:
	is_running = input.wants_run() and not is_crouching and not stamina.is_exhausted
	var speed := (config.crouch_speed * skills.get_factor(&"sneak") if is_crouching else config.run_speed if is_running else config.walk_speed) * get_speed_factor() * footing
	motion.steer(direction * clampf(left_m / STEP_SLOW_M, LEAST_STEP, 1.0), speed, get_agility(), delta)
	_go(motion.velocity, direction, delta)
	interactor.look = direction


## Comes to a stop and turns to `look`.
func stand_towards(look: Vector2, delta: float) -> void:
	is_running = false
	motion.aim(look)
	motion.turn(deg_to_rad(config.turn_rate_deg), delta)
	motion.approach(Vector2.ZERO, get_agility(), delta)
	_go(motion.velocity, Vector2.ZERO, delta)
	interactor.look = look


## What the body stays in while it is not going anywhere, or empty. See PlayerAnimation.
func get_posture() -> StringName:
	if state == State.REST:
		return _rest_posture
	if item_use.is_busy():
		var use := item_use.get_posture()
		return LOW_POSTURES.get(use, use) if is_crouching else use
	if not company.is_empty():
		return company
	return task.posture if task.is_busy() else interaction.posture


func remember_note(text_key: String) -> void:
	if text_key not in notes_read:
		notes_read.append(text_key)


## For SleepComponent, which also says when it is over.
func lie_down(spot: RestSpot, is_asleep: bool) -> bool:
	if not _come_to_rest():
		return false
	var lies := is_asleep and spot.is_bed()
	_rest_posture = &"lie" if lies else &"sit"
	motion.aim(spot.get_rest_look(global_position, lies))
	animation.settle(spot.get_seat(global_position, lies) - global_position, spot.lift_px if lies else 0.0)
	_enter(State.REST)
	return true


## On the floor, where he is.
func sit_down() -> bool:
	if not _come_to_rest():
		return false
	_rest_posture = &"sit"
	motion.aim(motion.heading)
	animation.settle(Vector2.ZERO, 0.0)
	_enter(State.REST)
	return true


func _come_to_rest() -> bool:
	if not is_free():
		return false
	stop_work()
	set_crouching(false)
	motion.stop()
	is_running = false
	_guard_left = 0.0
	return true


## Whatever the hands are busy with. Blows and running put an end to it.
func stop_work() -> void:
	item_use.cancel()
	task.cancel()


## 0..1 while the hands are busy, otherwise -1.
func get_work_progress() -> float:
	return item_use.progress if item_use.is_busy() else task.progress if task.is_busy() else -1.0


## Entry point for anything that hurts the player. Returns whether it connected.
func receive_hit(amount: float, source: Node2D) -> bool:
	if state == State.DEAD or _invulnerable_left > 0.0:
		return false
	_invulnerable_left = config.invulnerable_time
	stop_work()
	health.take_damage(Damage.after_protection(amount, inventory.get_protection()), source)
	if state != State.DEAD:
		var from := Vector2.ZERO if source == null else Iso.direction(global_position, source.global_position)
		var balance := practice.get_factor(&"balance")
		_hurt_seconds = config.hurt_time * balance
		set_crouching(false)
		_guard_left = config.guard_time
		motion.velocity -= from * config.hurt_push * balance
		motion.aim(motion.heading)
		animation.react(motion.heading.angle_to(from) if not from.is_zero_approx() else 0.0)
		_enter(State.HURT)
	return true


## Somebody lunged at him and hit the air.
func notice_miss(zombie: Zombie) -> void:
	practice.on_missed(zombie)


func get_hurt_seconds() -> float:
	return _hurt_seconds


func save_state() -> Dictionary:
	return {position = SaveFile.pack_point(global_position), facing = facing, is_crouching = is_crouching, health = snappedf(health.current, 0.01),
		wound_open = injuries.is_open, wound_dressed = injuries.is_dressed,
		stamina = snappedf(stamina.current, 0.01), is_exhausted = stamina.is_exhausted,
		satiety = snappedf(needs.satiety, 0.01), hydration = snappedf(needs.hydration, 0.01),
		rest = snappedf(rest.value, 0.01), body_temperature = snappedf(body_temperature.value, 0.001), notes = notes_read, inventory = inventory.to_dict(), deeds = deeds.save_state()}


## Returns items that no longer fit into the bag.
func load_state(data: Dictionary) -> Array[ItemStack]:
	global_position = SaveFile.unpack_point(data.get("position"), global_position)
	reset_physics_interpolation()
	face(Facing.to_ground(posmod(int(data.get("facing", facing)), Facing.COUNT)))
	set_crouching(data.get("is_crouching", false))         # not in saves from before 0.6.1
	deeds.load_state(data.get("deeds", {}))                # new in 0.7.5; first, because whoever is stronger has more of everything
	skills.refresh()
	health.restore(maxf(data.get("health", health.maximum), 1.0))
	injuries.restore(data.get("wound_open", health.current < Condition.HURT_BELOW), data.get("wound_dressed", false))       # new in 0.6.6
	needs.set_values(data.get("satiety", NeedsComponent.MAXIMUM), data.get("hydration", NeedsComponent.MAXIMUM))
	rest.set_value(data.get("rest", RestComponent.MAXIMUM))
	stamina.restore(data.get("stamina", stamina.maximum), data.get("is_exhausted", false))
	body_temperature.set_value(data.get("body_temperature", BodyTemperatureComponent.NORMAL))
	notes_read.clear()
	for key: Variant in data.get("notes", []):
		if key is String and tr(key as String) != key:       # a text this version of the game has
			remember_note(key as String)
	return inventory.load_dict(data.get("inventory", {}))


func is_alive() -> bool:
	return state != State.DEAD


## 1 with a light load, less the closer the load gets to the limit.
func get_load_factor() -> float:
	return remap(clampf(inventory.get_load_ratio(), config.light_load, 1.0), config.light_load, 1.0, 1.0, config.full_load_speed)


## What running costs with this load, as a factor.
func get_load_effort() -> float:
	return remap(clampf(inventory.get_load_ratio(), config.light_load, 1.0), config.light_load, 1.0, 1.0, config.full_load_effort)


func is_limping() -> bool:
	return health.current < config.limp_below


## How quickly the body gets going, stops and turns: a full rucksack wants to go on.
func get_agility() -> float:
	return remap(get_load_factor(), config.full_load_speed, 1.0, config.full_load_agility, 1.0) * (config.limp_speed if is_limping() else 1.0) * practice.get_factor(&"agility")


func get_state_time() -> float:
	return _state_time


## Everything about the body that slows it down: load, cold, tiredness, wounds.
func get_speed_factor() -> float:
	return get_load_factor() * body_temperature.get_speed_factor() * rest.get_speed_factor() \
			* lerpf(config.limp_speed, 1.0, clampf(health.current / config.limp_below, 0.0, 1.0))


func _process_move(delta: float, speed_factor: float) -> void:
	var move := get_wanted_move()
	is_running = input.wants_run() and not is_crouching and not stamina.is_exhausted and move.length() > 0.5 and state == State.MOVE
	if is_running:
		stop_work()
	var speed := (config.crouch_speed * skills.get_factor(&"sneak") if is_crouching else config.run_speed if is_running else config.walk_speed) * speed_factor * get_speed_factor() * footing
	if move.is_zero_approx() and is_on_guard() and is_instance_valid(practice.watched):
		motion.aim(Iso.direction(global_position, practice.watched.global_position))         # does not take his eyes off them
	motion.steer(move, speed, get_agility(), delta)
	_go(motion.velocity, move, delta)
	if is_running and ground_velocity.length() > 0.5:
		stamina.spend(config.run_stamina_per_second * get_load_effort() * delta / footing)
	if not move.is_zero_approx():
		interactor.look = move


## A step puts the body behind a blow; what is left of a run fades out. Whoever shoves
## stands firm: the point of it is to gain room.
func _process_strike(delta: float) -> void:
	is_running = false
	var goal := Vector2.ZERO if strikes.has_landed or state == State.SHOVE else strikes.direction * config.strike_step_speed * footing
	motion.approach(goal, get_agility(), delta)
	motion.turn(deg_to_rad(config.strike_turn_rate_deg), delta)
	_go(motion.velocity, goal, delta)
	var is_going_on := strikes.advance(delta)
	if _next_action_left > 0.0 and _next_action.is_valid() and _next_action.get_method() == &"try_attack" and strikes.can_link() \
			and strikes.begin(strikes.kind, _next_action.get_bound_arguments()[0], motion.heading, true):
		_start_strike(State.ATTACK)
	elif not is_going_on:
		_enter(State.MOVE)
	elif strikes.can_walk_on() and not input.get_move().is_zero_approx():
		_recovery_left = strikes.get_time_left()
		_enter(State.MOVE)


func _process_dodge(delta: float) -> void:
	var share := _state_time / config.dodge_time
	var pace := minf(share / DODGE_PUSH, 1.0) * remap(clampf(share, DODGE_COAST, 1.0), DODGE_COAST, 1.0, 1.0, DODGE_END_SPEED)
	motion.velocity = _dodge_direction * config.dodge_speed * pace * get_speed_factor() * footing
	motion.turn(deg_to_rad(config.strike_turn_rate_deg), delta)
	_go(motion.velocity, _dodge_direction, delta)
	if share >= 1.0:
		_dodge_ready_in = config.dodge_cooldown * practice.get_factor(&"footwork")
		_enter(State.MOVE)
		_on_stepped()


func _go(velocity_m: Vector2, wanted: Vector2, delta: float) -> void:
	move_on_ground(velocity_m, delta)
	motion.feel(ground_velocity, wanted)
	facing = Facing.from_ground(motion.heading, facing)


## A panel was closed by a click. The second click of a double click is no blow: it would stop the
## work the first one has begun. Unless somebody is there who has to be fought.
func ignore_second_click() -> void:
	_second_click_left = SECOND_CLICK_SECONDS if Condition.get_threat(self) != Shelter.Threat.HUNTED else 0.0


func _try_strike(kind: PlayerStrikes.Kind, aim: Vector2, again: Callable) -> bool:
	if _second_click_left > 0.0:
		return false
	sleep.wake()
	if _is_too_early(again) or not is_free() or not strikes.begin(kind, aim, motion.heading):
		return false
	stop_work()
	set_crouching(false)
	_start_strike(State.SHOVE if kind == PlayerStrikes.Kind.SHOVE else State.ATTACK)
	return true


func _start_strike(as_state: State) -> void:
	_next_action = Callable()
	_guard_left = config.guard_time
	motion.aim(strikes.direction)
	interactor.look = strikes.direction
	_enter(as_state)
	animation.update(0.0)


## Remembers `action` if somebody is still busy with the last one, so that a click a moment
## too early is not lost. Hammering the button gains nothing: only the last click counts.
func _is_too_early(action: Callable) -> bool:
	if state not in [State.ATTACK, State.SHOVE, State.HURT, State.DODGE] and _recovery_left <= 0.0:
		return false
	_next_action = action
	_next_action_left = BUFFER_SECONDS
	return true


func _follow_up() -> void:
	if not _next_action.is_valid() or _recovery_left > 0.0:
		return
	var action := _next_action
	_next_action = Callable()
	if _next_action_left > 0.0:
		action.call()


## Heard by the player, and by everybody else within the radius. Seen for a while in snow.
func _on_stepped() -> void:
	var floor_type := District.floor_at(self)
	var noise := (config.crouch_noise if is_crouching else config.run_noise if is_running else config.walk_noise) * skills.get_factor(&"noise")
	deeds.add(&"sneak" if is_crouching else &"run" if is_running else &"walk")
	Sounds.play(floor_type.step_sound, global_position, self, noise * floor_type.noise_factor,
			config.crouch_loudness_db if is_crouching else config.run_loudness_db if is_running else 0.0)
	var footprints := Footprints.find(self)
	if footprints != null:
		footprints.tread(global_position, ground_velocity, animation.phase >= 0.5, is_running)


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	if not is_free():
		interaction.drop()


func _on_died() -> void:
	_enter(State.DEAD)
	stop_work()
	is_running = false
	set_crouching(false)
	motion.stop()
	collision_layer = 0
	animation.die()
	died.emit()
