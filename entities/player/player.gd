class_name Player
extends IsoBody
## The survivor. Owns movement and the small action state machine; health, stamina,
## interaction and animation are separate components.

signal died
## The player opened something that holds items.
signal container_opened(container: LootContainer)

enum State { MOVE, SHOVE, HURT, DEAD }

@export var config: PlayerConfig

var state := State.MOVE
var facing: int = Facing.S
var is_running := false

var _velocity := Vector2.ZERO
var _state_time := 0.0
var _shove_landed := false
var _shove_direction := Vector2.ZERO
var _invulnerable_left := 0.0
var _step_distance := 0.0

@onready var health: HealthComponent = $Health
@onready var stamina: StaminaComponent = $Stamina
@onready var input: PlayerInput = $Input
@onready var interactor: InteractionDetector = $Interactor
@onready var animator: DirectionalAnimator = $Animator
@onready var inventory: InventoryComponent = $Inventory
@onready var needs: NeedsComponent = $Needs
@onready var item_use: ItemUseComponent = $ItemUse


func _ready() -> void:
	input.attack_requested.connect(try_shove)
	input.interact_requested.connect(try_interact)
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	_state_time += delta
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	match state:
		State.MOVE:
			_process_move(delta, 1.0)
		State.HURT:
			_process_move(delta, config.hurt_speed_factor)
			if _state_time >= config.hurt_time:
				_enter(State.MOVE)
		State.SHOVE:
			_process_shove(delta)
		State.DEAD:
			ground_velocity = Vector2.ZERO
	_animate()


func try_interact() -> bool:
	return state == State.MOVE and interactor.interact(self)


## `aim` is a ground direction; zero means "ahead, or at the closest threat".
func try_shove(aim := Vector2.ZERO) -> bool:
	if state != State.MOVE or not stamina.can_spend(config.shove_stamina):
		return false
	item_use.cancel()
	_shove_direction = aim if not aim.is_zero_approx() else _auto_aim()
	_set_facing(_shove_direction)
	stamina.spend(config.shove_stamina)
	_shove_landed = false
	_enter(State.SHOVE)
	animator.trigger(&"shove", facing)
	return true


## Entry point for anything that hurts the player. Returns whether it connected.
func receive_hit(amount: float, source: Node2D) -> bool:
	if state == State.DEAD or _invulnerable_left > 0.0:
		return false
	_invulnerable_left = config.invulnerable_time
	item_use.cancel()
	health.take_damage(amount * (1.0 - inventory.get_protection()), source)
	if state != State.DEAD:
		_enter(State.HURT)
		animator.trigger(&"hurt", facing)
	return true


func is_alive() -> bool:
	return state != State.DEAD


## 1 with a light load, less the closer the load gets to the limit.
func get_load_factor() -> float:
	return remap(clampf(inventory.get_load_ratio(), config.light_load, 1.0), config.light_load, 1.0, 1.0, config.full_load_speed)


func _process_move(delta: float, speed_factor: float) -> void:
	var move := input.get_move()
	is_running = input.wants_run() and not stamina.is_exhausted and move.length() > 0.5 and state == State.MOVE
	if is_running:
		item_use.cancel()
	var speed := (config.run_speed if is_running else config.walk_speed) * speed_factor * get_load_factor()
	_velocity = _velocity.move_toward(move.limit_length() * speed, config.acceleration * delta)
	move_on_ground(_velocity, delta)
	if is_running and ground_velocity.length() > 0.5:
		stamina.spend(config.run_stamina_per_second * delta)
	if not move.is_zero_approx():
		_set_facing(move)
	_emit_steps(delta)


func _process_shove(delta: float) -> void:
	is_running = false
	_velocity = _velocity.move_toward(Vector2.ZERO, config.acceleration * delta)
	move_on_ground(_velocity, delta)
	if not _shove_landed and _state_time >= config.shove_hit_time:
		_shove_landed = true
		_land_shove()
	if _state_time >= config.shove_total_time:
		_enter(State.MOVE)


func _land_shove() -> void:
	NoiseBus.emit_noise(global_position, config.shove_noise, self)
	for zombie in _zombies_within(config.shove_reach):
		var to_zombie := Iso.direction(global_position, zombie.global_position)
		if absf(_shove_direction.angle_to(to_zombie)) <= deg_to_rad(config.shove_half_angle_deg):
			zombie.receive_shove(to_zombie * config.shove_knockback_speed)


func _auto_aim() -> Vector2:
	var best := Facing.to_ground(facing)
	var best_distance := INF
	for zombie in _zombies_within(config.shove_reach * 1.3):
		var distance := Iso.distance(global_position, zombie.global_position)
		if distance < best_distance:
			best_distance = distance
			best = Iso.direction(global_position, zombie.global_position)
	return best


func _zombies_within(radius_m: float) -> Array[Zombie]:
	var shape := ConvexPolygonShape2D.new()
	shape.points = Iso.ground_circle(radius_m)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = CollisionLayers.ZOMBIE
	var found: Array[Zombie] = []
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		if hit.collider is Zombie:
			found.append(hit.collider)
	return found


func _emit_steps(delta: float) -> void:
	_step_distance += ground_velocity.length() * delta
	if _step_distance >= config.step_length:
		_step_distance = 0.0
		NoiseBus.emit_noise(global_position, config.run_noise if is_running else config.walk_noise, self)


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
	item_use.cancel()
	is_running = false
	_velocity = Vector2.ZERO
	collision_layer = 0
	animator.trigger(&"death", facing)
	died.emit()
