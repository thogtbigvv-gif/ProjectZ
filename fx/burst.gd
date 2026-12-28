class_name Burst
extends CPUParticles2D
## A few flying pixels, e.g. blood or splinters. Removes itself.

const HEIGHT_PX := 30.0


## `at` is a point on the ground; the burst appears at chest height above it.
static func spawn(parent: Node, at: Vector2, towards: Vector2, tint: Color, count: int) -> void:
	var burst := Burst.new()
	burst.position = at
	burst.z_index = 1
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = count
	burst.lifetime = 0.42
	burst.direction = (towards + Vector2(0, -0.5)).normalized()
	burst.spread = 38.0
	burst.gravity = Vector2(0, 260)
	burst.initial_velocity_min = 35.0
	burst.initial_velocity_max = 95.0
	burst.scale_amount_min = 1.0
	burst.scale_amount_max = 2.0
	burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	burst.emission_points = PackedVector2Array([Vector2(0, -HEIGHT_PX), Vector2(2, -HEIGHT_PX - 4), Vector2(-2, -HEIGHT_PX + 4)])
	burst.color = tint
	burst.finished.connect(burst.queue_free)
	parent.add_child(burst)
	burst.emitting = true
