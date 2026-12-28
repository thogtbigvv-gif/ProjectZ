class_name BakeUtil
extends RefCounted
## Helpers shared by the bake scripts.

const ART := "res://assets/prototype/"


static func read_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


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
