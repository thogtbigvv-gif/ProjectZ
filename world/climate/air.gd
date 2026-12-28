class_name Air
extends RefCounted
## What the air is like where somebody stands.

## Where there is no weather, as in small tests, nobody freezes.
const MILD := 20.0


static func temperature_at(who: Node2D) -> float:
	var building := District.building_at(who)
	var climate := building.get_climate() if building != null else null
	if climate != null:
		return climate.get_temperature_at(who.global_position)
	var weather := Weather.find(who)
	return weather.outdoor_temperature if weather != null else MILD


## 0 to 1. Walls keep it out.
static func wind_at(who: Node2D) -> float:
	var weather := Weather.find(who)
	if weather == null or District.building_at(who) != null:
		return 0.0
	var wind := weather.wind
	for spot: RestSpot in who.get_tree().get_nodes_in_group(&"shelters"):
		if Iso.distance(spot.global_position, who.global_position) <= spot.shelter_m:
			wind *= 1.0 - spot.shelter
	return wind
