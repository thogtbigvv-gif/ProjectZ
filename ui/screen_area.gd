class_name ScreenArea
extends RefCounted
## Keeps UI clear of notches, rounded corners and gesture bars.

const PADDING := 8.0

## Test hook: a safe rectangle in window pixels. Empty = ask the device.
static var override_safe_px := Rect2i()


## Safe rectangle in UI units.
static func get_safe_rect(viewport: Viewport) -> Rect2:
	var full := viewport.get_visible_rect()
	var safe_px := override_safe_px
	if not safe_px.has_area():
		if not OS.has_feature("mobile"):
			return full.grow(-PADDING)
		safe_px = DisplayServer.get_display_safe_area()
	var to_ui := viewport.get_stretch_transform().affine_inverse()
	return (to_ui * Rect2(safe_px)).intersection(full).grow(-PADDING)


## `layer_scale` is the scale of the CanvasLayer the control lives on.
static func apply(control: Control, layer_scale := 1.0) -> void:
	var rect := get_safe_rect(control.get_viewport())
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position / layer_scale
	control.size = rect.size / layer_scale
