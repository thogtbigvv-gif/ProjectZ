class_name ScreenArea
extends RefCounted
## Keeps UI clear of notches, rounded corners and gesture bars, and its pixels whole.

const PADDING := 8.0
## The smallest scale that is rounded down. Below it the interface would become too small to
## read, so odd pixels are the lesser evil.
const LEAST_SCALE := 2.0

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


## `layer_scale` is the scale of the CanvasLayer the control lives on. What is below it is text and
## symbols, which are smooth; whatever shows a picture of the world sets its own filter.
static func apply(control: Control, layer_scale := 1.0) -> void:
	var rect := get_safe_rect(control.get_viewport())
	control.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position / layer_scale
	control.size = rect.size / layer_scale


## Makes a panel as small as it can be, on its anchor. It then grows from there to the size of what
## is in it, in the directions it is set to. (reset_size() keeps the upper left corner instead, and
## a text that needs one more line would push the panel out of the screen.)
static func shrink(panel: Control, offset_y := 0.0) -> void:
	panel.offset_left = 0.0
	panel.offset_right = 0.0
	panel.offset_top = offset_y
	panel.offset_bottom = offset_y


## In a window that is not a multiple of 640x360, letters would get strokes of uneven width.
## Shows a little more of the world instead.
static func use_whole_pixels(window: Window) -> void:
	var base := Vector2(window.content_scale_size)
	var scale := minf(window.size.x / base.x, window.size.y / base.y)
	var factor := floorf(scale) / scale if scale >= LEAST_SCALE else 1.0
	if not is_equal_approx(factor, window.content_scale_factor):
		window.content_scale_factor = factor
