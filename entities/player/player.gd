class_name Player
extends IsoBody
## The survivor. Owns movement and the small action state machine; health, stamina,
## interaction and animation are separate components.

signal died
## The player opened something that holds items.
signal container_opened(container: LootContainer)
signal note_opened(note: Note)
## The player wants to lie or sit down. The answer comes from the screen, see RestPanel.
signal rest_requested(spot: RestSpot)
signal stove_opened(stove: HomeStove)
signal toolbox_opened(toolbox: Toolbox)
signal sister_addressed(sister: Sister)
signal cooked(recipe: Recipe)
## Something the player should be told, as a translation key.
signal noticed(key: String)

enum State { MOVE, SHOVE, HURT, DEAD, ATTACK, REST }

## Length of the swing animation at normal speed.
const SWING_SECONDS := 0.5
const FOOTING_SECONDS := 0.1
## Off the map by more than this counts as standing in a gap, see get_reachable_point().
const OFF_MAP_M := 0.05
const DEEPEST_GAP_M := 1.6
## A blow asked for this shortly before the last one is over follows it at once.
const BUFFER_SECONDS := 0.22
## The moment in which a blow that lands stands still.
const IMPACT_SECONDS := 0.05
const PRY_SECONDS := 3.0
## Prying wears the tool as much as this many blows.
const PRY_WEAR := 4.0

@export var config: PlayerConfig

var state := State.MOVE
var facing: int = Facing.S
var is_running := false
## Translation keys of the notes read so far, in the order in which they were found.
var notes_read: Array[String] = []

var _velocity := Vector2.ZERO
var _state_time := 0.0
var _strike_landed := false
var _strike_direction := Vector2.ZERO
## Above 1 the arms are tired and everything takes longer.
var _strike_slowness := 1.0
var _impact_left := 0.0
var _next_strike := Callable()
var _next_strike_left := 0.0
var _invulnerable_left := 0.0
var _step_distance := 0.0
var _way_in := Vector2.INF
var _footing_left := 0.0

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
@onready var task: TaskComponent = $Task
@onready var melee: MeleeComponent = $Melee
@onready var body_temperature: BodyTemperatureComponent = $BodyTemperature
@onready var exposure: ExposureComponent = $Exposure


func _ready() -> void:
	input.attack_requested.connect(try_attack)
	input.shove_requested.connect(try_shove)
	input.interact_requested.connect(try_interact)
	health.died.connect(_on_died)
	health.damaged.connect(func(_amount: float, _source: Node2D) -> void: sleep.wake("WOKE_PAIN"))
	sleep.ended.connect(func(_reason: String) -> void:
		if state == State.REST:
			_enter(State.MOVE))
	melee.struck.connect(func(targets: int, _is_critical: bool) -> void:
		if targets > 0:
			_impact_left = IMPACT_SECONDS)
	item_use.started.connect(func(_stack: ItemStack) -> void: task.cancel())


func _physics_process(delta: float) -> void:
	_state_time += delta
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_next_strike_left -= delta
	_footing_left -= delta
	if _footing_left <= 0.0:
		_footing_left = FOOTING_SECONDS
		update_footing()
		_remember_way_in()
	match state:
		State.MOVE:
			_process_move(delta, 1.0)
			_follow_up()
		State.HURT:
			_process_move(delta, config.hurt_speed_factor)
			if _state_time >= config.hurt_time:
				_enter(State.MOVE)
		State.SHOVE:
			_process_strike(delta, config.shove_hit_time, config.shove_total_time)
		State.ATTACK:
			var weapon := melee.get_weapon()
			if weapon != null:
				_process_strike(delta, weapon.hit_time, weapon.total_time)
			elif _state_time >= config.shove_total_time:
				_enter(State.MOVE)          # it broke or was put away in mid-swing
		State.REST:
			ground_velocity = Vector2.ZERO
			if not input.get_move().is_zero_approx():
				sleep.wake()
		State.DEAD:
			ground_velocity = Vector2.ZERO
	_animate()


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
	return state == State.MOVE and interactor.interact(self)


## Swings the weapon in hand, or shoves with empty hands. `aim` is a ground direction;
## zero means "ahead, or at the closest threat".
func try_attack(aim := Vector2.ZERO) -> bool:
	sleep.wake()
	var weapon := melee.get_weapon()
	if weapon == null:
		return try_shove(aim)
	if _is_too_early(try_attack.bind(aim)):
		return false
	if not _begin_strike(State.ATTACK, aim, weapon.reach, weapon.stamina):
		return false
	animator.trigger(&"swing", facing, SWING_SECONDS / (weapon.total_time * _strike_slowness))
	melee.swing()
	return true


func try_shove(aim := Vector2.ZERO) -> bool:
	sleep.wake()
	if _is_too_early(try_shove.bind(aim)) or not _begin_strike(State.SHOVE, aim, config.shove_reach, config.shove_stamina):
		return false
	animator.trigger(&"shove", facing, 1.0 / _strike_slowness)
	return true


## Works on a locked door, if there is something in hand to do it with. Quieter than blows.
func pry(door: Door) -> bool:
	var weapon := melee.get_weapon()
	if weapon == null or not weapon.pries:
		noticed.emit("NOTICE_BOARDED" if door.is_boarded else "NOTICE_LOCKED")
		return false
	return begin_task("TASK_PRY", PRY_SECONDS, func() -> void:
		door.unlock()
		door.set_open(true)
		Sounds.play(&"pry", door.get_centre(), self)
		melee.wear(PRY_WEAR), &"pry")


## See TaskComponent.start().
func begin_task(name_key: String, seconds: float, work: Callable, sound := &"", sound_gap := INF) -> bool:
	if state != State.MOVE:
		return false
	item_use.cancel()
	return task.start(name_key, seconds, work, sound, sound_gap)


func remember_note(text_key: String) -> void:
	if text_key not in notes_read:
		notes_read.append(text_key)


## For SleepComponent, which also says when it is over.
func lie_down() -> bool:
	if state != State.MOVE:
		return false
	stop_work()
	_velocity = Vector2.ZERO
	is_running = false
	_enter(State.REST)
	animator.show_action(&"idle", facing)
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
		_enter(State.HURT)
		animator.trigger(&"hurt", facing)
	return true


func save_state() -> Dictionary:
	return {position = SaveFile.pack_point(global_position), facing = facing, health = snappedf(health.current, 0.01),
		stamina = snappedf(stamina.current, 0.01), is_exhausted = stamina.is_exhausted,
		satiety = snappedf(needs.satiety, 0.01), hydration = snappedf(needs.hydration, 0.01),
		rest = snappedf(rest.value, 0.01), body_temperature = snappedf(body_temperature.value, 0.001), notes = notes_read, inventory = inventory.to_dict()}


## Returns items that no longer fit into the bag.
func load_state(data: Dictionary) -> Array[ItemStack]:
	global_position = SaveFile.unpack_point(data.get("position"), global_position)
	reset_physics_interpolation()
	_set_facing(Facing.to_ground(posmod(int(data.get("facing", facing)), Facing.COUNT)))
	health.restore(maxf(data.get("health", health.maximum), 1.0))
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


## Everything about the body that slows it down: load, cold, tiredness, wounds.
func get_speed_factor() -> float:
	return get_load_factor() * body_temperature.get_speed_factor() * rest.get_speed_factor() \
			* lerpf(config.limp_speed, 1.0, clampf(health.current / config.limp_below, 0.0, 1.0))


func _process_move(delta: float, speed_factor: float) -> void:
	var move := input.get_move()
	is_running = input.wants_run() and not stamina.is_exhausted and move.length() > 0.5 and state == State.MOVE
	if is_running:
		stop_work()
	var speed := (config.run_speed if is_running else config.walk_speed) * speed_factor * get_speed_factor() * footing
	_velocity = _velocity.move_toward(move.limit_length() * speed, config.acceleration * delta)
	move_on_ground(_velocity, delta)
	if is_running and ground_velocity.length() > 0.5:
		stamina.spend(config.run_stamina_per_second * get_load_effort() * delta / footing)
	if not move.is_zero_approx():
		_set_facing(move)
	_emit_steps(delta)


func _begin_strike(as_state: State, aim: Vector2, reach_m: float, cost: float) -> bool:
	if state != State.MOVE or not stamina.demand(cost):
		return false
	stop_work()
	_next_strike = Callable()
	_impact_left = 0.0
	_strike_slowness = Damage.swing_time_factor(stamina.current / stamina.maximum)
	_strike_direction = aim if not aim.is_zero_approx() else _auto_aim(reach_m)
	_set_facing(_strike_direction)
	stamina.spend(cost)
	_strike_landed = false
	_enter(as_state)
	return true


func _process_strike(delta: float, hit_time: float, total_time: float) -> void:
	is_running = false
	_velocity = _velocity.move_toward(Vector2.ZERO, config.acceleration * delta)
	move_on_ground(_velocity, delta)
	if _impact_left > 0.0:
		_impact_left -= delta
		_state_time -= delta
		animator.pause()
		if _impact_left <= 0.0:
			animator.play()
		return
	if not _strike_landed and _state_time >= hit_time * _strike_slowness:
		_strike_landed = true
		if state == State.SHOVE:
			_land_shove()
		else:
			melee.strike(_strike_direction)
	if _state_time >= total_time * _strike_slowness:
		_enter(State.MOVE)


## Remembers `strike` if somebody is still busy with the last one, so that a click a moment
## too early is not lost. Hammering the button gains nothing: only the last click counts.
func _is_too_early(strike: Callable) -> bool:
	if state not in [State.ATTACK, State.SHOVE, State.HURT]:
		return false
	_next_strike = strike
	_next_strike_left = BUFFER_SECONDS
	return true


func _follow_up() -> void:
	if not _next_strike.is_valid():
		return
	var strike := _next_strike
	_next_strike = Callable()
	if _next_strike_left > 0.0:
		strike.call()


func _land_shove() -> void:
	Sounds.play(&"shove", global_position, self, config.shove_noise)
	var pushed := melee.zombies_in_front(_strike_direction, config.shove_reach, config.shove_half_angle_deg)
	melee.swept.emit(_strike_direction, config.shove_reach, config.shove_half_angle_deg, not pushed.is_empty())
	for zombie in pushed:
		zombie.receive_shove(Iso.direction(global_position, zombie.global_position) * config.shove_knockback_speed, config.shove_impact)


func _auto_aim(reach_m: float) -> Vector2:
	var best := Facing.to_ground(facing)
	var best_distance := INF
	for zombie in melee.zombies_within(reach_m * 1.3):
		var distance := Iso.distance(global_position, zombie.global_position)
		if distance < best_distance:
			best_distance = distance
			best = Iso.direction(global_position, zombie.global_position)
	return best


func _emit_steps(delta: float) -> void:
	_step_distance += ground_velocity.length() * delta
	if _step_distance >= config.step_length:
		_step_distance = 0.0
		var floor_type := District.floor_at(self)
		Sounds.play(floor_type.step_sound, global_position, self,
				(config.run_noise if is_running else config.walk_noise) * floor_type.noise_factor, config.run_loudness_db if is_running else 0.0)


func _set_facing(direction: Vector2) -> void:
	facing = Facing.from_ground(direction, facing)
	interactor.look = direction


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0


func _animate() -> void:
	if state != State.MOVE:
		return
	var speed := ground_velocity.length()
	if speed < 0.15:
		animator.show_action(&"idle", facing)
	elif is_running:
		animator.show_action(&"run", facing, clampf(speed / config.run_speed, 0.6, 1.2))
	else:
		animator.show_action(&"walk", facing, clampf(speed / config.walk_speed, 0.5, 1.6))


func _on_died() -> void:
	_enter(State.DEAD)
	stop_work()
	is_running = false
	_velocity = Vector2.ZERO
	collision_layer = 0
	animator.trigger(&"death", facing)
	died.emit()
