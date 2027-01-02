class_name UpgradeOnRoof
extends UpgradeRoof
## Something that is put on the roof, whatever the roof looks like: panels in the sun. Comes and goes
## with the roof when somebody is at home. Its picture has an origin of its own, the far corner of the house.

## Its strips begin elsewhere than those of the roof, so they have to lie in front of the next one too.
@export var in_front := 20.0
@export var origin := Vector2.ZERO


func show_level(level: int) -> void:
	var is_wanted := level >= from_level and (until_level == 0 or level < until_level)
	if is_wanted and thing == null:
		thing = make_ghost()
		place_ghost(thing)
	elif not is_wanted and thing != null:
		thing.get_parent().remove_child(thing)
		thing.queue_free()
		thing = null


func is_there() -> bool:
	return thing != null


func make_ghost() -> Node2D:
	var whole := _copy(picture, origin)
	for half: DepthSlicedSprite2D in whole.get_children():
		half.base_y += in_front
	return whole


## Let down onto the roof.
func reveal(_index: int) -> void:
	if thing == null:
		return
	thing.position = Vector2(0, -FALLS_FROM_PX)
	thing.modulate.a = 0.0
	var fall := thing.create_tween()
	fall.tween_property(thing, "modulate:a", 1.0, FALL_SECONDS * 0.6)
	fall.parallel().tween_property(thing, "position", Vector2.ZERO, FALL_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
