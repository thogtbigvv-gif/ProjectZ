class_name ZombiePerception
extends RefCounted
## Sight, hearing, and an eye for footprints. Holds what the zombie believes, not what is true.

## 0 = oblivious, 1 = certain. A chase starts at 1.
var awareness := 0.0
var sees_target := false
## Last place the target was seen, a noise came from or a footprint was found.
var lead := Vector2.ZERO
var has_lead := false
## Ground direction in which the target was moving when it was last seen, or the way a
## footprint points; zero if unknown.
var heading := Vector2.ZERO
var time_since_seen := INF
## True if the lead comes from having clearly seen the target, not from a mere noise.
## Only then is it worth breaking down a door.
var is_sure := false

## True if the lead is a sound of which it is not sure that it was one.
var is_faint := false

## Seconds until it looks at the ground again.
var _until_glance := randf() * 3.0
var _body: Node2D
var _config: ZombieConfig


func _init(body: Node2D, config: ZombieConfig) -> void:
	_body = body
	_config = config


## `light` is how well the target is lit, `clarity` how well one sees through the air, both
## from 0 to 1.
func think(delta: float, target: IsoBody, look: Vector2, light := 1.0, clarity := 1.0) -> void:
	sees_target = target != null and can_see(target.global_position, look, light, clarity)
	if sees_target:
		time_since_seen = 0.0
		var closeness := Iso.distance(_body.global_position, target.global_position) / get_range(light, clarity)
		var notice_time := lerpf(_config.notice_time_near, _config.notice_time_far, clampf(closeness, 0.0, 1.0))
		awareness = minf(awareness + delta / notice_time, 1.0)
		is_sure = is_sure or awareness >= 1.0
		track(target)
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


## Returns true if the noise was loud enough to give the zombie a lead. The further away it
## was, the vaguer the idea of where it came from.
func hear(position: Vector2, radius_m: float) -> bool:
	if sees_target or not can_hear(position, radius_m):
		return false
	var error := Iso.distance(_body.global_position, position) * _config.hearing_error * randf()
	set_lead(position + Iso.to_screen(Vector2.from_angle(randf() * TAU) * error))
	is_faint = radius_m < _config.loud_m and Iso.distance(_body.global_position, position) > radius_m * _config.hearing_multiplier * _config.clear_share
	return true


func can_hear(position: Vector2, radius_m: float) -> bool:
	var reach := radius_m * _config.hearing_multiplier
	var distance := Iso.distance(_body.global_position, position)
	if distance > reach:
		return false
	return distance <= reach * _config.hearing_through_walls or has_clear_line(position)


## Now and then it notices what lies at its feet. Returns true if fresh footprints gave it a
## lead: one of them, and the way it points. It is a guess, not a scent: by the time it has
## looked around there, the trail is a while old, and for some time it will not try again.
func notice_footprints(elapsed: float, look: Vector2, light := 1.0) -> bool:
	_until_glance -= elapsed
	if _until_glance > 0.0:
		return false
	_until_glance = _config.print_glance
	var footprints := Footprints.find(_body)
	if footprints == null or footprints.get_count() == 0 or randf() >= _config.print_interest:
		return false
	var found := footprints.find_fresh(_body.global_position, _config.print_range * lerpf(_config.night_vision, 1.0, light))
	if found < 0 or not can_see(footprints.get_point(found), look, light):
		return false
	set_lead(footprints.get_point(found), footprints.get_direction(found))
	_until_glance = _config.print_boredom
	return true


## It has just been attacked and knows exactly by whom.
func alert(position: Vector2) -> void:
	awareness = 1.0
	is_sure = true
	time_since_seen = 0.0
	set_lead(position)


func set_lead(position: Vector2, towards := Vector2.ZERO) -> void:
	lead = position
	heading = towards
	has_lead = true
	is_faint = false


## Remembers where the target is and where it is going.
func track(target: IsoBody) -> void:
	set_lead(target.get_reachable_point(), target.ground_velocity.normalized() if target.ground_velocity.length() > 0.3 else Vector2.ZERO)


func save_state() -> Dictionary:
	return {awareness = snappedf(awareness, 0.01), lead = SaveFile.pack_point(lead) if has_lead else [], is_sure = is_sure,
		heading = snappedf(heading.angle(), 0.01) if has_lead and not heading.is_zero_approx() else null,
		time_since_seen = snappedf(minf(time_since_seen, 9999.0), 0.01)}


func load_state(state: Dictionary) -> void:
	awareness = clampf(state.get("awareness", 0.0), 0.0, 1.0)
	is_sure = state.get("is_sure", false)
	time_since_seen = state.get("time_since_seen", INF)
	has_lead = not (state.get("lead", []) as Array).is_empty()
	lead = SaveFile.unpack_point(state.get("lead"))
	heading = Vector2.from_angle(state.heading) if state.get("heading") != null else Vector2.ZERO


func forget() -> void:
	awareness = 0.0
	has_lead = false
	is_faint = false
	heading = Vector2.ZERO
	is_sure = false
	time_since_seen = INF
