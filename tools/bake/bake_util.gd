class_name BakeUtil
extends RefCounted
## Helpers shared by the bake scripts.

const ART := "res://assets/prototype/"
## Walls and props, see tools/art/sheet.py.
const SHEET := ART + "world.png"


static func read_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


static var _props := {}


## Everything there is to know about the pictures of the props, by name. See tools/art/props.py.
static func get_props() -> Dictionary:
	if _props.is_empty():
		_props = read_json(ART + "props/props.json")
	return _props


## One picture of the sheet they are all on. `suffix` is "_shadow" for what it casts.
static func prop_texture(prop_name: String, suffix := "") -> AtlasTexture:
	var place: Array = get_props()[prop_name]["place" + suffix]
	var texture := AtlasTexture.new()
	texture.atlas = load(SHEET) as Texture2D
	texture.region = Rect2(place[0], place[1], place[2], place[3])
	return texture


static func save(resource: Resource, path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		push_error("Could not save %s: %s" % [path, error_string(error)])
	else:
		resource.take_over_path(path)
	return error == OK


static func save_scene(root: Node, path: String) -> bool:
	_own(root, root)
	var scene := PackedScene.new()
	if scene.pack(root) != OK:
		push_error("Could not pack " + path)
		return false
	return save(scene, path)


static func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = root
		if child.scene_file_path.is_empty():
			_own(child, root)


static func add(parent: Node, child: Node, node_name: String) -> Node:
	child.name = node_name
	parent.add_child(child, true)
	return child


static func vec(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])
