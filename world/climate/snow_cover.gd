class_name SnowCover
extends Node
## How deep the snow of the great cold lies can be seen: it covers the ground of the district, lies
## on the roof of the house and against its walls, and the cold comes in as frost. The pictures are
## UpgradeParts like everything else that comes and goes at the house, with the names below. Nothing
## of this is saved: it follows from the Season and from how warm the house is.

const WINTER := &"winter"
const FROST := &"frost"
const HOAR := &"hoar"
## Depth from which the parts of each level are there.
const LEVELS: Array[float] = [0.3, 0.6, 0.97]
## At this depth nothing of the ground is to be seen any more.
const COVERED_AT := 0.6
## Degrees in the room in which they live, below which the ferns on the panes grow together, and in
## the store room, below which its walls turn white. It takes a little more to melt them.
const THICK_BELOW := 11.0
const HOAR_BELOW := -3.0
const MELTS_AFTER := 3.0

@export var season: Season
@export var clock: GameClock

## Level of each, see the names.
var levels: Dictionary[StringName, int] = {WINTER: 0, FROST: 0, HOAR: 0}


func _ready() -> void:
	clock.ticked.connect(refresh)


## Share of the ground that is under deep snow.
func get_cover() -> float:
	return clampf(season.depth / COVERED_AT, 0.0, 1.0)


func refresh() -> void:
	var district := get_tree().get_first_node_in_group(&"district") as District
	if district == null:
		return
	district.cover_with_snow(get_cover())
	levels[WINTER] = LEVELS.filter(func(from: float) -> bool: return season.depth >= from).size()
	_feel_the_cold()
	for part: UpgradePart in get_tree().get_nodes_in_group(&"upgrade_parts"):
		if part.upgrade in levels:
			part.show_level(levels[part.upgrade])


func _feel_the_cold() -> void:
	var home := Home.find(self)
	if levels[WINTER] == 0 or home == null:
		levels[FROST] = 0
		levels[HOAR] = 0
		return
	var is_thick := home.get_temperature() < THICK_BELOW + (MELTS_AFTER if levels[FROST] > 1 else 0.0)
	levels[FROST] = 2 if is_thick else 1
	levels[HOAR] = int(home.get_coldest() < HOAR_BELOW + (MELTS_AFTER if levels[HOAR] > 0 else 0.0))
