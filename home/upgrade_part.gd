class_name UpgradePart
extends Node2D
## Something that is only there once an upgrade of the home has been built: a chest, felt on
## the wall, a trap in the yard. The bakers put these where the blueprint wants them.
## See UpgradeTiles and UpgradeRoof for what changes the house itself, and UpgradeOnRoof for what lies on top.

const FALLS_FROM_PX := 12.0
const FALL_SECONDS := 0.16

## HomeUpgrade.id
@export var upgrade: StringName
## For upgrades with several steps: from which one on.
@export var from_level := 1
## And from which one on it is gone, because something better stands there. 0 = it stays.
@export var until_level := 0
@export var scene: PackedScene
## How far it rises above its foot.
@export var height_px := 0
## Stable ID of what appears. See EntityId.
@export var entity_id: StringName

var thing: Node2D


func _init() -> void:
	y_sort_enabled = true
	add_to_group(&"upgrade_parts")


func show_level(level: int) -> void:
	var is_wanted := level >= from_level and (until_level == 0 or level < until_level)
	if is_wanted and thing == null:
		thing = scene.instantiate() as Node2D
		add_child(thing)
		WorldLight.set_place(thing, light_mask)   # the lamp on the table shines on it too
	elif not is_wanted and thing != null:
		remove_child(thing)                       # gone now, not only at the end of this frame
		thing.queue_free()
		thing = null


func is_there() -> bool:
	return thing != null


## The middle of what it changes, on the ground, in global coordinates.
func get_middle() -> Vector2:
	return global_position


## How many pieces it is put together from, see reveal().
func get_pieces() -> int:
	return 1


## Only its picture, to see beforehand where it will be. It is nobody's chest and no trap. Add it to
## the scene with place_ghost().
func make_ghost() -> Node2D:
	var whole := scene.instantiate() as Node2D
	var ghost := Node2D.new()
	ghost.y_sort_enabled = true
	var picture := whole.get_node_or_null(^"Visual") as Node2D
	if picture != null:
		whole.remove_child(picture)
		picture.owner = null
		ghost.add_child(picture)
	whole.free()
	return ghost


## Beside what it stands for, at the same depth.
func place_ghost(ghost: Node2D) -> void:
	add_child(ghost)


## It has just been built: piece number `index` comes into its place.
func reveal(_index: int) -> void:
	var picture := thing.get_node_or_null(^"Visual") as Node2D if thing != null else null
	if picture == null:
		return
	var rest := picture.position
	picture.position = rest - Vector2(0, FALLS_FROM_PX)
	picture.modulate.a = 0.0
	var fall := picture.create_tween()
	fall.tween_property(picture, "modulate:a", 1.0, FALL_SECONDS * 0.6)
	fall.parallel().tween_property(picture, "position", rest, FALL_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Everything that reveal() would still do has happened.
func finish_reveal() -> void:
	pass
