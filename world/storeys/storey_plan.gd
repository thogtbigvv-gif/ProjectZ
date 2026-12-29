class_name StoreyPlan
extends Resource
## One floor of the block: what has to be known about it while nobody is there. Written by
## tools/bake/district_baker.gd. The floor itself is a Building like any other, in `scene`.

## 0 is the ground floor, which belongs to the district and is always there.
@export var level := 0
@export_file("*.tscn") var scene := ""
@export var entity_id: StringName
@export var name_key := ""
## Where it stands, in tiles. See Storeys.
@export var origin := Vector2.ZERO
## Where one stands after having come up from below, and down from above, in tiles from the
## origin. INF where no stairs lead there.
@export var from_below := Vector2.INF
@export var from_above := Vector2.INF
## Entity ID -> where in tiles from the origin. Those who were left behind here.
@export var residents: Dictionary[StringName, Vector2] = {}
## Entity ID -> from which SandboxSettings.zombie_amount on.
@export var resident_amounts: Dictionary[StringName, float] = {}
## Entity ID -> the middle of the doorway in tiles from the origin.
@export var doors: Dictionary[StringName, Vector2] = {}
## Those through which one gets as long as nobody has touched them.
@export var open_doors: Array[StringName] = []
