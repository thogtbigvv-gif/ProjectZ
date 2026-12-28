class_name Corpse
extends Node2D
## What is left of a zombie. Can be searched like any container.

const SCENE := "res://entities/corpse/corpse.tscn"

var entity_id: StringName
var config: ZombieConfig
var facing: int = Facing.S

@onready var container: LootContainer = $Container
@onready var animator: DirectionalAnimator = $Animator


## Takes the place of `zombie`, falling over where it stood.
static func replace(zombie: Zombie) -> Corpse:
	var corpse := create(zombie.config, zombie.facing, StringName("corpse:" + zombie.entity_id))
	corpse.position = zombie.position
	zombie.add_sibling(corpse)
	corpse.animator.trigger(&"death", corpse.facing)
	return corpse


static func create(of_config: ZombieConfig, towards: int, id: StringName) -> Corpse:
	var corpse := (load(SCENE) as PackedScene).instantiate() as Corpse
	corpse.config = of_config
	corpse.facing = towards
	corpse.entity_id = id
	return corpse


func _ready() -> void:
	add_to_group(&"corpses")
	animator.sprite_frames = config.frames
	animator.show_action(&"death", facing)


## Already lying there, e.g. after loading.
func settle() -> void:
	animator.pause()
	animator.frame = animator.sprite_frames.get_frame_count(animator.animation) - 1
