class_name ZombieAttackState
extends ZombieState
## One committed lunge. It can be dodged: the hit only lands if the target is still
## close and in front when the arms come down.

const HIT_RANGE_TOLERANCE := 1.25
const HIT_HALF_ANGLE := deg_to_rad(70.0)

var _landed := false


func enter() -> void:
	_landed = false
	animation = &"attack"
	zombie.halt()
	zombie.animator.trigger(animation, zombie.facing)
	zombie.flash(Zombie.WIND_UP, zombie.config.attack_hit_time)


func exit() -> void:
	animation = &""
	zombie.attack_ready_in = zombie.config.attack_cooldown


func physics(delta: float) -> void:
	super(delta)
	if not _landed and time >= zombie.config.attack_hit_time:
		_landed = true
		_try_hit()
	if time >= zombie.config.attack_total_time:
		zombie.change_state(&"chase")


func _try_hit() -> void:
	var target := zombie.get_target()
	if target == null:
		return
	var offset := Iso.to_ground(target.global_position - zombie.global_position)
	if offset.length() > zombie.config.attack_range * HIT_RANGE_TOLERANCE or absf(zombie.look.angle_to(offset)) > HIT_HALF_ANGLE:
		target.notice_miss(zombie)
		return
	if zombie.perception.has_clear_line(target.global_position):
		target.receive_hit(zombie.config.attack_damage, zombie)
