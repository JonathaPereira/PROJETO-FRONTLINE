class_name CoreMachine
extends StaticBody3D
## Máquina central (CORE) com base industrial, bobinas giratórias, luz dinâmica e escudo Fresnel.

enum CoreState {
	OPERATIONAL,
	UNDER_ATTACK,
	SHIELD_COMPROMISED,
	CRITICAL,
	DESTROYED,
}

signal core_destroyed
signal state_changed(new_state: CoreState)

var max_shield: float = 200.0
var shield: float = 200.0
var shield_regen_delay: float = 5.0
var shield_regen_rate: float = 22.0
var max_hull: float = 400.0
var hull: float = 400.0
var core_state: int = CoreState.OPERATIONAL
var operations_enabled: bool = true

var _base_max_shield: float = 200.0
var _base_shield_regen_rate: float = 22.0

const FIELD_OVERCLOCK_DURATION: float = 22.0

var field_overclock_left: float = 0.0
var _time_since_last_hit: float = 999.0
var _ring_speed: float = 1.0
var _hit_pulse: float = 0.0
var _energize_charge: float = 0.0
var _ignition_surge: float = 0.0
var _shield_pop_scale: float = 1.0
var _last_emitted_shield: float = -1.0
var _last_emitted_hull: float = -1.0
var _last_emitted_state: int = -1
var _destroyed_emitted: bool = false
var _critical_particles: CPUParticles3D = null
var _reactor_energy_col: MeshInstance3D = null
var _reactor_energy_fil: MeshInstance3D = null
var _reactor_ring_upper: Node3D = null
var _reactor_ring_lower: Node3D = null
var _reactor_state_mats: Array[StandardMaterial3D] = []

@onready var shield_dome: MeshInstance3D = $ShieldDome
@onready var core_crystal: MeshInstance3D = $CoreCrystal
@onready var ring_upper: MeshInstance3D = $RingUpper
@onready var ring_lower: MeshInstance3D = $RingLower
@onready var server_sync: MultiplayerSynchronizer = $ServerSync


func _ready() -> void:
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var reactor_rig: Dictionary = IndustrialRigBuilder.build_core_reactor(self)
		if not reactor_rig.is_empty():
			_reactor_energy_col = reactor_rig.get("energy_column", null) as MeshInstance3D
			_reactor_energy_fil = reactor_rig.get("energy_filament", null) as MeshInstance3D
			_reactor_ring_upper = reactor_rig.get("ring_upper", null) as Node3D
			_reactor_ring_lower = reactor_rig.get("ring_lower", null) as Node3D
			var raw_mats: Variant = reactor_rig.get("state_mats", [])
			if raw_mats is Array:
				for m: Variant in raw_mats:
					if m is StandardMaterial3D:
						_reactor_state_mats.append(m as StandardMaterial3D)

		_critical_particles = CPUParticles3D.new()
		_critical_particles.position = Vector3(0.0, 2.2, 0.0)
		_critical_particles.amount = 24
		_critical_particles.lifetime = 1.1
		_critical_particles.emitting = false
		_critical_particles.direction = Vector3(0.0, 1.0, 0.0)
		_critical_particles.spread = 38.0
		_critical_particles.initial_velocity_min = 2.0
		_critical_particles.initial_velocity_max = 4.6
		_critical_particles.gravity = Vector3(0.0, 1.5, 0.0)
		var p_mesh := BoxMesh.new()
		p_mesh.size = Vector3(0.16, 0.16, 0.16)
		var p_mat := StandardMaterial3D.new()
		p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p_mat.albedo_color = Color(1.0, 0.28, 0.14, 0.9)
		p_mesh.material = p_mat
		_critical_particles.mesh = p_mesh
		add_child(_critical_particles)


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	if server_sync == null:
		server_sync = get_node_or_null("ServerSync")
	if server_sync != null:
		server_sync.set_multiplayer_authority(1)
		var config := SceneReplicationConfig.new()
		for prop: NodePath in [
			^".:shield",
			^".:max_shield",
			^".:hull",
			^".:max_hull",
			^".:core_state",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		server_sync.replication_config = config


func initialize_from_map_data(map_data: MapData) -> void:
	if map_data == null:
		return
	_base_max_shield = map_data.core_max_shield
	max_shield = _base_max_shield
	shield = max_shield
	shield_regen_delay = map_data.core_shield_regen_delay
	_base_shield_regen_rate = map_data.core_shield_regen_rate
	shield_regen_rate = _base_shield_regen_rate
	max_hull = map_data.core_max_hull
	hull = max_hull
	core_state = CoreState.OPERATIONAL
	field_overclock_left = 0.0
	_time_since_last_hit = 999.0
	_hit_pulse = 0.0
	_destroyed_emitted = false
	_sync_visuals_and_bus()


func refresh_team_modifiers(roguelike: RoguelikeManager) -> void:
	if not NetworkManager.is_host() or roguelike == null:
		return
	var prev_max: float = max_shield
	max_shield = roguelike.get_team_stat(&"core", &"max_shield_flat", _base_max_shield)
	shield_regen_rate = roguelike.get_team_stat(&"core", &"shield_regen_mult", _base_shield_regen_rate)
	if max_shield > prev_max:
		shield = minf(max_shield, shield + (max_shield - prev_max))
	_recompute_state()
	_sync_visuals_and_bus()


func _process(delta: float) -> void:
	if operations_enabled and NetworkManager.is_host() and core_state != CoreState.DESTROYED:
		_time_since_last_hit += delta
		field_overclock_left = maxf(0.0, field_overclock_left - delta)
		if _time_since_last_hit >= shield_regen_delay and shield < max_shield:
			var field_multiplier: float = 1.20 if field_overclock_left > 0.0 else 1.0
			shield = minf(max_shield, shield + shield_regen_rate * delta * field_multiplier)
		_recompute_state()

	_hit_pulse = maxf(0.0, _hit_pulse - delta * 2.5)
	_ignition_surge = maxf(0.0, _ignition_surge - delta * 0.72)
	if _shield_pop_scale != 1.0:
		_shield_pop_scale = lerpf(_shield_pop_scale, 1.0, 1.0 - exp(-delta * 6.5))
		if absf(_shield_pop_scale - 1.0) < 0.005:
			_shield_pop_scale = 1.0
	var charge: float = clampf(shield / maxf(1.0, max_shield), 0.0, 1.0)
	var urgency: float = 0.8 if core_state in [CoreState.UNDER_ATTACK, CoreState.CRITICAL] else 0.0
	var target_spd: float = (0.45 + charge * 0.65 + urgency) if operations_enabled else (0.15 + _energize_charge * 6.5)
	target_spd += _ignition_surge * 8.5
	_ring_speed = lerpf(_ring_speed, target_spd, 1.0 - exp(-delta * 5.0))
	var spin_active: bool = (operations_enabled or _energize_charge > 0.02 or _ignition_surge > 0.02) and core_state != CoreState.DESTROYED
	if spin_active:
		if ring_upper != null:
			ring_upper.rotation.y += delta * 1.25 * maxf(1.0, _ring_speed)
		if ring_lower != null:
			ring_lower.rotation.y -= delta * 0.95 * maxf(1.0, _ring_speed)
		if core_crystal != null:
			core_crystal.rotation.y += delta * 0.6 * maxf(1.0, _ring_speed)
		if _reactor_ring_upper != null:
			_reactor_ring_upper.rotation.y += delta * 1.15 * _ring_speed
		if _reactor_ring_lower != null:
			_reactor_ring_lower.rotation.y -= delta * 0.85 * _ring_speed
		if _reactor_energy_fil != null:
			var pulse_amp: float = 0.08 + _energize_charge * 0.22 + _ignition_surge * 0.35
			var pulse_s: float = 1.0 + pulse_amp * sin(Time.get_ticks_msec() * (0.005 + _energize_charge * 0.015))
			_reactor_energy_fil.scale = Vector3(pulse_s, 1.0 + _ignition_surge * 0.35, pulse_s)

	_sync_visuals_and_bus()


func set_energize_charge(progress: float) -> void:
	_energize_charge = clampf(progress, 0.0, 1.0)


func play_ignition_sequence() -> void:
	_energize_charge = 0.0
	_ignition_surge = 1.0
	_hit_pulse = 0.85
	_shield_pop_scale = 0.12
	if shield_dome != null:
		shield_dome.scale = Vector3.ONE * 0.12
		var tw := create_tween()
		tw.tween_property(shield_dome, "scale", Vector3.ONE * 1.14, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(shield_dome, "scale", Vector3.ONE, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func apply_damage(amount: float, _attacker_peer_id: int = 0, _source_type: StringName = &"enemy") -> void:
	if not operations_enabled:
		return
	if not NetworkManager.is_host():
		return
	if core_state == CoreState.DESTROYED or amount <= 0.0:
		return

	_time_since_last_hit = 0.0
	var remaining: float = amount

	if shield > 0.0:
		var absorbed: float = minf(shield, remaining)
		shield -= absorbed
		remaining -= absorbed

	if remaining > 0.0:
		hull = maxf(0.0, hull - remaining)

	_recompute_state()
	_notify_under_attack_rpc.rpc(global_position)
	_sync_visuals_and_bus()


func repair_hull(amount: float) -> float:
	if not NetworkManager.is_host():
		return 0.0
	if core_state == CoreState.DESTROYED or amount <= 0.0 or hull >= max_hull:
		return 0.0

	var prev_hull: float = hull
	hull = minf(max_hull, hull + amount)
	var repaired: float = hull - prev_hull
	_recompute_state()
	_sync_visuals_and_bus()
	return repaired


func apply_field_overcharge() -> void:
	if not NetworkManager.is_host() or core_state == CoreState.DESTROYED:
		return
	shield = minf(max_shield, shield + max_shield * 0.40)
	field_overclock_left = FIELD_OVERCLOCK_DURATION
	repair_hull(max_hull * 0.15)
	_recompute_state()
	_sync_visuals_and_bus()


func needs_repair() -> bool:
	if not operations_enabled:
		return false
	return core_state != CoreState.DESTROYED and hull < max_hull


func get_state_label() -> String:
	match core_state:
		CoreState.OPERATIONAL:
			return "OPERACIONAL"
		CoreState.UNDER_ATTACK:
			return "SOB ATAQUE"
		CoreState.SHIELD_COMPROMISED:
			return "ESCUDO COMPROMETIDO"
		CoreState.CRITICAL:
			return "INTEGRIDADE CRÍTICA"
		CoreState.DESTROYED:
			return "DESTRUÍDO"
	return "DESCONHECIDO"


func _recompute_state() -> void:
	if hull <= 0.0:
		core_state = CoreState.DESTROYED
		if not _destroyed_emitted:
			_destroyed_emitted = true
			core_destroyed.emit()
		return

	if hull <= max_hull * 0.30:
		core_state = CoreState.CRITICAL
	elif shield <= 0.0:
		core_state = CoreState.SHIELD_COMPROMISED
	elif _time_since_last_hit < 2.2:
		core_state = CoreState.UNDER_ATTACK
	else:
		core_state = CoreState.OPERATIONAL


func _sync_visuals_and_bus() -> void:
	var state_color := Color(0.18, 0.85, 1.0)
	match core_state:
		CoreState.UNDER_ATTACK:
			state_color = Color(1.0, 0.72, 0.18)
		CoreState.SHIELD_COMPROMISED:
			state_color = Color(1.0, 0.45, 0.14)
		CoreState.CRITICAL:
			var pulse: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
			state_color = Color(1.0 * pulse, 0.15, 0.15)
		CoreState.DESTROYED:
			state_color = Color(0.2, 0.2, 0.2)

	if not operations_enabled:
		var standby_col := Color(0.19, 0.26, 0.28)
		var charging_col := Color(0.28, 0.94, 1.0).lerp(Color(1.0, 0.84, 0.32), _energize_charge * 0.45)
		state_color = standby_col.lerp(charging_col, _energize_charge)

	if shield_dome != null:
		shield_dome.visible = operations_enabled and shield > 0.5 and core_state != CoreState.DESTROYED
		var smat := shield_dome.material_override as ShaderMaterial
		if smat != null:
			var shield_col: Color = Color(0.95, 0.65, 0.2, 0.95) if _hit_pulse > 0.1 else Color(0.18, 0.85, 1.0, 0.88)
			smat.set_shader_parameter("shield_color", shield_col.lerp(state_color, 0.48))
			smat.set_shader_parameter("shield_charge", clampf(shield / maxf(max_shield, 1.0), 0.0, 1.0))
			smat.set_shader_parameter("pulse_intensity", maxf(_hit_pulse, _ignition_surge * 0.9))

	if core_crystal != null:
		var cmat := core_crystal.material_override as StandardMaterial3D
		if cmat != null:
			cmat.albedo_color = state_color
			cmat.emission = state_color
			var dormant_em: float = lerpf(0.04, 2.4, _energize_charge)
			cmat.emission_energy_multiplier = dormant_em if (not operations_enabled or core_state == CoreState.DESTROYED) else (1.8 + _ignition_surge * 2.2)

	for r_mat: StandardMaterial3D in _reactor_state_mats:
		r_mat.albedo_color = Color(state_color.r, state_color.g, state_color.b, r_mat.albedo_color.a)
		r_mat.emission = state_color
		if not operations_enabled or core_state == CoreState.DESTROYED:
			r_mat.emission_energy_multiplier = lerpf(0.05, 2.2, _energize_charge)
		else:
			r_mat.emission_energy_multiplier = 1.25 + 0.55 * shield / maxf(max_shield, 1.0) + _hit_pulse * 0.35 + _ignition_surge * 1.8


	if _critical_particles != null:
		_critical_particles.emitting = (core_state == CoreState.CRITICAL or core_state == CoreState.DESTROYED)

	if (
		not is_equal_approx(_last_emitted_shield, shield)
		or not is_equal_approx(_last_emitted_hull, hull)
		or _last_emitted_state != core_state
	):
		var prev_shield: float = _last_emitted_shield
		var prev_state: int = _last_emitted_state
		_last_emitted_shield = shield
		_last_emitted_hull = hull
		_last_emitted_state = core_state
		EventBus.core_status_changed.emit(shield, max_shield, hull, max_hull, core_state)
		if prev_shield > 0.0 and shield <= 0.0 and core_state != CoreState.DESTROYED:
			AudioManager.play_sfx(&"shield_break", 0.04)
		if prev_state != core_state:
			state_changed.emit(core_state as CoreState)


@rpc("authority", "call_local", "unreliable")
func _notify_under_attack_rpc(pos: Vector3) -> void:
	_hit_pulse = 1.0
	EventBus.core_under_attack.emit(pos)
