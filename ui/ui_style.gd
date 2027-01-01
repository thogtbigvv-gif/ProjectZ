class_name UiStyle
extends RefCounted
## The look of the interface in one place: what the colours mean and how large things are
## under a mouse and under a finger. Shapes and fonts are in ui/theme.tres.
##
## What is fine is bone grey and quiet. A colour always means something, and never without a word.

const TEXT := Color("e2e0d6")
## Bars that are full enough.
const BAR := Color("d3cfc0")
## The same for his breath, which comes and goes: cooler, so that the two are never mixed up.
const BREATH := Color("8fb3aa")
## Something gets better: what he learns, and nothing else.
const GROWTH := Color("a8c686")
const DIM := Color("9da0a3")
const FAINT := Color("74767e")
## A strip that carries words over the world: dark enough for them over fresh snow (4.5 : 1).
const STRIP := Color("0d0e14e0")
## Hours of darkness, where the day is drawn as a line.
const NIGHT := Color("39435f")
const LINE := Color("2b2d37")
const WELL := Color("15161d")
const INK := Color("0d0e14")
const WARN := Color("d9a94f")
const DANGER := Color("ec7a66")
const COLD := Color("9cc6dc")
## Whose words they are, in the subtitles. Muted, none of them is a warning.
const HIS_VOICE := Color("a9c0a6")
const HER_VOICE := Color("d8b4c0")
## What kind of thing something is: a tint behind it in the grid, and its icon beside the name.
## Muted, so that none of them is taken for a warning.
const CATEGORIES: Dictionary[ItemDefinition.Category, Array] = {
	ItemDefinition.Category.FOOD: [&"food", Color("8f7f52")],
	ItemDefinition.Category.DRINK: [&"water", Color("4f7a90")],
	ItemDefinition.Category.MEDICAL: [&"medical", Color("5f8f72")],
	ItemDefinition.Category.WEAPON: [&"weapon", Color("8f6a60")],
	ItemDefinition.Category.TOOL: [&"tool", Color("737985")],
	ItemDefinition.Category.CLOTHING: [&"clothing", Color("75688f")],
	ItemDefinition.Category.BAG: [&"bag", Color("75688f")],
	ItemDefinition.Category.MATERIAL: [&"material", Color("7a6a58")],
	ItemDefinition.Category.TOY: [&"toy", Color("9a6f88")],
}

const TEXT_PC := 9
const TEXT_TOUCH := 13
## Theme type -> how large its text is for a mouse and for a finger. The rest is TEXT_*.
const SIZES: Dictionary[StringName, Vector2i] = {&"Heading": Vector2i(14, 18), &"Strong": Vector2i(9, 13), &"Small": Vector2i(8, 11), &"Story": Vector2i(13, 15)}
## The icons beside a line of text.
const ICON_PC := 10.0
const ICON_TOUCH := 14.0
## Space above and below the text of a button. A finger needs 40 px in all.
const MARGINS_PC := Vector2(5, 5)
const MARGINS_TOUCH := Vector2(12, 12)
const ROOMY_BUTTONS: Array[StringName] = [&"Button", &"ListButton", &"MainButton"]
## A panel comes up from so far below, in so many seconds. It can be used from the first moment on.
const RISE_PX := 4.0
const RISE_SECONDS := 0.12

static var is_touch := false

static var _message_boxes: Dictionary[Condition.Level, SoftBox] = {}


## Changes the size of all texts and buttons at once.
static func set_touch(enabled: bool) -> void:
	is_touch = enabled
	var theme := load("res://ui/theme.tres") as Theme
	theme.default_font_size = get_text_size()
	for type in SIZES:
		theme.set_font_size(&"font_size", type, SIZES[type].y if enabled else SIZES[type].x)
	var margins := MARGINS_TOUCH if enabled else MARGINS_PC
	for type in ROOMY_BUTTONS:
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var box := theme.get_stylebox(state, type)
			box.content_margin_top = margins.x
			box.content_margin_bottom = margins.y


static func get_text_size() -> int:
	return TEXT_TOUCH if is_touch else TEXT_PC


static func get_icon_size() -> float:
	return ICON_TOUCH if is_touch else ICON_PC


## A picture in a list or beside a text. Things of the world stay as they are drawn, pixel by
## pixel; a symbol gets the size it needs, `factor` times that of the icons in the text.
static func show_picture(on: TextureRect, texture: Texture2D, factor := 1.6) -> void:
	var is_symbol := Mark.is_symbol(texture)
	on.texture = texture
	on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if is_symbol else CanvasItem.TEXTURE_FILTER_NEAREST
	on.expand_mode = TextureRect.EXPAND_IGNORE_SIZE if is_symbol else TextureRect.EXPAND_KEEP_SIZE
	on.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if is_symbol else TextureRect.STRETCH_KEEP_CENTERED
	on.custom_minimum_size = Vector2.ONE * get_icon_size() * factor if is_symbol else Vector2.ZERO


## `layer` has just been opened: it fades in while it rises a little. Only for the eye.
static func rise(layer: CanvasLayer, content: CanvasItem) -> void:
	content.modulate.a = 0.0
	layer.offset.y = RISE_PX
	var tween := content.create_tween().set_parallel()
	tween.tween_property(content, "modulate:a", 1.0, RISE_SECONDS)
	tween.tween_property(layer, "offset:y", 0.0, RISE_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


static func color_of(level: Condition.Level) -> Color:
	return [TEXT, COLD, WARN, DANGER][level]


## A strip with an edge in the colour of what it says: how serious it is, before one has read it.
static func get_message_box(level: Condition.Level) -> SoftBox:
	if not _message_boxes.has(level):
		var box := (load("res://ui/theme.tres") as Theme).get_stylebox(&"panel", &"Strip").duplicate() as SoftBox
		box.edge = DIM if level == Condition.Level.FINE else color_of(level)
		box.content_margin_left += 3.0
		_message_boxes[level] = box
	return _message_boxes[level]


static func get_category_icon(category: ItemDefinition.Category) -> StringName:
	return CATEGORIES[category][0]


static func get_category_color(category: ItemDefinition.Category) -> Color:
	return CATEGORIES[category][1]


## A little triangle around `centre`, as wide as it is told.
static func draw_arrow(on: CanvasItem, centre: Vector2, width: float, color: Color, points_down: bool) -> void:
	var half := Vector2(width * 0.5, width * 0.3)
	var points := PackedVector2Array([centre - half, centre + Vector2(half.x, -half.y), centre + Vector2(0, half.y)])
	if not points_down:
		points = PackedVector2Array([centre - Vector2(0, half.y), centre + half, centre + Vector2(-half.x, half.y)])
	Smooth.fill(on.get_canvas_item(), points, color, color)


## Gives every button below `root` its sound.
static func add_sounds(root: Node) -> void:
	for button: Button in root.find_children("*", "Button", true, false):
		button.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
