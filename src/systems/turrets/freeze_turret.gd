class_name FreezeTurret
extends DefenseStructure
## Torreta de Congelamento: emite pulsos criogênicos em área aplicando lentidão em hordas e corredores.

const SLOW_SPEED_MULTIPLIER: float = 0.55
const SLOW_DURATION: float = 2.8

var _cryo_crystal_ring: Node3D = null
var _pulse_spin_timer: float = 0.0


func _on_structure_ready() -> void:
	if structure_data == null:
		structure_data = load("res://src/data/resources/structures/freeze_turret.tres") as StructureData
	if NetworkManager.is_host():
		target_priority = TargetPriority.NEAREST
	if not DisplayServer.get_name().to_lower().contains("headless") and turret_head != null:
		_build_cryo_visual_rig()


func _build_cryo_visual_rig() -> void:
	_cryo_crystal_ring = Node3D.new()
	_cryo_crystal_ring.name = "CryoCrystalOrbit"
	_cryo_crystal_ring.position = Vector3(0.0, 0.35, 0.0)
	turret_head.add_child(_cryo_crystal_ring)

	var c_mat := StandardMaterial3D.new()
	c_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c_mat.albedo_color = Color(0.52, 0.94, 1.0, 0.78)
	c_mat.emission_enabled = true
	c_mat.emission = Color(0.24, 0.88, 1.0)
	c_mat.emission_energy_multiplier = 1.55
	c_mat.roughness = 0.12

	var c_mesh := PrismMesh.new()
	c_mesh.size = Vector3(0.14, 0.40, 0.14)
	for i: int in range(6):
		var ang: float = TAU * float(i) / 6.0
		var cr := MeshInstance3D.new()
		cr.mesh = c_mesh
		cr.material_override = c_mat
		cr.position = Vector3(cos(ang) * 0.78, sin(float(i) * 1.3) * 0.08, sin(ang) * 0.78)
		cr.rotation = Vector3(0.32, ang, 0.18)
		_cryo_crystal_ring.add_child(cr)

	_vapor = make_mist(turret_head, Color(0.55, 0.94, 1.0, 0.35))
	_vapor.position.y = 0.53


func _process(delta: float) -> void:
	super._process(delta)
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _pulse_spin_timer > 0.0:
		_pulse_spin_timer = maxf(0.0, _pulse_spin_timer - delta)
	if _vapor != null:
		_vapor.emitting = _pulse_spin_timer > 0.0
	var spin_mult: float = 3.2 if (_pulse_spin_timer > 0.0 or overclock_remaining > 0.0) else 1.0
	if _cryo_crystal_ring != null:
		_cryo_crystal_ring.rotation.y += delta * 2.2 * spin_mult
		_cryo_crystal_ring.position.y = 0.42 + sin(Time.get_ticks_msec() * 0.005) * 0.07


func _tick_structure_behavior(delta: float) -> void:
	if operator_peer_id > 0:
		_tick_manual_control(delta)
		return
	_yaw_speed = move_toward(_yaw_speed, 1.8 if overclock_remaining <= 0.0 else 3.2, 4.5 * delta)
	turret_yaw = wrapf(turret_yaw + _yaw_speed * delta, -PI, PI)
	if _fire_cooldown > 0.0:
		return

	var max_range: float = get_effective_range()
	var dmg: float = get_effective_damage()
	var rate: float = get_effective_fire_rate()
	var shock: bool = has_shock_tag()

	var hit_any: bool = false
	var hit_positions: Array[Vector3] = []
	var enemies: Array[Node] = get_tree().get_nodes_in_group(&"enemies").duplicate()
	for node: Node in enemies:
		var enemy := node as EnemyBase
		if enemy == null or not is_instance_valid(enemy) or enemy.health <= 0.0:
			continue
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist > max_range:
			continue
		if not _has_line_of_sight(enemy):
			continue

		hit_any = true
		hit_positions.append(enemy.global_position)
		enemy.apply_slow(SLOW_SPEED_MULTIPLIER, SLOW_DURATION, true)
		if shock:
			enemy.apply_shock(2.5, owner_peer_id)
		enemy.apply_damage(dmg, owner_peer_id, &"turret")

	if hit_any:
		_fire_cooldown = 1.0 / maxf(0.1, rate)
		_spawn_freeze_pulse_rpc.rpc(global_position, max_range, hit_positions)


func _tick_manual_control(delta: float) -> void:
	var op: PlayerSoldier = _get_operator_player()
	if op == null or op.life_state != PlayerSoldier.LifeState.ALIVE or op.mounted_turret_uid != structure_uid:
		operator_peer_id = 0
		return
	var aim_pos: Vector3 = op.get_aim_world_position()
	track_point(aim_pos, delta, true)
	if op.input_state != null and op.input_state.is_firing and _fire_cooldown <= 0.0:
		_fire_manual_pulse()


func _fire_manual_pulse() -> void:
	var max_range: float = get_effective_range() * 1.15
	var dmg: float = get_effective_damage()
	var rate: float = get_effective_fire_rate()
	var shock: bool = has_shock_tag()
	_fire_cooldown = 1.0 / maxf(0.1, rate)

	var hit_positions: Array[Vector3] = []
	var enemies: Array[Node] = get_tree().get_nodes_in_group(&"enemies").duplicate()
	for node: Node in enemies:
		var enemy := node as EnemyBase
		if enemy == null or not is_instance_valid(enemy) or enemy.health <= 0.0:
			continue
		if global_position.distance_to(enemy.global_position) > max_range:
			continue
		if not _has_line_of_sight(enemy):
			continue
		hit_positions.append(enemy.global_position)
		enemy.apply_slow(SLOW_SPEED_MULTIPLIER * 0.85, SLOW_DURATION + 1.0, true)
		if shock:
			enemy.apply_shock(3.0, operator_peer_id)
		enemy.apply_damage(dmg, operator_peer_id, &"weapon")

	_spawn_freeze_pulse_rpc.rpc(global_position, max_range, hit_positions)


@rpc("authority", "call_local", "unreliable")
func _spawn_freeze_pulse_rpc(pos: Vector3, radius: float, target_positions: Array[Vector3] = []) -> void:
	_pulse_spin_timer = 0.42
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	AudioManager.play_sfx_3d(&"turret_cryo", pos + Vector3.UP * 0.75, 0.065)
	var parent_node: Node = get_parent()
	if parent_node != null:
		var cryo := CryoWaveVFX.new()
		parent_node.add_child(cryo)
		cryo.setup(pos, radius, target_positions)
