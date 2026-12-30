class_name SisterActivity
extends RefCounted
## Something she does for a while: where, in which pose, when it suits her, and what it does
## for her. Read from data/sister/activities.json; a new one needs no code.

const FILE := "res://data/sister/activities.json"

var id: StringName
## ActivitySpot.id of the places where it can be done.
var spots: Array[StringName] = []
## Animation, see tools/art/characters.py.
var pose: StringName = &"idle"
## Game minutes, from and to.
var minutes := Vector2(20, 40)
## Hours of the day, from and to.
var hours := Vector2(7, 21)
var weight := 1.0
## Conditions for it, see Conditions.
var when := []
## Joy per hour.
var joy := 0.0
## GiftProperties.activity: with toys of that kind it is more fun.
var likes: StringName
## Her brother can ask her to do it.
var can_be_asked := false
## Topic of what she says when she begins, or empty.
var says: StringName
## A yawn, a wave or a jump when she gets there, if she is well.
var gesture: StringName
## She runs.
var is_hurried := false
## Nothing keeps her eyes busy: she turns to her brother when he is near.
var faces_him := false

static var _all: Dictionary[StringName, SisterActivity] = {}


static func get_all() -> Dictionary[StringName, SisterActivity]:
	if _all.is_empty():
		for data: Dictionary in (load(FILE) as JSON).data:
			var activity := SisterActivity.new()
			activity.id = StringName(data.id)
			activity.spots.assign((data.spots as Array).map(func(spot: String) -> StringName: return StringName(spot)))
			activity.pose = StringName(data.get("pose", "idle"))
			activity.minutes = _pair(data.get("minutes", [20, 40]))
			activity.hours = _pair(data.get("hours", [7, 21]))
			activity.weight = data.get("weight", 1.0)
			activity.when = data.get("when", [])
			activity.joy = data.get("joy", 0.0)
			activity.likes = StringName(data.get("likes", ""))
			activity.can_be_asked = data.get("ask", false)
			activity.says = StringName(data.get("says", ""))
			activity.gesture = StringName(data.get("gesture", ""))
			activity.is_hurried = data.get("hurry", false)
			activity.faces_him = data.get("faces_him", false)
			_all[activity.id] = activity
	return _all


static func find(wanted: StringName) -> SisterActivity:
	return get_all().get(wanted)


## Translation key for "is drawing a picture".
func get_name_key() -> String:
	return "DOING_" + String(id).to_upper()


## Done where her brother is, and over when he goes.
func is_with_him() -> bool:
	return &"him" in spots


## Not on her feet, but awake.
func is_seated() -> bool:
	return pose not in [&"idle", &"sweep", &"sleep"]


static func _pair(value: Array) -> Vector2:
	return Vector2(value[0], value[1])
