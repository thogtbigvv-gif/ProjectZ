extends Node
## Plays the real main scene and saves screenshots for eyeballing art and layout.
##
##   godot --path . --rendering-driver opengl3 tests/capture.tscn -- --out=/tmp/shots [--only=yard,shop]

const SHOTS := {
	courtyard = {tile = Vector2(10.0, 12.6)},
	entrance = {tile = Vector2(6.6, 11.0)},
	inside = {tile = Vector2(7.0, 4.6)},
	flat = {tile = Vector2(12.5, 8.6)},
	behind = {tile = Vector2(9.0, 2.8)},
	street = {tile = Vector2(20.0, 20.5)},
	shop = {tile = Vector2(29.5, 16.5)},
	shop_inside = {tile = Vector2(30.5, 13.4)},
	yard = {tile = Vector2(6.4, 28.6)},
	yard_east = {tile = Vector2(32.0, 31.6)},
	behind_ger = {tile = Vector2(3.5, 30.2)},
	corner = {tile = Vector2(39.0, 39.0)},
	overview = {tile = Vector2(20.0, 22.0), zoom_steps = -1},
	debug = {tile = Vector2(12.0, 18.0), debug = true},
}


func _ready() -> void:
	var out := "user://shots"
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var main := (load("res://main/main.tscn") as PackedScene).instantiate() as Main
	add_child(main)
	await get_tree().physics_frame
	for shot: String in SHOTS:
		if not only.is_empty() and shot not in only:
			continue
		var info: Dictionary = SHOTS[shot]
		main.player.health.current = 100.0
		main.player.global_position = Iso.tile_to_screen(info.tile)
		main.player.reset_physics_interpolation()
		main.camera.snap_to_target()
		main.camera.step_zoom(info.get("zoom_steps", 0))
		main.debug.set_active(info.get("debug", false))
		for _i in 32:
			await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot])
		main.camera.step_zoom(-info.get("zoom_steps", 0))
	get_tree().quit()
