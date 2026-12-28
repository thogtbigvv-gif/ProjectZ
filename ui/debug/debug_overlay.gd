class_name DebugOverlay
extends Node2D
## F3: AI state, view cones, paths and performance figures. Development only.

const CONE_COLOUR := Color(0.9, 0.75, 0.3, 0.10)
const ALERT_COLOUR := Color(0.9, 0.25, 0.2, 0.16)

var player: Player
var camera: IsoCamera

@onready var _label: Label = $Layer/Label
@onready var _font: Font = _label.get_theme_font(&"font")


func _ready() -> void:
	z_index = 100
	set_active(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		set_active(not visible)


func set_active(active: bool) -> void:
	visible = active
	$Layer.visible = active
	set_process(active)


func _process(_delta: float) -> void:
	queue_redraw()
	if player == null:
		return
	var tile := Iso.screen_to_tile(player.global_position)
	_label.text = "%d fps  %.2f ms physics\ntile %.1f, %.1f  facing %s\nspeed %.2f m/s  zoom %.2f (%dx)\nzombies %d  draw calls %d" % [
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		tile.x, tile.y, Facing.SUFFIXES[player.facing], player.ground_velocity.length(), camera.logical_zoom, camera.get_pixel_scale(),
		get_tree().get_node_count_in_group(&"zombies"), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


func _draw() -> void:
	for node in get_tree().get_nodes_in_group(&"zombies"):
		var zombie := node as Zombie
		var at := zombie.global_position
		var half := deg_to_rad(zombie.config.vision_angle_deg) * 0.5
		var cone := PackedVector2Array([at])
		for i in 13:
			var direction := zombie.look.rotated(lerpf(-half, half, i / 12.0))
			cone.append(at + Iso.to_screen(direction * zombie.config.vision_range))
		draw_colored_polygon(cone, ALERT_COLOUR if zombie.perception.sees_target else CONE_COLOUR)
		if zombie.path.is_active and zombie.path.points.size() > 1:
			draw_polyline(zombie.path.points, Color(0.4, 0.8, 1.0, 0.6), 1.0)
		if zombie.perception.has_lead:
			draw_circle(zombie.perception.lead, 2.0, Color(1, 0.4, 0.3, 0.8))
		draw_string(_font, at + Vector2(-20, -54), "%s %d%%" % [zombie.state_id, roundi(zombie.perception.awareness * 100)], HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
