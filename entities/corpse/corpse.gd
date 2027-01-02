class_name Corpse
extends Node2D
## What is left of a zombie. Can be searched like any container. Once nothing is left in it, there
## is no reason to come back to it, and the next day it is gone, see is_over().

const PREFIX := "corpse:"
const SCENE := "res://entities/corpse/corpse.tscn"
## It lies there for at least so long after it was emptied, so the one of four in the morning is
## not gone at five.
const REST_HOURS := 3.0
const FADE_SECONDS := 4.0

var entity_id: StringName
var config: ZombieConfig
var facing: int = Facing.S
## When it fell, on the GameClock.
var since := 0.0
## When he was seen to have taken the last thing out of it, or -1 while there is something in it.
var emptied := -1.0

@onready var container: LootContainer = $Container
@onready var animator: DirectionalAnimator = $Animator


## Takes the place of `zombie`, falling over where it stood.
static func replace(zombie: Zombie) -> Corpse:
	var corpse := create(zombie.config, zombie.facing, id_for(zombie.entity_id))
	zombie.add_sibling(corpse)
	corpse.global_position = zombie.get_ground_point()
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
	var clock := GameClock.find(self)
	if clock != null:
		look(clock.minutes)
	var state := {type = String(config.id), position = SaveFile.pack_point(position), facing = facing, since = snappedf(since, 0.01)}
	if emptied >= 0.0:
		state.emptied = snappedf(emptied, 0.01)
	return state


## It fell some time ago and is lying there already.
func load_state(state: Dictionary) -> void:
	position = SaveFile.unpack_point(state.get("position"))
	facing = posmod(int(state.get("facing", facing)), Facing.COUNT)
	var clock := GameClock.find(self)
	since = state.get("since", clock.minutes if clock != null else 0.0)
	emptied = state.get("emptied", -1.0)
	lie_still()


## Takes note of whether there is still something in it. Whoever puts something back begins anew.
func look(minutes: float) -> void:
	if not container.is_spent():
		emptied = -1.0
	elif emptied < 0.0:
		emptied = minutes


## True from the first dawn after it was emptied.
func is_over(minutes: float) -> bool:
	return emptied >= 0.0 and minutes >= get_dawn_after(emptied + REST_HOURS * 60.0)


static func get_dawn_after(minutes: float) -> float:
	var dawn := Renewal.DAWN_HOUR * 60.0
	return ceilf((minutes - dawn) / GameClock.MINUTES_PER_DAY) * GameClock.MINUTES_PER_DAY + dawn


## Before his eyes nothing is gone from one moment to the next. Nobody can search it any more,
## and a game saved meanwhile knows nothing of it.
func fade() -> void:
	remove_from_group(&"corpses")
	container.remove_from_group(&"containers")
	container.enabled = false
	var tween := create_tween()
	tween.tween_property(self, ^"modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)


## Skips the fall.
func lie_still() -> void:
	animator.show_action(&"death", facing)
	animator.pause()
	animator.frame = animator.sprite_frames.get_frame_count(animator.animation) - 1
