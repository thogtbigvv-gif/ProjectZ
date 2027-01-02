class_name Zombie
extends IsoBody
## Body, senses and state switching. Behaviour lives in states/*.gd.
##
## Decisions run on a slow, staggered clock (config.think_interval, slower when far
## from the player) while movement stays on the physics tick. That keeps the costly
## part - ray casts and path queries - spread out as populations grow. Far away and out of
## sight even the movement takes bigger steps, see FAR_STEP.
##
## Every zombie with an ID is an individual: its config is a varied copy of its type.

signal state_changed(state_id: StringName)
## Emitted just before it is replaced by `corpse`.
signal died(corpse: Corpse)

const SEPARATION_RADIUS_M := 0.55
## States that belong to one and the same hunt.
const HUNTING: Array[StringName] = [&"chase", &"attack", &"bash", &"climb", &"stairs", &"stagger", &"down"]
## It knows that somebody was there.
const WARY: Array[StringName] = [&"search", &"listen"]
## Physics frames per step while far from the player and off the screen.
const FAR_STEP := 4
## Slightly different looks, one of them for each individual.
const TINTS: Array[Color] = [Color.WHITE, Color(0.86, 0.9, 1.0), Color(1.0, 0.92, 0.82), Color(0.82, 0.84, 0.82), Color(0.94, 1.0, 0.88)]

const FLASH := Color(2.6, 2.2, 2.2)
## The arms go up: the moment to step back or to strike first.
const WIND_UP := Color(1.7, 1.5, 1.4)
## From this much awareness on it visibly wonders what it is looking at.
const CURIOUS := 0.15
## How far ahead a closed door counts as being in the way.
const DOOR_AHEAD_M := 0.9
## So many at one door leave no room for another, who looks for a window.
const CROWD_AT_DOOR := 2
## A window has to save this much of the way, and is looked for within that much of it.
const WINDOW_WORTH_M := 2.5
const WINDOW_WAY_M := 20.0
const WINDOW_GAP_SECONDS := 2.0

@export var config: ZombieConfig

## Stable ID, given by whoever spawns it.
var entity_id: StringName

var perception: ZombiePerception
var path := PathFollower.new(self)
var voice: ZombieVoice
var state: ZombieState
var state_id: StringName
var facing: int = Facing.S
var look := Vector2.DOWN
## Area it drifts back to when it has nothing better to do.
var home := Vector2.ZERO
var wanted_speed := 0.0
var attack_ready_in := 0.0
## What is left of config.balance.
var balance := 0.0
var rng := RandomNumberGenerator.new()

var _states: Dictionary[StringName, ZombieState] = {}
var _think_left := 0.0
var _think_elapsed := 0.0
var _is_far := false
var _waited := 0.0
var _since_blow := INF
var _no_window_for := 0.0
## The physics frame in which somebody last looked for a way through a window.
static var _window_asked_at := -1
var _is_left_foot := false
var _step_offset := randi() % FAR_STEP
var _velocity := Vector2.ZERO
var _separation := Vector2.ZERO
var _flash: Tween
var _separation_query := PhysicsShapeQueryParameters2D.new()

@onready var animator: DirectionalAnimator = $Animator
@onready var health: HealthComponent = $Health
@onready var on_screen: VisibleOnScreenNotifier2D = $OnScreen


func _ready() -> void:
	add_to_group(&"zombies")
	home = global_position
	if not entity_id.is_empty():
		config = config.individual(SandboxSettings.active.seed_for(entity_id))
	perception = ZombiePerception.new(self, config)
	voice = ZombieVoice.new(self)
	health.maximum = config.max_health * SandboxSettings.active.zombie_toughness
	health.current = health.maximum
	balance = config.balance
	health.died.connect(_on_died)
	if config.frames != null:
		animator.sprite_frames = config.frames
	animator.self_modulate = tint_of(entity_id)
	var shape := ConvexPolygonShape2D.new()
	shape.points = Iso.ground_circle(SEPARATION_RADIUS_M, 8)
	_separation_query.shape = shape
	_separation_query.collision_mask = CollisionLayers.ZOMBIE
	_separation_query.exclude = [get_rid()]
	_states = {
		&"idle": ZombieIdleState.new(self),
		&"roam": ZombieRoamState.new(self),
		&"chase": ZombieChaseState.new(self),
		&"attack": ZombieAttackState.new(self),
		&"search": ZombieSearchState.new(self),
		&"listen": ZombieListenState.new(self),
		&"stagger": ZombieStaggerState.new(self),
		&"down": ZombieDownState.new(self),
		&"bash": ZombieBashState.new(self),
		&"climb": ZombieClimbState.new(self),
		&"stairs": ZombieStairsState.new(self),
	}
	NoiseBus.noise_made.connect(_on_noise_made)
	_think_left = rng.randf() * config.think_interval
	change_state(&"idle")


func _physics_process(delta: float) -> void:
	if _is_far and (Engine.get_physics_frames() + _step_offset) % FAR_STEP != 0 and not on_screen.is_on_screen():
		_waited += delta
		return
	delta += _waited
	_waited = 0.0
	attack_ready_in = maxf(attack_ready_in - delta, 0.0)
	_think_left -= delta
	_think_elapsed += delta
	if _think_left <= 0.0:
		_think(_think_elapsed)
		_think_elapsed = 0.0
	state.physics(delta)
	if state.drives_body:
		_velocity = ground_velocity
	else:
		_follow_path(delta)
	if voice.walk(ground_velocity.length() * delta) and building == null and not _is_far:
		_leave_footprint()
	_animate()


func change_state(new_id: StringName) -> void:
	if state != null:
		state.exit()
	voice.on_state_changed(state_id, new_id)
	state_id = new_id
	state = _states[new_id]
	state.time = 0.0
	state.enter()
	state_changed.emit(new_id)


## Where it stands, or falls back to while it is in a window or on the stairs: never in the middle of a wall.
func get_ground_point() -> Vector2:
	var climb := state as ZombieClimbState
	if climb != null and climb.is_in_window():
		return climb.outside
	var on_stairs := state as ZombieStairsState
	return on_stairs.landing if on_stairs != null else global_position


func save_state() -> Dictionary:
	return {type = String(config.id), position = SaveFile.pack_point(get_ground_point()), home = SaveFile.pack_point(home),
		look = snappedf(look.angle(), 0.001), health = snappedf(health.current, 0.01), state = String(state_id), senses = perception.save_state()}


## Its position was set when it was spawned.
func load_state(data: Dictionary) -> void:
	home = SaveFile.unpack_point(data.get("home"), global_position)
	face(Vector2.from_angle(data.get("look", 0.0)))
	health.restore(maxf(data.get("health", health.maximum), 1.0))
	perception.load_state(data.get("senses", {}))
	var id := StringName(data.get("state", "idle"))
	if id in [&"attack", &"stagger", &"down", &"bash", &"climb", &"stairs"]:
		id = &"chase"                   # over in a moment; the chase leads back to it
	if not _states.has(id) or (id in [&"chase", &"search", &"listen"] and not perception.has_lead):
		id = &"idle"
	change_state(id)


static func tint_of(id: StringName) -> Color:
	return Color.WHITE if id.is_empty() else TINTS[SandboxSettings.active.seed_for(id) % TINTS.size()]


## How far it could see the player now, in metres.
func get_vision_range() -> float:
	var target := get_target()
	return perception.get_range(target.exposure.light, target.exposure.clarity) if target != null else perception.get_range()


## The living player, or null.
func get_target() -> Player:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player if player != null and player.is_alive() else null


func walk_to(target: Vector2, speed: float) -> void:
	wanted_speed = speed
	path.go_to(target)


func halt() -> void:
	wanted_speed = 0.0
	path.stop()


func face(direction: Vector2) -> void:
	if direction.is_zero_approx():
		return
	look = direction.normalized()
	facing = Facing.from_ground(look, facing)


## Called by the player's shove. `velocity_m` is a ground velocity, `impact` what it costs in balance.
func receive_shove(velocity_m: Vector2, impact := 40.0) -> void:
	_lose_balance(impact, velocity_m, config.stagger_time, true)


## A blow. `velocity_m` is the ground velocity it is knocked back with.
func receive_hit(amount: float, velocity_m: Vector2, stagger_time: float, source: Node2D, impact := 40.0) -> void:
	if health.is_dead:
		return
	health.take_damage(amount, source)
	if health.is_dead:
		return
	voice.say(config.hurt_sound)
	flash(FLASH, 0.14)
	_lose_balance(impact, velocity_m, stagger_time, source != null)


func flash(colour: Color, seconds: float) -> void:
	if _flash != null:
		_flash.kill()
	animator.modulate = colour
	_flash = create_tween()
	_flash.tween_property(animator, "modulate", Color.WHITE, seconds)


## It sees somebody, but is not sure yet.
func is_curious() -> bool:
	return perception.sees_target and perception.awareness >= CURIOUS and state_id not in HUNTING


## Neither sees nor suspects anybody.
func is_unaware() -> bool:
	return state_id not in HUNTING and state_id not in WARY and not perception.sees_target and perception.awareness < CURIOUS


func is_down() -> bool:
	return state_id == &"down"


## Growls at the sight of prey: whoever is near and has nothing better to do comes along.
## They do not call others in turn until they see it themselves.
func call_others() -> void:
	for other: Zombie in get_tree().get_nodes_in_group(&"zombies"):
		if other != self and other.state_id not in HUNTING and other.perception.can_hear(global_position, config.call_range):
			other.perception.set_lead(perception.lead, perception.heading)
			other.state.on_noise()


## Moves the area it keeps to towards where it is now.
func settle(share: float) -> void:
	home = home.lerp(global_position, share)


## Hours went by in a moment, as when the player sleeps. Those who roam outdoors, far from
## `player_at`, are somewhere else afterwards.
func pass_time(hours: float, player_at: Vector2) -> void:
	const KEEP_AWAY_M := 16.0
	if hours < 0.5 or state_id not in [&"idle", &"roam"] or District.building_at(self) != null:
		return
	var reach := config.roam_radius + config.wanderlust * 6.0 * sqrt(hours)
	var point := PathFollower.nearest_walkable(self, home + Iso.to_screen(Vector2.from_angle(rng.randf() * TAU) * reach * sqrt(rng.randf())))
	if Iso.distance(point, player_at) < KEEP_AWAY_M or Iso.distance(global_position, player_at) < KEEP_AWAY_M or District.building_at_point(self, point) != null:
		return
	var population := Population.find(self)
	if population != null and (population.is_protected(point) or population.is_in_view(point, KEEP_AWAY_M) or rng.randf() > population.get_openness(point)):
		return
	global_position = point
	reset_physics_interpolation()
	settle(config.wanderlust)
	change_state(&"idle")


## The closed door it is standing in front of on its way, or null.
func get_blocking_door() -> Door:
	var ahead := look if not perception.has_lead else Iso.direction(global_position, perception.lead)
	for direction: Vector2 in [look, ahead]:
		var to := global_position + Iso.to_screen(direction * DOOR_AHEAD_M)
		var query := PhysicsRayQueryParameters2D.create(global_position, to, CollisionLayers.DOOR | CollisionLayers.WORLD)
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and (hit.collider as Node).get_parent() is Door:
			return (hit.collider as Node).get_parent() as Door
	return null


## Comes over a flight of stairs to where it was put, and does `next` there.
func come_over(stairs: Stairs, next: StringName) -> void:
	var over := _states[&"stairs"] as ZombieStairsState
	over.stairs = stairs
	over.landing = global_position
	over.next = next
	change_state(&"stairs")


## Goes for a window if its prey is behind one, and the way through it is a good deal shorter than the way
## it is on. `in_any_case` if that way has turned out to be none. Boards count as a detour.
func try_window(in_any_case := false) -> bool:
	if not perception.is_sure or not perception.has_lead or building != null or (_no_window_for > 0.0 and not in_any_case):
		return false
	var way := INF if in_any_case else path.get_length() - WINDOW_WORTH_M
	if way <= 0.0:
		return false
	if not in_any_case:                      # one at a time: it costs as much as six ordinary ways
		if _window_asked_at == Engine.get_physics_frames():
			return false
		_window_asked_at = Engine.get_physics_frames()
	_no_window_for = WINDOW_GAP_SECONDS
	var found := WindowWay.find(self, perception.lead, minf(way, WINDOW_WAY_M))
	if found == null:
		return false
	var climb := _states[&"climb"] as ZombieClimbState
	climb.window = found.window
	climb.outside = found.outside
	climb.inside = found.inside
	change_state(&"climb")
	return true


## Starts breaking down a door if one is in the way and it is sure of its prey.
func try_bash() -> bool:
	if not perception.is_sure or ground_velocity.length() > 0.2:
		return false
	var door := get_blocking_door()
	if door == null:
		return false
	if _count_others_at(door) >= CROWD_AT_DOOR and try_window(true):
		return true
	(_states[&"bash"] as ZombieBashState).door = door
	change_state(&"bash")
	return true


func _count_others_at(door: Door) -> int:
	return get_tree().get_nodes_in_group(&"zombies").filter(func(other: Zombie) -> bool:
		return other != self and other.state_id == &"bash" and (other.state as ZombieBashState).door == door).size()


## On its feet again: after whoever did it, to where it was going, or nowhere.
func recover() -> void:
	change_state(&"idle" if not perception.has_lead else &"chase" if perception.is_sure or perception.sees_target else &"search")


## Falls, staggers, or is not impressed. `by_somebody` is false for nails in the snow: those tell nothing about who put them there.
func _lose_balance(impact: float, velocity_m: Vector2, stagger_time: float, by_somebody: bool) -> void:
	var target := get_target()
	if target != null and by_somebody:
		perception.alert(target.get_reachable_point())
	if is_down():
		return
	_since_blow = 0.0
	balance -= impact
	if balance <= 0.0:
		(_states[&"down"] as ZombieDownState).push = velocity_m
		change_state(&"down")
	elif state_id != &"attack" or impact >= config.steadiness:
		var stagger := _states[&"stagger"] as ZombieStaggerState
		stagger.push = velocity_m
		stagger.duration = stagger_time
		change_state(&"stagger")


func _on_died() -> void:
	voice.say(config.death_sound)
	died.emit(Corpse.replace(self))
	remove_from_group(&"zombies")
	collision_layer = 0
	set_physics_process(false)
	queue_free()


func _think(elapsed: float) -> void:
	var target := get_target()
	if target != null:
		perception.think(elapsed, target, look, target.exposure.light, target.exposure.clarity)
	else:
		perception.think(elapsed, null, look)
	voice.think(elapsed)
	if is_curious():
		voice.wonder()
	_since_blow += elapsed
	_no_window_for -= elapsed
	if _since_blow > config.balance_delay:
		balance = minf(balance + config.balance_per_second * elapsed, config.balance)
	update_footing()
	if building == null:
		footing *= Season.get_pace(self)
	visible = building == null or not building.hides(global_position)
	_update_separation()
	state.think(elapsed)
	_is_far = target == null or Iso.distance(global_position, target.global_position) > config.far_distance
	_think_left = config.think_interval_far if _is_far else config.think_interval


func _follow_path(delta: float) -> void:
	var direction := path.advance(ground_velocity.length(), delta)
	var speed := wanted_speed * footing
	var wanted := direction * speed
	if not wanted.is_zero_approx():
		wanted = (wanted + _separation).limit_length(speed)
	_velocity = _velocity.move_toward(wanted, config.acceleration * delta)
	move_on_ground(_velocity, delta)
	if not direction.is_zero_approx():
		var turn := look.lerp(direction, 1.0 - exp(-7.0 * delta))
		face(turn if not turn.is_zero_approx() else direction)


## Soft push away from neighbours. Zombies do not collide with each other, which
## avoids jams in doorways and is far cheaper than solving crowd contacts.
func _update_separation() -> void:
	_separation = Vector2.ZERO
	if not on_screen.is_on_screen() and state_id != &"chase":
		return
	_separation_query.transform = Transform2D(0.0, global_position)
	for hit in get_world_2d().direct_space_state.intersect_shape(_separation_query, 4):
		var away := Iso.to_ground(global_position - (hit.collider as Node2D).global_position)
		var distance := away.length()
		if distance < 0.01:
			away = Vector2.from_angle(rng.randf() * TAU)
			distance = 0.01
		_separation += away / distance * clampf(1.0 - distance / (SEPARATION_RADIUS_M * 1.6), 0.0, 1.0)


func _on_noise_made(position_px: Vector2, radius_m: float, source: Node) -> void:
	if source == self or source is Zombie:
		return
	if perception.hear(position_px, radius_m):
		state.on_noise()


## One foot is lifted, the other one drags. Only near the player: nobody else reads them.
func _leave_footprint() -> void:
	_is_left_foot = not _is_left_foot
	var footprints := Footprints.find_of_zombies(self)
	if footprints != null:
		footprints.tread(global_position, ground_velocity, _is_left_foot, state_id == &"chase")


func _animate() -> void:
	if not state.animation.is_empty():
		return                          # the state is playing a one-shot
	var speed := ground_velocity.length()
	var shown := _get_shown_facing(speed >= 0.12)
	if speed < 0.12:
		animator.show_action(&"idle", shown)
	elif wanted_speed >= config.chase_speed:
		animator.show_action(&"chase", shown, clampf(speed / config.chase_speed, 0.5, 1.5))
	else:
		animator.show_action(&"walk", shown, clampf(speed / config.roam_speed, 0.5, 1.8))


## A curious one turns towards what it sees, as far as its legs allow. Only the picture turns:
## what it can see still follows from `look`.
func _get_shown_facing(is_walking: bool) -> int:
	if not is_curious():
		return facing
	var towards := Facing.from_ground(Iso.direction(global_position, perception.lead))
	return posmod(facing + signi(wrapi(towards - facing, -4, 4)), Facing.COUNT) if is_walking else towards
