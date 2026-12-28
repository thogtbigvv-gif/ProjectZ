class_name ZombiePerception
extends RefCounted
## Sight and hearing. Holds what the zombie believes, not what is true.

## 0 = oblivious, 1 = certain. A chase starts at 1.
var awareness := 0.0
var sees_target := false
## Last place the target was seen or a noise came from.
var lead := Vector2.ZERO
var has_lead := false
var time_since_seen := INF
## True if the lead comes from having clearly seen the target, not from a mere noise.
## Only then is it worth breaking down a door.
var is_sure := false

var _body: Node2D
var _config: ZombieConfig


func _init(body: Node2D, config: ZombieConfig) -> void:
	_body = body
	_config = config


## `light` is how well the target is lit, `clarity` how well one sees through the air, both
## from 0 to 1.
func think(delta: float, target: Node2D, look: Vector2, light := 1.0, clarity := 1.0) -> void:
	sees_target = target != null and can_see(target.global_position, look, light, clarity)
	if sees_target:
		time_since_seen = 0.0
		var closeness := Iso.distance(_body.global_position, target.global_position) / get_range(light, clarity)
		var notice_time := lerpf(_config.notice_time_near, _config.notice_time_far, clampf(closeness, 0.0, 1.0))
		awareness = minf(awareness + delta / notice_time, 1.0)
		is_sure = is_sure or awareness >= 1.0
		set_lead(target.global_position)
	else:
		time_since_seen += delta
		awareness = maxf(awareness - delta * 0.35, 0.0)


func get_range(light := 1.0, clarity := 1.0) -> float:
	return _config.vision_range * lerpf(_config.night_vision, 1.0, light) * clarity


func can_see(point: Vector2, look: Vector2, light := 1.0, clarity := 1.0) -> bool:
	var offset := Iso.to_ground(point - _body.global_position)
	var distance := offset.length()
	if distance > get_range(light, clarity):
		return false
	if distance > _config.proximity_range:
		if absf(look.angle_to(offset)) > deg_to_rad(_config.vision_angle_deg) * 0.5:
			return false
	return has_clear_line(point)


func has_clear_line(point: Vector2) -> bool:
	var from := _body.global_position
	if from.is_equal_approx(point):
		return true
	var query := PhysicsRayQueryParameters2D.create(from, point, CollisionLayers.SIGHT)
	return _body.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Returns true if the noise was loud enough to give the zombie a lead.
func hear(position: Vector2, radius_m: float) -> bool:
	var reach := radius_m * _config.hearing_multiplier
	var distance := Iso.distance(_body.global_position, position)
	if distance > reach:
		return false
	if distance > reach * _config.hearing_through_walls and not has_clear_line(position):
		return false
	set_lead(position)
	return true


## It has just been attacked and knows exactly by whom.
func alert(position: Vector2) -> void:
	awareness = 1.0
	is_sure = true
	time_since_seen = 0.0
	set_lead(position)


func set_lead(position: Vector2) -> void:
	lead = position
	has_lead = true


func save_state() -> Dictionary:
	return {awareness = snappedf(awareness, 0.01), lead = SaveFile.pack_point(lead) if has_lead else [], is_sure = is_sure,
		time_since_seen = snappedf(minf(time_since_seen, 9999.0), 0.01)}


func load_state(state: Dictionary) -> void:
	awareness = clampf(state.get("awareness", 0.0), 0.0, 1.0)
	is_sure = state.get("is_sure", false)
	time_since_seen = state.get("time_since_seen", INF)
	has_lead = not (state.get("lead", []) as Array).is_empty()
	lead = SaveFile.unpack_point(state.get("lead"))


func forget() -> void:
	awareness = 0.0
	has_lead = false
	is_sure = false
	time_since_seen = INF
