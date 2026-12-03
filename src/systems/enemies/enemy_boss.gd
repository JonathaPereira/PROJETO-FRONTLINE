class_name EnemyBoss
extends EnemyBase
## Chefe do Cerco Final (Etapa 6): duas fases de combate, ataque telegrafado em área
## com janela real de esquiva e transição em fúria abaixo de 50% de HP.

const STRIKE_RADIUS: float = 4.2
const STRIKE_TELEGRAPH_TIME: float = 1.6
const STRIKE_DAMAGE: float = 55.0

var boss_phase: int = 1
var _special_cooldown_left: float = 3.5
var _boss_aura_light: OmniLight3D = null
var _boss_embers: CPUParticles3D = null
var _stomp_timer: float = 0.4
var _last_boss_pos: Vector3 = Vector3.ZERO


func _enter_tree() -> void:
	super._enter_tree()
	if server_sync != null and server_sync.replication_config != null:
		server_sync.replication_config.add_property(^".:boss_phase")
		server_sync.replication_config.property_set_replication_mode(^".:boss_phase", SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)


func _on_enemy_ready() -> void:
	add_to_group(&"bosses")
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_boss.tres") as EnemyData
		if enemy_data != null:
			max_health = roundf(enemy_data.max_health * wave_hp_scale)
			health = max_health
	if _hp_bar != null:
		_hp_bar.position = Vector3(0.0, 5.1, 0.0)
		_hp_bar.setup(3.0, Color(1.0, 0.22, 0.18))
	_last_boss_pos = global_position

	if not DisplayServer.get_name().to_lower().contains("headless"):
		_boss_aura_light = OmniLight3D.new()
		_boss_aura_light.position = Vector3(0.0, 2.8, 0.0)
		_boss_aura_light.light_color = Color(1.0, 0.12, 0.10)
		_boss_aura_light.light_energy = 4.6
		_boss_aura_light.omni_range = 15.0
		_boss_aura_light.shadow_enabled = false
		add_child(_boss_aura_light)

		_boss_embers = CPUParticles3D.new()
		_boss_embers.position = Vector3(0.0, 1.8, 0.0)
		_boss_embers.amount = 28
		_boss_embers.lifetime = 1.2
		_boss_embers.direction = Vector3(0.0, 1.0, 0.0)
		_boss_embers.spread = 48.0
		_boss_embers.initial_velocity_min = 1.6
		_boss_embers.initial_velocity_max = 3.8
		var em_mesh := BoxMesh.new()
		em_mesh.size = Vector3(0.18, 0.18, 0.18)
		var em_mat := StandardMaterial3D.new()
		em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		em_mat.albedo_color = Color(1.0, 0.22, 0.10, 0.92)
		em_mesh.material = em_mat
		_boss_embers.mesh = em_mesh
		add_child(_boss_embers)

		AudioManager.play_music(&"boss")


func _process(delta: float) -> void:
	super._process(delta)
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _boss_aura_light != null:
		# Luz estável (sem pulso) para evitar oscilação de brilho na arena; a fase 2 apenas intensifica
		_boss_aura_light.light_energy = 3.6 if boss_phase >= 2 else 2.8
	if _boss_embers != null:
		_boss_embers.amount = 42 if boss_phase >= 2 else 24

	var moved: float = Vector2(global_position.x - _last_boss_pos.x, global_position.z - _last_boss_pos.z).length()
	_last_boss_pos = global_position
	if moved > 0.02:
		_stomp_timer -= delta
		if _stomp_timer <= 0.0:
			_stomp_timer = 0.75 if boss_phase >= 2 else 0.92
			AudioManager.play_sfx_3d(&"boss_stomp", global_position, 0.05)
			var mw := get_tree().get_first_node_in_group(&"match_world")
			if mw != null and mw.has_method("get_local_player"):
				var lp := mw.call("get_local_player") as PlayerSoldier
				if lp != null and lp.global_position.distance_to(global_position) <= 26.0:
					lp.add_camera_trauma(0.11)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not NetworkManager.is_host() or _is_dead:
		return

	_special_cooldown_left -= delta
	if _special_cooldown_left <= 0.0 and is_instance_valid(_current_target):
		_special_cooldown_left = 3.8 if boss_phase >= 2 else 5.5
		var strike_pos := Vector3(_current_target.global_position.x, 0.0, _current_target.global_position.z)
		var match_world := get_tree().get_first_node_in_group(&"match_world")
		if match_world != null and match_world.has_method("spawn_telegraphed_strike_server"):
			match_world.call("spawn_telegraphed_strike_server", strike_pos, STRIKE_RADIUS, STRIKE_TELEGRAPH_TIME, STRIKE_DAMAGE * wave_damage_scale)


func apply_damage(amount: float, attacker_peer_id: int = 0, source_type: StringName = &"weapon") -> void:
	super.apply_damage(amount, attacker_peer_id, source_type)
	if not NetworkManager.is_host() or _is_dead:
		return
	if boss_phase == 1 and health > 0.0 and health <= max_health * 0.5:
		boss_phase = 2
		var match_world := get_tree().get_first_node_in_group(&"match_world")
		if match_world != null and match_world.has_method("spawn_floating_text_server"):
			match_world.call("spawn_floating_text_server", global_position + Vector3(0.0, 1.4, 0.0), "COLOSSO EM FÚRIA!", Color(1.0, 0.25, 0.15))
		_special_cooldown_left = minf(_special_cooldown_left, 1.2)
