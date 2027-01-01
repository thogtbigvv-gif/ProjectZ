class_name PlayerMotion
extends RefCounted
## How the survivor's body gets going, turns and comes to a stop. It has weight, but it does
## what it is told: every change begins at once and only the end of it takes a moment.
## Ground space, metres and seconds. Knows nothing about keys, collisions or animation.

## Two keys are never let go of in the same instant. If the direction changed less than this
## long before the end, the one before was meant.
const SLIP_SECONDS := 0.08
const SLIP_ANGLE := deg_to_rad(50.0)
## Above this speed one has to plant the feet before turning back.
const PLANT_ABOVE := 1.9
## The part of the turning rate that is left while doing so.
const PLANTED_TURN := 0.12

var velocity := Vector2.ZERO
## Where the chest points. Length 1.
var heading := Vector2.DOWN
## Digging in the heels: still going the old way, but wanting to go back.
var is_planting := false

var _config: PlayerConfig
## Where the chest should point, and what it was before the last change.
var _aim := Vector2.DOWN
var _aim_before := Vector2.DOWN
var _aim_age := 0.0
var _was_moving := false


func _init(config: PlayerConfig) -> void:
	_config = config


## One step of walking. `wanted` is the direction on the ground, length 0..1. `agility` is 1
## for somebody healthy with empty pockets, less for the loaded and the hurt, more with practice.
func steer(wanted: Vector2, top_speed: float, agility: float, delta: float) -> void:
	_aim_age += delta
	var goal := Vector2.ZERO
	var tilt := minf(wanted.length(), 1.0)
	is_planting = false
	if tilt > 0.0:
		var direction := wanted.normalized()
		_look_towards(direction)
		is_planting = velocity.length() > PLANT_ABOVE and velocity.normalized().dot(direction) < -0.3
		goal = direction * tilt * top_speed * _get_drive(direction)
	elif _was_moving and _aim_age < SLIP_SECONDS and absf(_aim.angle_to(_aim_before)) < SLIP_ANGLE:
		_aim = _aim_before
	_was_moving = tilt > 0.0
	var pace := clampf(velocity.length() / _config.run_speed, 0.0, 1.0)
	turn(deg_to_rad(lerpf(_config.turn_rate_deg, _config.run_turn_rate_deg, pace)) * (PLANTED_TURN if is_planting else 1.0) * maxf(agility, 1.0), delta)
	approach(goal, agility, delta)


## Changes the velocity towards `goal` as fast as legs can.
func approach(goal: Vector2, agility: float, delta: float) -> void:
	var change := goal - velocity
	var pace := clampf(velocity.length() / _config.run_speed, 0.0, 1.0)
	var push := lerpf(_config.acceleration, _config.run_acceleration, pace)
	# Speeding up is work. Braking and going round a corner is only a matter of grip.
	var is_forward := 1.0 if velocity.is_zero_approx() else clampf(change.normalized().dot(velocity.normalized()), 0.0, 1.0)
	velocity = velocity.move_toward(goal, lerpf(_config.braking, push, is_forward) * agility * delta)


## Turns the chest towards where it should point. Rate in radians per second.
func turn(rate: float, delta: float) -> void:
	heading = heading.rotated(clampf(heading.angle_to(_aim), -rate * delta, rate * delta)).normalized()


## For blows and sidesteps, which have a direction of their own.
func aim(direction: Vector2) -> void:
	_aim = direction.normalized()
	_aim_before = _aim


## At once, e.g. after loading.
func face(direction: Vector2) -> void:
	aim(direction)
	heading = _aim


func get_turn_left() -> float:
	return absf(heading.angle_to(_aim))


func stop() -> void:
	velocity = Vector2.ZERO
	is_planting = false


## What came of it, after collisions. Whoever stands against a wall has no speed to lose
## when turning away from it.
func feel(real_velocity: Vector2, wanted: Vector2) -> void:
	if velocity.dot(wanted) <= 0.0 and real_velocity.length_squared() < velocity.length_squared() * 0.25:
		velocity = real_velocity


func _look_towards(direction: Vector2) -> void:
	if absf(_aim.angle_to(direction)) > 0.09:
		_aim_before = _aim
		_aim_age = 0.0
	_aim = direction


## Nobody walks backwards at full speed: the legs wait for the chest to come round.
func _get_drive(direction: Vector2) -> float:
	return clampf(remap(heading.dot(direction), -0.25, 0.65, 0.0, 1.0), 0.0, 1.0)
