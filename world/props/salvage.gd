class_name Salvage
extends Interactable
## A car or a barrel that can be taken apart, piece by piece: metal, wire, cloth. Takes a tool,
## and it is loud. What has been taken off is gone for good, and one sees it.

## Something came off. `is_all` if there is nothing left on it.
signal taken(by: Player, is_all: bool)

const SECONDS := 6.0
const NOISE_M := 13.0
## What one piece of work costs the tool, in blows.
const WEAR := 3.0

## One line per piece of work: "wire 1, battery 0.5". Below 1 it is a chance.
@export var steps: Array[String] = []
## What it looks like in the end, and the pixel of that picture that sits on this node.
@export var stripped_picture: Texture2D
@export var stripped_origin := Vector2.ZERO

## Pieces of work done.
var done := 0


func _init() -> void:
	super()
	gesture = &"pry"
	arm_m = 0.9
	reluctance = 0.35


func _ready() -> void:
	add_to_group(&"salvage")


func get_action() -> String:
	return tr("ACTION_TAKE_APART") if not is_spent() and _find_tool() != null else ""


func get_subject() -> String:
	if is_spent():
		return tr("SALVAGE_DONE")
	return "%d/%d" % [done + 1, steps.size()] if _find_tool() != null else tr("SALVAGE_NEEDS") % Tools.get_names(&"pry")


func get_refusal() -> String:
	return "" if is_spent() else "NOTICE_SALVAGE_NEEDS"


func is_spent() -> bool:
	return done >= steps.size()


func is_offered(_from: Vector2, _look: Vector2) -> bool:
	return not is_spent()


func get_work_seconds() -> float:
	return SECONDS


func get_work_key() -> String:
	return "TASK_TAKE_APART"


func get_work_sound() -> StringName:
	return &"pry"


func get_view_point(from: Vector2) -> Vector2:
	var prop := get_parent() as Prop
	return prop.get_nearest_edge(from) if prop != null else global_position


func interact(by: Node2D) -> void:
	super(by)
	var player := by as Player
	var tool := _find_tool()
	if not enabled or player == null or is_spent() or tool == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = SandboxSettings.active.seed_for("%s/%d" % [EntityId.of(self), done])
	for entry in steps[done].split(", "):
		var amount := entry.get_slice(" ", 1).to_float()
		if amount < 1.0 and rng.randf() >= amount:
			continue
		for _i in maxi(int(amount), 1):
			var stack := ItemDatabase.make(StringName(entry.get_slice(" ", 0)), 1, rng.randf_range(0.5, 1.0))
			if not player.inventory.grid.add(stack):
				player.item_use.left_over.emit(stack)
	done += 1
	player.deeds.add(&"salvage")
	Tools.wear(player, tool, WEAR)
	Sounds.play(&"container_metal", global_position, player, NOISE_M)
	_show()
	taken.emit(player, is_spent())


func save_state() -> Dictionary:
	return {done = done}


func load_state(state: Dictionary) -> void:
	done = clampi(int(state.get("done", 0)), 0, steps.size())
	_show()


func _find_tool() -> ItemStack:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return Tools.find(player, &"pry") if player != null else null


func _show() -> void:
	var prop := get_parent() as Prop
	if is_spent() and prop != null and stripped_picture != null:
		prop.set_picture(stripped_picture, stripped_origin)
