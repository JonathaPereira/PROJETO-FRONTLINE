class_name EnemySaboteur
extends EnemyBase

const SABOTAGE_RANGE: float = 4.2
const SABOTAGE_WINDUP: float = 0.46
const SABOTAGE_DURATION: float = 2.5
const STRUCTURE_MULTIPLIER: float = 1.45


func _score_candidate(candidate: Node3D, base_priority: float, recent_threat: bool) -> float:
	var score: float = super._score_candidate(candidate, base_priority, recent_threat)
	if candidate is DefenseStructure:
		var active_turret: bool = not (candidate is DefenseBarrier) and candidate.emp_jammed_timer <= 0.0
		score += 2.6 if active_turret else 1.20
	return score


func _get_effective_attack_range(target: Node3D) -> float:
	return SABOTAGE_RANGE if target is DefenseStructure else super._get_effective_attack_range(target)


func _get_attack_windup(target: Node3D) -> float:
	return SABOTAGE_WINDUP if target is DefenseStructure else super._get_attack_windup(target)


func _get_attack_warning_color(target: Node3D) -> Color:
	return Color(0.80, 0.45, 1.0) if target is DefenseStructure else super._get_attack_warning_color(target)


func _perform_attack(target: Node3D) -> void:
	if not target is DefenseStructure:
		super._perform_attack(target)
		return
	if not _has_line_of_sight(target):
		return
	target.apply_damage(enemy_data.attack_damage * wave_damage_scale * STRUCTURE_MULTIPLIER, 0, &"enemy")
	if target.health > 0.0 and not target is DefenseBarrier:
		target.apply_emp_jam(SABOTAGE_DURATION)
		_trigger_attack_anim_rpc.rpc(&"emp_sabotage", target.global_position + Vector3.UP)
	else:
		_trigger_attack_anim_rpc.rpc()
	_attack_cooldown_left = enemy_data.attack_cooldown
