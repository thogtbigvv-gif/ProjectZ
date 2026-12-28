class_name Damage
extends RefCounted
## All damage formulas in one place. No state and no dice in here, so every number can
## be checked: callers pass the random part in.

const CRITICAL_FACTOR := 2.0
## A weapon keeps its full effect down to this condition...
const WORN_BELOW := 0.5
## ...and has this much left when it is about to break.
const WORST_CONDITION_FACTOR := 0.65
## The same for the attacker's stamina.
const TIRED_BELOW := 0.3
const WORST_ENERGY_FACTOR := 0.55
## Against somebody lying on the ground.
const DOWNED_FACTOR := 1.5
## Below this share of stamina blows get slower, up to this much when there is none left.
const SLOW_BELOW := 0.5
const SLOWEST_SWING := 1.35


## `luck` 0..1 picks a value between the weapon's minimum and maximum damage.
static func from_weapon(weapon: WeaponProperties, luck: float, condition: float, energy: float, is_critical: bool) -> float:
	return lerpf(weapon.damage_min, weapon.damage_max, luck) * condition_factor(condition) * energy_factor(energy) \
			* (CRITICAL_FACTOR if is_critical else 1.0)


static func condition_factor(condition: float) -> float:
	return lerpf(WORST_CONDITION_FACTOR, 1.0, clampf(condition / WORN_BELOW, 0.0, 1.0))


static func energy_factor(energy: float) -> float:
	return lerpf(WORST_ENERGY_FACTOR, 1.0, clampf(energy / TIRED_BELOW, 0.0, 1.0))


## How much longer a blow takes.
static func swing_time_factor(energy: float) -> float:
	return lerpf(SLOWEST_SWING, 1.0, clampf(energy / SLOW_BELOW, 0.0, 1.0))


## What gets through clothing. `protection` is the share that is absorbed.
static func after_protection(amount: float, protection: float) -> float:
	return amount * (1.0 - clampf(protection, 0.0, 1.0))
