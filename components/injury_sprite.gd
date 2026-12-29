class_name InjurySprite
extends OverlaySprite
## Draws a wound, or the bandage on it.

enum Place { ARM, LEG }

## Loaded together with the player: a blow must not make the game wait for the picture of it.
const SHEETS: Array[SpriteFrames] = [
	preload("res://assets/prototype/characters/worn/wound_arm_frames.tres"),
	preload("res://assets/prototype/characters/worn/wound_leg_frames.tres"),
	preload("res://assets/prototype/characters/worn/bandage_frames.tres"),
	preload("res://assets/prototype/characters/worn/bandage_soaked_frames.tres"),
]

@export var injuries: InjuriesComponent
@export var place := Place.ARM

var _look: StringName = &""


func _ready() -> void:
	super()
	injuries.changed.connect(_update_look)
	_update_look()


func _update_look() -> void:
	var look := injuries.get_arm_look() if place == Place.ARM else injuries.get_leg_look()
	if look != _look:
		_look = look
		set_look("worn/%s" % look if not look.is_empty() else "")
