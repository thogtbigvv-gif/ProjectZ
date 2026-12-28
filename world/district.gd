class_name District
extends Node2D
## Root of a playable map. Everything that must depth-sort lives under `Sorted`.

## Area the player can reach, in tiles.
@export var playable_tiles := Rect2i(0, 0, 40, 40)
## The camera centre stays this many tiles inside the playable area.
@export var camera_inset := 2.0

@onready var sorted: Node2D = $Sorted
@onready var player_start: Marker2D = $PlayerStart


func get_camera_bounds() -> Rect2:
	return Rect2(playable_tiles).grow(-camera_inset)


func get_spawn_points() -> Array[SpawnPoint]:
	var result: Array[SpawnPoint] = []
	for node in $SpawnPoints.get_children():
		if node is SpawnPoint:
			result.append(node)
	return result
