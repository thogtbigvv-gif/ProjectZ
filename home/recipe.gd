class_name Recipe
extends Resource
## Something made out of other things: cooked on a burning stove, or made by hand. A new one is a
## file in data/home/recipes/.

const FOLDER := "res://data/home/recipes/"

## Where it can be made. What needs nothing but hands can also be made at the bench.
enum Place { STOVE, BENCH, ANYWHERE }

@export var id: StringName
## Empty if it is called like what comes out of it.
@export var name_key := ""
@export var order := 0
@export var place := Place.STOVE
## Item ID -> number.
@export var costs: Dictionary[StringName, int] = {}
@export var makes: StringName
@export var count := 1
## What is left over, such as an empty bottle or a pelt. Item ID -> number.
@export var leaves: Dictionary[StringName, int] = {}
## Game minutes of fuel it takes out of the fire.
@export var fuel_minutes := 0.0
@export var seconds := 4.0

@export_group("What it takes")
## One of Tools.KINDS. Empty for bare hands.
@export var tool: StringName
## How good he has to be at it, see Skill.
@export var skill: StringName = &"craft"
@export_range(0, 5) var level := 0
## What has to be built in the house first, see HomeUpgrade.
@export var upgrade: StringName
## Item ID of the book it stands in, and the chapter; 0 means that he has to know all of it.
@export var book: StringName
@export var chapter := 0

static var _all: Array[Recipe] = []


## All that can be made in one of these places, in their order.
static func get_all(places: Array[Place]) -> Array[Recipe]:
	return get_everything().filter(func(recipe: Recipe) -> bool: return recipe.place in places)


static func get_everything() -> Array[Recipe]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			_all.append(load(FOLDER + file) as Recipe)
		_all.sort_custom(func(a: Recipe, b: Recipe) -> bool: return a.order < b.order)
	return _all


func get_name_key() -> String:
	return name_key if not name_key.is_empty() else ItemDatabase.get_item(makes).name_key


## Tells `work` what it takes besides tools and material: knowledge, skill, and what has to be built.
func demand(work: Work, player: Player) -> void:
	work.demand_book(book, chapter, player)
	work.demand_skill(skill, level, player)
	if upgrade.is_empty():
		return
	var home := Home.find(player)
	var is_there := home != null and home.has(upgrade)
	var title := TranslationServer.translate(Home.find_upgrade(upgrade).name_key)
	work.needs.append(Work.Need.new(title, is_there, &"house"))
	if not is_there and work.problem.is_empty():
		work.problem = TranslationServer.translate("NEEDS_UPGRADE") % title


## Everything that comes out of it, `count` pieces and what is left over.
func make(pieces: int, condition: float) -> Array[ItemStack]:
	var made: Array[ItemStack] = []
	var wanted: Dictionary[StringName, int] = {makes: pieces}
	wanted.merge(leaves)
	for item in wanted:
		var left := wanted[item]
		while left > 0:
			var stack := ItemDatabase.make(item, left, condition)
			left -= stack.count
			made.append(stack)
	return made
