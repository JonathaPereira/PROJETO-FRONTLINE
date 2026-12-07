class_name EnemyShieldbearer
extends EnemyBase

const FRONTAL_DOT: float = 0.45
const FRONT_DAMAGE_FACTOR: float = 0.40
const ARMOR_FEEDBACK_COOLDOWN_MS: int = 380

var _next_armor_feedback_msec: int = 0


func projectile_damage_factor(incoming_direction: Vector3, critical: bool, shape_index: int = -1) -> float:
	if critical or (shape_index >= 0 and not is_armor_shape(shape_index)):
		return 1.0
	var attack := Vector2(incoming_direction.x, incoming_direction.z)
	if attack.length_squared() < 0.0001:
		return 1.0
	var forward := Vector2(sin(facing_yaw), cos(facing_yaw))
	return FRONT_DAMAGE_FACTOR if attack.normalized().dot(-forward) > FRONTAL_DOT else 1.0


func present_blocked_shot(hit_position: Vector3) -> void:
	var now: int = Time.get_ticks_msec()
	if now < _next_armor_feedback_msec:
		return
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world == null:
		return
	_next_armor_feedback_msec = now + ARMOR_FEEDBACK_COOLDOWN_MS
	world.spawn_floating_text_server(hit_position, "BLINDADO", Color(0.83, 0.90, 1.0), true)
