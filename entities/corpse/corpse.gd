class_name Corpse
extends Node2D
## What is left of a zombie. Can be searched like any container.

const PREFIX := "corpse:"
const SCENE := "res://entities/corpse/corpse.tscn"

var entity_id: StringName
var config: ZombieConfig
var facing: int = Facing.S
## When it fell, on the GameClock.
var since := 0.0

@onready var container: LootContainer = $Container
@onready var animator: DirectionalAnimator = $Animator


## Takes the place of `zombie`, falling over where it stood.
static func replace(zombie: Zombie) -> Corpse:
	var corpse := create(zombie.config, zombie.facing, id_for(zombie.entity_id))
	corpse.position = zombie.position
	zombie.add_sibling(corpse)
	if zombie.is_down():
		corpse.lie_still()
	else:
		corpse.animator.trigger(&"death", corpse.facing)
	return corpse


static func id_for(zombie_id: StringName) -> StringName:
	return StringName(PREFIX + zombie_id)


static func create(of_config: ZombieConfig, towards: int, id: StringName) -> Corpse:
	var corpse := (load(SCENE) as PackedScene).instantiate() as Corpse
	corpse.config = of_config
	corpse.facing = towards
	corpse.entity_id = id
	return corpse


func _ready() -> void:
	add_to_group(&"corpses")
	animator.sprite_frames = config.frames
	animator.self_modulate = Zombie.tint_of(entity_id.trim_prefix(PREFIX))
	animator.show_action(&"death", facing)


func save_state() -> Dictionary:
	return {type = String(config.id), position = SaveFile.pack_point(position), facing = facing, since = snappedf(since, 0.01)}


## It fell some time ago and is lying there already.
func load_state(state: Dictionary) -> void:
	position = SaveFile.unpack_point(state.get("position"))
	facing = posmod(int(state.get("facing", facing)), Facing.COUNT)
	var clock := GameClock.find(self)
	since = state.get("since", clock.minutes if clock != null else 0.0)
	lie_still()


## Skips the fall.
func lie_still() -> void:
	animator.show_action(&"death", facing)
	animator.pause()
	animator.frame = animator.sprite_frames.get_frame_count(animator.animation) - 1
