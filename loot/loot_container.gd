class_name LootContainer
extends Interactable
## Something with items in it: furniture, a corpse, a pile on the ground. The contents
## are decided when it is opened for the first time, from the world seed, its ID and the
## place it stands in, so an untouched container costs nothing and need not be saved.

enum Room { UNKNOWN, FREE, WALL }

## So far to the side of the middle one still gets at everything.
const FRONT_HALF_M := 0.5

@export var type: LootContainerType
## What is in this one, if the place it stands in matters more than what kind it is: a
## kitchen in a looted flat, the drinks shelf of a shop. Null for the usual contents.
@export var loot: LootTable
## How much is left of it. 1 = nobody has been here, 0.3 = others came first.
@export_range(0, 2) var stock := 1.0

## The family's own: nobody searches it, one knows what is in it.
var is_familiar := false:
	set(value):
		is_familiar = value
		_show_doors(false)

## How often others have put something into it since it was emptied, see Renewal. Every time it is
## something else.
var refills := 0

## What is in it as far as he has seen, or null.
var _grid: InventoryGrid
## Others have added something since. It looks like one that was never searched.
var _is_fresh := false
var _room_in_front := Room.UNKNOWN


func _ready() -> void:
	add_to_group(&"containers")


## Its doors go open.
func begin(_by: Node2D) -> void:
	_show_doors(true)


## Whoever searches a stranger's cupboard does not shut it again: one sees from afar where one has been.
## At home one shuts the door behind oneself, and whoever is called away has not looked yet.
func let_go(_by: Node2D) -> void:
	_show_doors(false)


## Whoever searched it has heard it open already.
func interact(by: Node2D) -> void:
	var is_searched := get_work_seconds() > 0.0
	super(by)
	_show_doors(true)
	if enabled and by is Player:
		if is_searched:
			_find_more(by as Player)
		else:
			Sounds.play(type.open_sound, global_position, by)
		(by as Player).container_opened.emit(self)


## One searches what is new and opens what one knows.
func get_action() -> String:
	return tr("ACTION_OPEN" if is_opened() or is_familiar else "ACTION_SEARCH")


func get_subject() -> String:
	var title := tr(type.name_key)
	if is_familiar and not is_spent():
		return title
	return "%s (%s)" % [title, tr("CONTAINER_EMPTY" if is_spent() else "CONTAINER_SEARCHED")] if is_opened() else title


func get_gesture(_from: Vector2) -> StringName:
	return &"search_low" if type.is_low else &"search"


## Only the first time. What is in it is decided when that is over, see get_grid(): somebody who
## gives up halfway has seen nothing, and nothing is rolled twice.
func get_work_seconds() -> float:
	return 0.0 if is_opened() or is_familiar else type.search_seconds


func get_work_effect() -> StringName:
	return &"search_time"


func get_work_key() -> String:
	return "TASK_SEARCH"


func get_work_sound() -> StringName:
	return type.open_sound


## The thing itself, since the point before its doors may be in a wall.
func get_view_point(from: Vector2) -> Vector2:
	var prop := get_parent() as Prop
	return prop.get_nearest_edge(from) if prop != null else global_position


## The middle of its doors, or whatever is nearest.
func get_handle(from: Vector2) -> Vector2:
	return global_position if _get_front() != Vector2.ZERO else get_view_point(from)


## With a front, one has to stand before it and not beside or behind it.
func is_within_arm(from: Vector2) -> bool:
	var front := _get_front()
	if front == Vector2.ZERO:
		return super(from)
	var offset := Iso.to_ground(from - global_position)
	var ahead := offset.dot(front)
	return ahead > -0.1 and ahead < arm_m and absf(offset.dot(front.orthogonal())) < FRONT_HALF_M


func get_stand(from: Vector2) -> Vector2:
	var front := _get_front()
	return global_position + Iso.to_screen(front * arm_m * 0.45) if front != Vector2.ZERO else super(from)


func get_look_point(from: Vector2) -> Vector2:
	var front := _get_front()
	return from - Iso.to_screen(front) if front != Vector2.ZERO else super(from)


## Ground direction in which its doors open, or zero. The handle sits in front of them. One that
## stands with its doors to the wall is used from wherever one gets at it.
func _get_front() -> Vector2:
	var prop := get_parent() as Prop
	if prop == null or not type.has_front:
		return Vector2.ZERO
	var front := Iso.direction(prop.global_position, global_position)
	if _room_in_front == Room.UNKNOWN:
		var stand := global_position + Iso.to_screen(front * arm_m * 0.45)
		_room_in_front = Room.FREE if Reach.is_free(self, prop.global_position, stand, Reach.get_bodies(prop)) else Room.WALL
	return front if _room_in_front == Room.FREE else Vector2.ZERO


func is_spent() -> bool:
	return is_opened() and _grid.is_empty()


func get_grid() -> InventoryGrid:
	if _grid == null:
		_grid = InventoryGrid.new(type.columns, type.rows, type.capacity_kg)
		if get_loot() != null:
			_fill()
	elif _is_fresh:
		_fill()
	_is_fresh = false
	return _grid


func get_loot() -> LootTable:
	return loot if loot != null else type.loot


## False as long as he has not looked inside, or not since others have been here.
func is_opened() -> bool:
	return _grid != null and not _is_fresh


## Somebody has been here. Nobody knows yet what they left. Whatever he has left himself stays in it.
func refill() -> void:
	refills += 1
	_is_fresh = true
	_show_doors(false)


## Of a saved container: he has been through it, and what he left is not worth coming back for.
static func is_bare(state: Dictionary) -> bool:
	return state.has("items") and not state.get("fresh", false) and (state.items as Array).size() <= Renewal.LEFTOVERS


## The same as refill() for one that stands on a floor where nobody is.
static func refill_state(state: Dictionary) -> void:
	state.refills = int(state.get("refills", 0)) + 1
	state.fresh = true


func save_state() -> Dictionary:
	var state := {items = _grid.to_array()} if _grid != null else {}
	if refills > 0:
		state.refills = refills
	if _is_fresh:
		state.fresh = true
	return state


func load_state(state: Dictionary) -> void:
	refills = int(state.get("refills", 0))
	# Renewal knows the floors above only from what is written about them, not what it may not touch.
	_is_fresh = bool(state.get("fresh", refills > 0 and not state.has("items"))) and Renewal.can_refill(self)
	if state.has("items") or not _is_fresh:
		_grid = InventoryGrid.new(type.columns, type.rows, type.capacity_kg)
		_grid.load_array(state.get("items", []))
	_show_doors(false)


## Open while a hand is in it, and for good once a stranger's has been searched.
func _show_doors(is_in_use: bool) -> void:
	var prop := get_parent() as Prop
	if prop != null and prop.is_node_ready():
		prop.set_open(is_in_use or (is_opened() and not is_familiar))


## Whoever has searched many places looks behind the drawer as well.
func _find_more(player: Player) -> void:
	player.deeds.add(&"crate" if type.id == &"supply_crate" else &"search")
	var rng := RandomNumberGenerator.new()
	rng.seed = SandboxSettings.active.seed_for("%s/%d/more" % [EntityId.of(self), refills])
	if get_loot() == null or get_loot().entries.is_empty() or rng.randf() >= player.skills.get_bonus(&"extra_find"):
		return
	var more := get_loot().roll(rng, 1.0)
	if not more.is_empty() and more[0].item.rarity < ItemDefinition.Rarity.EXCEPTIONAL and get_grid().add(more[0]):
		player.noticed.emit("NOTICE_EXTRA_FIND")


func _fill() -> void:
	for stack in _find_contents():
		_grid.add(stack)                # what does not fit was never there


## What stands in a flat or a street is decided together, see LootPlace.
func _find_contents() -> Array[ItemStack]:
	var place := LootPlace.of(self)
	var settings := SandboxSettings.active
	var rng := RandomNumberGenerator.new()
	if refills > 0:
		rng.seed = settings.seed_for("%s/%d" % [EntityId.of(self), refills])
		var odds := LootOdds.new(place.kind) if place != null else null
		if odds != null:
			odds.quality = Renewal.QUALITY
			odds.food = Renewal.FOOD
		return get_loot().roll_some(rng, settings.loot_amount * Renewal.get_share(refills), odds)
	if place != null:
		return place.get_contents(self)
	rng.seed = settings.seed_for(EntityId.of(self))
	return get_loot().roll(rng, settings.loot_amount * stock)
