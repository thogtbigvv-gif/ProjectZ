extends Node
## Rebuilds everything that is derived from the prototype art and the blueprints:
## TileSets, SpriteFrames, prop / door / building scenes and the test district.
##
##   godot --headless --path . --import
##   godot --headless --path . tools/bake/bake.tscn
##
## The output is ordinary Godot scenes that can be edited by hand. Re-running this
## overwrites them, so move a scene elsewhere (or stop baking it) before hand-editing.
##
## Optional argument after `--`: art | props | world, to run one stage.


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var ok := true
	if only.is_empty() or "art" in only:
		ok = ArtBaker.new().run() and ok
	if only.is_empty() or "props" in only:
		ok = PropBaker.new().run() and ok
	if only.is_empty() or "world" in only:
		ok = await DistrictBaker.new().run(get_tree()) and ok
	print("bake: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)
