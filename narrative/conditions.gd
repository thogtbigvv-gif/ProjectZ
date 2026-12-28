class_name Conditions
extends RefCounted
## Decides whether something in the story applies now. A condition is a line such as
## "chapter >= 2", "part == evening", "her_food < 40", "home" or "not flag.met_neighbour",
## or several of them with "or" between. All of a list have to be true. The names are explained in Facts.

const OPERATORS: Array[String] = ["<=", ">=", "==", "!=", "<", ">"]

static var _parsed: Dictionary[String, Array] = {}


static func are_met(all: Array, facts: Facts) -> bool:
	for condition: String in all:
		if not is_met(condition, facts):
			return false
	return true


static func is_met(condition: String, facts: Facts) -> bool:
	for parts: Array in parse(condition):
		if _holds(parts, facts):
			return true
	return false


## [[name, operator, value], ...], one of which has to be true.
static func parse(condition: String) -> Array:
	if not _parsed.has(condition):
		_parsed[condition] = Array(condition.split(" or ")).map(_parse)
	return _parsed[condition]


static func _holds(parts: Array, facts: Facts) -> bool:
	var value: Variant = facts.get_value(parts[0])
	match parts[1]:
		"is":
			return bool(value)
		"not":
			return not bool(value)
		"==":
			return str(value) == parts[2] if value is String or value is StringName else is_equal_approx(float(value), float(parts[2]))
		"!=":
			return str(value) != parts[2] if value is String or value is StringName else not is_equal_approx(float(value), float(parts[2]))
	var number := float(value)
	var limit := float(parts[2])
	match parts[1]:
		"<": return number < limit
		">": return number > limit
		"<=": return number <= limit
	return number >= limit


## [name, operator, value]. Reports what it cannot read, for the tests.
static func _parse(condition: String) -> Array:
	var words := condition.split(" ", false)
	if words.size() == 1:
		return [words[0], "is", ""]
	if words.size() == 2 and words[0] == "not":
		return [words[1], "not", ""]
	if words.size() == 3 and words[1] in OPERATORS:
		return [words[0], words[1], words[2]]
	push_error("Not a condition: " + condition)
	return ["", "is", ""]
