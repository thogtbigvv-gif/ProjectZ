extends Node
## Autoload "NoiseBus". Everything audible to AI goes through here, so emitters
## (footsteps, doors, later gunshots and alarms) and listeners never meet.

signal noise_made(position: Vector2, radius_m: float, source: Node)

## Share of every radius that is left over the wind. Set by the weather.
var carry := 1.0


func emit_noise(position: Vector2, radius_m: float, source: Node) -> void:
	if radius_m > 0.0:
		noise_made.emit(position, radius_m * carry, source)
