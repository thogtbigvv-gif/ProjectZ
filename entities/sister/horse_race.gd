class_name HorseRace
extends RefCounted
## "Racing the horses", as it is played with the ankle bones of sheep: each has a bone on the
## course and throws four others. For every one that comes to lie on the side of the horse, one's
## own goes one step ahead. Whoever is first at the end has won. The youngest begins.
##
## Only the rules. RacePanel shows them, and SisterCare knows what a game means to her.

enum Fall { HORSE, CAMEL, SHEEP, GOAT }
enum Who { HIM, HER }

const LENGTH := 7
const BONES := 4
## A bone falls on a broad side more often than on a narrow one.
const CHANCES: Array[float] = [0.24, 0.18, 0.29, 0.29]
## Letting somebody win so many times cannot be overlooked, not even by a child.
const SEEN_THROUGH := 3

var rng := RandomNumberGenerator.new()
## How far his and hers have come.
var steps: Array[int] = [0, 0]
var turn := Who.HER
## The last throw.
var thrown: Array[Fall] = []
var times_held_back := 0


func _init() -> void:
	rng.randomize()


## Throws for whoever has the turn. Returns how many steps that was. Whoever holds back turns
## the horses among them over, so that nobody gets ahead.
func throw(is_held_back := false) -> int:
	if is_over():
		return 0
	thrown.clear()
	for _i in BONES:
		var side := rng.rand_weighted(PackedFloat32Array(CHANCES)) as Fall
		thrown.append(Fall.SHEEP if is_held_back and side == Fall.HORSE else side)
	times_held_back += int(is_held_back)
	var horses := thrown.count(Fall.HORSE)
	steps[turn] = mini(steps[turn] + horses, LENGTH)
	if not is_over():
		turn = Who.HIM if turn == Who.HER else Who.HER
	return horses


func is_over() -> bool:
	return steps.max() >= LENGTH


## Only once it is over.
func get_winner() -> Who:
	return Who.HER if steps[Who.HER] >= LENGTH else Who.HIM


## She has won, and knows why.
func is_seen_through() -> bool:
	return times_held_back >= SEEN_THROUGH
