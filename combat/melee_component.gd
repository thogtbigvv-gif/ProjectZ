class_name MeleeComponent
extends Node
## Blows with the weapon in hand: who is hit, how hard, and what that does to the weapon.
## The owner decides when a blow starts and lands.

signal weapon_broke(item: ItemDefinition)
## Emitted once, when little is left of it.
signal weapon_worn(item: ItemDefinition)
## Somebody has fallen to a blow.
signal killed(zombie: Zombie)
## It never saw him coming.
signal ambushed
## `targets` is the number of zombies hit; doors, windows and furniture count as none.
signal struck(targets: int, is_critical: bool)
## Furniture or a tree came to pieces.
signal felled(thing: Breakable)
## A blow or a shove went through the air, `has_hit` tells whether anything was in the way, and
## `is_back` whether it came from the other side.
signal swept(direction: Vector2, reach_m: float, half_angle_deg: float, has_hit: bool, is_back: bool)

## Condition below which the owner should be told.
const WORN_AT := 0.2
## Whoever is further away has time to turn round.
const SURPRISE_M := 2.5
const BLOOD := Color("5b2829")
const SPLINTERS := Color("8a6d52")

@export var inventory: InventoryComponent
@export var stamina: StaminaComponent
## Null for whoever learns nothing.
@export var skills: SkillsComponent
@export var practice: PracticeComponent

var rng := RandomNumberGenerator.new()

## Those who suspected nothing when the blow began. The wind of it wakes them, but too late.
var _unsuspecting: Array[Zombie] = []

@onready var _body: Node2D = get_parent()


## The weapon's numbers, or null with empty hands.
func get_weapon() -> WeaponProperties:
	var stack := inventory.get_equipped(ItemDefinition.Slot.HAND)
	return stack.item.find(WeaponProperties) as WeaponProperties if stack != null else null


## The weapon whistles through the air. Call when a blow begins.
func swing(gain_db := 0.0) -> void:
	_unsuspecting = zombies_within(SURPRISE_M).filter(func(zombie: Zombie) -> bool: return zombie.is_unaware())
	Sounds.play(&"swing", _body.global_position, _body, -1.0, gain_db)


## One blow towards `direction` (ground space). Hits zombies first; if there are none,
## a closed door, a window or furniture. `fist` holds the numbers of a punch, for which the
## weapon in hand does not count. Fists do not wear out and do not break anything. `power` is
## what is behind it, 1 for a full swing.
func strike(direction: Vector2, fist: WeaponProperties = null, power := 1.0, is_back := false) -> void:
	var weapon := fist if fist != null else get_weapon()
	if weapon == null:
		return
	var stack := inventory.get_equipped(ItemDefinition.Slot.HAND) if fist == null else null
	var condition := stack.get_condition() if stack != null else 1.0
	var energy := stamina.current / stamina.maximum
	var targets := zombies_in_front(direction, weapon.reach, weapon.half_angle_deg)
	var any_critical := false
	var opening := practice.take_opening() if practice != null and not targets.is_empty() else 0.0
	for zombie: Zombie in targets.slice(0, weapon.max_targets):
		var is_unaware := zombie.is_unaware() or zombie in _unsuspecting and zombie.state_id not in Zombie.HUNTING
		var is_critical := is_unaware or rng.randf() < weapon.critical_chance + _get_bonus(&"critical") + opening
		any_critical = any_critical or is_critical
		var amount := Damage.from_weapon(weapon, rng.randf(), condition, energy, is_critical) * (Damage.DOWNED_FACTOR if zombie.is_down() else 1.0) * (1.0 + _get_bonus(&"damage")) * power
		var push := Iso.direction(_body.global_position, zombie.global_position) * weapon.knockback_speed
		Burst.spawn(zombie.get_parent(), zombie.global_position, Iso.to_screen(push).normalized(), BLOOD, 3 if stack == null else 14 if is_critical else 8)
		zombie.receive_hit(amount, push, weapon.stagger_time, _body, weapon.impact)
		if is_unaware:
			ambushed.emit()
		if zombie.health.is_dead:
			killed.emit(zombie)
		if stack != null:
			wear()
			if stack.durability <= 0.0:
				break
	_unsuspecting.clear()
	struck.emit(mini(targets.size(), weapon.max_targets), any_critical)
	var thing := _breakable_in_front(direction, weapon) if targets.is_empty() and stack != null else null
	if stack != null:                        # a fist goes straight ahead and leaves no trace
		swept.emit(direction, weapon.reach, weapon.half_angle_deg, thing != null or not targets.is_empty(), is_back)
	if not targets.is_empty():
		Sounds.play(weapon.hit_sound, targets[0].global_position, _body, weapon.noise)
	elif thing != null:
		var force := weapon.door_damage * Damage.condition_factor(stack.get_condition()) * Damage.energy_factor(energy) * power
		thing.call(&"receive_hit", force * (1.0 + _get_bonus(&"chop")), _body)
		if thing is Breakable and (thing as Breakable).is_broken:
			felled.emit(thing)
		if thing is Door:
			Burst.spawn(_body.get_parent(), _body.global_position + Iso.to_screen(direction * 0.5), -Iso.to_screen(direction).normalized(), SPLINTERS, 6)
		wear()


## Pushes everybody in front away. It wounds nobody, but it costs them their balance.
func shove(direction: Vector2, config: PlayerConfig) -> void:
	Sounds.play(&"shove", _body.global_position, _body, config.shove_noise)
	var pushed := zombies_in_front(direction, config.shove_reach, config.shove_half_angle_deg)
	swept.emit(direction, config.shove_reach, config.shove_half_angle_deg, not pushed.is_empty(), false)
	for zombie in pushed:
		zombie.receive_shove(Iso.direction(_body.global_position, zombie.global_position) * config.shove_knockback_speed, config.shove_impact)


## Uses up the weapon in hand by as much as `blows` would. It may break.
func wear(blows := 1.0) -> void:
	var stack := inventory.get_equipped(ItemDefinition.Slot.HAND)
	if stack == null:
		return
	var before := stack.get_condition()
	stack.durability = maxf(stack.durability - blows * (1.0 + _get_bonus(&"wear")), 0.0)
	inventory.notify_equipment(ItemDefinition.Slot.HAND)
	if stack.durability <= 0.0:
		inventory.destroy_equipped(ItemDefinition.Slot.HAND)
		Sounds.play(&"weapon_break", _body.global_position, _body)
		weapon_broke.emit(stack.item)
	elif before >= WORN_AT and stack.get_condition() < WORN_AT:
		weapon_worn.emit(stack.item)


func _get_bonus(effect: StringName) -> float:
	return skills.get_bonus(effect) if skills != null else 0.0


## Living zombies in reach and inside the arc with nothing in between, closest first.
func zombies_in_front(direction: Vector2, reach_m: float, half_angle_deg: float) -> Array[Zombie]:
	var found := zombies_within(reach_m).filter(func(zombie: Zombie) -> bool:
		var offset := Iso.direction(_body.global_position, zombie.global_position)
		return absf(direction.angle_to(offset)) <= deg_to_rad(half_angle_deg) and _is_clear(zombie.global_position))
	found.sort_custom(func(a: Zombie, b: Zombie) -> bool:
		return Iso.distance(_body.global_position, a.global_position) < Iso.distance(_body.global_position, b.global_position))
	return found


## Whom to strike when nobody takes aim: the closest, but never somebody behind a wall. Null
## if there is nobody.
func find_threat(radius_m: float) -> Zombie:
	var best: Zombie = null
	var least := INF
	for zombie in zombies_within(radius_m):
		var distance := Iso.distance(_body.global_position, zombie.global_position)
		if distance < least and distance > 0.01 and _is_clear(zombie.global_position):
			least = distance
			best = zombie
	return best


func zombies_within(radius_m: float) -> Array[Zombie]:
	var shape := ConvexPolygonShape2D.new()
	shape.points = Iso.ground_circle(radius_m)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, _body.global_position)
	query.collision_mask = CollisionLayers.ZOMBIE | CollisionLayers.DOWNED
	var found: Array[Zombie] = []
	for hit in _body.get_world_2d().direct_space_state.intersect_shape(query):
		if hit.collider is Zombie:
			found.append(hit.collider)
	return found


func _is_clear(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(_body.global_position, point, CollisionLayers.SIGHT)
	return _body.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## A closed door, a whole window or wooden furniture this weapon can do something to, or null.
func _breakable_in_front(direction: Vector2, weapon: WeaponProperties) -> Node:
	var to := _body.global_position + Iso.to_screen(direction * weapon.reach)
	var query := PhysicsRayQueryParameters2D.create(_body.global_position, to, CollisionLayers.DOOR | CollisionLayers.WORLD | CollisionLayers.BREAKABLE)
	var hit := _body.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	if hit.collider is WindowPane:
		return hit.collider
	if hit.collider is Prop:
		var breakable := (hit.collider as Prop).get_node_or_null(^"Breakable") as Breakable
		return breakable if breakable != null and weapon.door_damage >= (Breakable.AXE_DAMAGE if breakable.needs_axe else Breakable.LEAST_DAMAGE) else null
	return (hit.collider as Node).get_parent() as Door
