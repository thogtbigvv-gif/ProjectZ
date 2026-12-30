class_name InputNames
extends RefCounted
## What the keys and mouse buttons are called that do something, on this player's keyboard.

## Everything one needs to know to play: the text, and the actions whose keys belong to it.
const CONTROLS: Array[Array] = [
	["CONTROL_MOVE", [&"move_up", &"move_left", &"move_down", &"move_right"]],
	["CONTROL_RUN", [&"run"]], ["CONTROL_CROUCH", [&"crouch"]],
	["CONTROL_ATTACK", [&"attack"]], ["CONTROL_SHOVE", [&"shove"]], ["CONTROL_DODGE", [&"dodge"]],
	["CONTROL_USE", [&"interact"]], ["CONTROL_INVENTORY", [&"inventory"]], ["CONTROL_CRAFT", [&"craft"]], ["CONTROL_SELF", [&"self"]], ["CONTROL_PAUSE", [&"pause"]],
]
## The same for a phone: the text, and the picture on the button.
const TOUCH_CONTROLS: Array[Array] = [
	["TOUCH_MOVE", "stick"], ["TOUCH_ATTACK", "attack"], ["TOUCH_USE", "interact"], ["TOUCH_SHOVE", "shove"], ["TOUCH_RUN", "run"],
	["TOUCH_DODGE", "dodge"], ["TOUCH_CROUCH", "crouch"], ["TOUCH_INVENTORY", "bag"], ["TOUCH_PAUSE", "pause"], ["TOUCH_ZOOM", "zoom"],
]
const BUTTONS: Dictionary[MouseButton, String] = {MOUSE_BUTTON_LEFT: "BUTTON_LEFT", MOUSE_BUTTON_RIGHT: "BUTTON_RIGHT"}


## A mouse button if there is one, as these are the first to be tried, or else a key.
static func of(action: StringName) -> String:
	var result := "?"
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index in BUTTONS:
			return TranslationServer.translate(BUTTONS[(event as InputEventMouseButton).button_index])
		if event is InputEventKey and result == "?":
			result = _get_key_name((event as InputEventKey).physical_keycode)
	return result


static func of_all(actions: Array) -> String:
	var names := actions.map(of)
	return ("" if names.all(func(key: String) -> bool: return key.length() == 1) else " ").join(PackedStringArray(names))


static func _get_key_name(physical: Key) -> String:
	if physical == KEY_ESCAPE:
		return "Esc"
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(physical)
	return OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(physical))
