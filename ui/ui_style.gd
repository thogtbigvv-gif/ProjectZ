class_name UiStyle
extends RefCounted
## The look of the interface in one place: what the colours mean and how large things are
## under a mouse and under a finger. Shapes and fonts are in ui/theme.tres.
##
## What is fine is bone grey and quiet. A colour always means something, and never without a word.

const TEXT := Color("e2e0d6")
## Bars that are full enough.
const BAR := Color("b3b1a6")
const DIM := Color("9da0a3")
const FAINT := Color("62646c")
const LINE := Color("2b2d37")
const WELL := Color("15161d")
const INK := Color("0d0e14")
const WARN := Color("d9a94f")
const DANGER := Color("d2614f")
const COLD := Color("9cc6dc")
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

const TEXT_PC := 8
const TEXT_TOUCH := 16
const HEADING_PC := 16
const HEADING_TOUCH := 24
## Space above and below the text of a button. A finger needs 40 px in all.
const MARGINS_PC := Vector2(5, 6)
const MARGINS_TOUCH := Vector2(11, 12)
const ROOMY_BUTTONS: Array[StringName] = [&"Button", &"ListButton"]

static var is_touch := false


## Changes the size of all texts and buttons at once.
static func set_touch(enabled: bool) -> void:
	is_touch = enabled
	var theme := load("res://ui/theme.tres") as Theme
	theme.default_font_size = get_text_size()
	theme.set_font_size(&"font_size", &"Heading", HEADING_TOUCH if enabled else HEADING_PC)
	var margins := MARGINS_TOUCH if enabled else MARGINS_PC
	for type in ROOMY_BUTTONS:
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var box := theme.get_stylebox(state, type)
			box.content_margin_top = margins.x
			box.content_margin_bottom = margins.y


static func get_text_size() -> int:
	return TEXT_TOUCH if is_touch else TEXT_PC


static func color_of(level: Condition.Level) -> Color:
	return [TEXT, COLD, WARN, DANGER][level]


static func get_category_icon(category: ItemDefinition.Category) -> StringName:
	return CATEGORIES[category][0]


static func get_category_color(category: ItemDefinition.Category) -> Color:
	return CATEGORIES[category][1]


## A little triangle of whole pixels, five wide. `at` is its upper left corner.
static func draw_arrow(on: CanvasItem, at: Vector2, unit: float, color: Color, points_down: bool) -> void:
	for row in 3:
		var width := 5 - 2 * (row if points_down else 2 - row)
		on.draw_rect(Rect2(at + Vector2((5 - width) * 0.5, row) * unit, Vector2(width, 1) * unit), color)


## Gives every button below `root` its sound.
static func add_sounds(root: Node) -> void:
	for button: Button in root.find_children("*", "Button", true, false):
		button.pressed.connect(Sounds.play_interface.bind(&"ui_click"))
