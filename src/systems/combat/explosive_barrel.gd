class_name ExplosiveBarrel
extends StaticBody3D
## Barril explosivo PBR realista (Poly Haven Barrel_01_1k) com física real,
## dano por projéteis/AoE, fusível de chama, reação em cadeia e marca de explosão.

const BARREL_MODEL_PATH: String = "res://assets/models/environment/barrel_01/Barrel_01_1k.gltf"
const MAX_HEALTH: float = 45.0
const BLAST_RADIUS: float = 7.2
const ENEMY_BLAST_DAMAGE: float = 165.0
const PLAYER_BLAST_DAMAGE: float = 22.0
const FUSE_DURATION: float = 1.35
const CHAIN_DELAY: float = 0.22

var health: float = MAX_HEALTH
var is_burning_fuse: bool = false
var is_detonated: bool = false
var _fuse_timer: float = 0.0
var _chain_timer: float = -1.0
var _last_attacker_peer_id: int = 0
var _was_burning_visual: bool = false

var _col_shape: CollisionShape3D = null
var _visual_root: Node3D = null
var _fuse_particles: CPUParticles3D = null
var _warning_ring: MeshInstance3D = null
var _warning_mat: StandardMaterial3D = null


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var cfg := SceneReplicationConfig.new()
		for prop: NodePath in [
			^".:global_position",
			^".:health",
			^".:is_burning_fuse",
			^".:is_detonated",
		]:
			cfg.add_property(prop)
			cfg.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = cfg


func _ready() -> void:
	collision_layer = 2 # LAYER_COVER: bloqueia jogadores, inimigos e recebe disparos
	collision_mask = 0
	add_to_group(&"destructible_props")
	add_to_group(&"explosive_barrels")

	_col_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _col_shape == null:
		_col_shape = CollisionShape3D.new()
		_col_shape.name = "CollisionShape3D"
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.44
		cyl.height = 1.24
		_col_shape.shape = cyl
		_col_shape.position = Vector3(0.0, 0.62, 0.0)
		add_child(_col_shape)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		_build_realistic_visuals()


func _build_realistic_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "BarrelVisual"
	add_child(_visual_root)

	AssetSwapHelper.attach_fitted_model(
		_visual_root,
		BARREL_MODEL_PATH,
		Vector3(0.92, 1.24, 0.92),
		true,
		fmod(absf(global_position.x * 0.37 + global_position.z * 0.61), TAU),
		0.0
	)

	# Anel de aviso discreto na base quando o barril entra em combustão (sem OmniLight3D)
	_warning_ring = MeshInstance3D.new()
	_warning_ring.name = "FuseWarningRing"
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.46
	ring_m.outer_radius = 0.58
	ring_m.rings = 10
	ring_m.ring_segments = 24
	_warning_ring.mesh = ring_m
	_warning_ring.position = Vector3(0.0, 0.05, 0.0)
	_warning_mat = StandardMaterial3D.new()
	_warning_mat.albedo_color = Color(1.0, 0.38, 0.08)
	_warning_mat.emission_enabled = true
	_warning_mat.emission = Color(1.0, 0.32, 0.06)
	_warning_mat.emission_energy_multiplier = 2.6
	_warning_mat.roughness = 0.35
	_warning_ring.material_override = _warning_mat
	_warning_ring.visible = false
	_visual_root.add_child(_warning_ring)

	# Partículas de faísca e chama vazando do topo quando danificado
	_fuse_particles = CPUParticles3D.new()
	_fuse_particles.name = "FuseParticles"
	_fuse_particles.position = Vector3(0.0, 1.18, 0.0)
	_fuse_particles.amount = 22
	_fuse_particles.lifetime = 0.48
	_fuse_particles.emitting = false
	_fuse_particles.direction = Vector3(0.0, 1.0, 0.0)
	_fuse_particles.spread = 32.0
	_fuse_particles.gravity = Vector3(0.0, 2.2, 0.0)
	_fuse_particles.initial_velocity_min = 1.4
	_fuse_particles.initial_velocity_max = 3.2
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.075
	spark_mesh.height = 0.15
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.56, 0.14)
	spark_mesh.material = spark_mat
	_fuse_particles.mesh = spark_mesh
	_visual_root.add_child(_fuse_particles)


func _physics_process(delta: float) -> void:
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_update_fuse_visuals()

	if not NetworkManager.is_host() or is_detonated:
		return

	if _chain_timer >= 0.0:
		_chain_timer -= delta
		if _chain_timer <= 0.0:
			_execute_explosion_server()
			return

	if is_burning_fuse:
		_fuse_timer -= delta
		if _fuse_timer <= 0.0:
			_execute_explosion_server()


func _update_fuse_visuals() -> void:
	if is_detonated:
		if _visual_root != null:
			_visual_root.visible = false
		return
	if is_burning_fuse != _was_burning_visual:
		_was_burning_visual = is_burning_fuse
		if _fuse_particles != null:
			_fuse_particles.emitting = is_burning_fuse
		if _warning_ring != null:
			_warning_ring.visible = is_burning_fuse
	if is_burning_fuse and _warning_mat != null:
		var pulse: float = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.022)
		_warning_mat.emission_energy_multiplier = 1.8 + pulse * 2.2


func apply_damage(amount: float, attacker_peer_id: int = 0, source_type: StringName = &"weapon") -> void:
	if not NetworkManager.is_host() or is_detonated or amount <= 0.0:
		return
	if attacker_peer_id > 0:
		_last_attacker_peer_id = attacker_peer_id
	health = maxf(0.0, health - amount)

	if health <= 0.0:
		if source_type == &"barrel_chain":
			is_burning_fuse = true
			if _chain_timer < 0.0:
				_chain_timer = CHAIN_DELAY
		else:
			_execute_explosion_server()
		return

	if health <= MAX_HEALTH * 0.60 and not is_burning_fuse:
		is_burning_fuse = true
		_fuse_timer = FUSE_DURATION


func _execute_explosion_server() -> void:
	if is_detonated:
		return
	is_detonated = true
	is_burning_fuse = false
	if _col_shape != null:
		_col_shape.disabled = true

	var origin: Vector3 = global_position + Vector3.UP * 0.55
	var mw := get_tree().get_first_node_in_group(&"match_world")

	# 1. Dano radial + queimadura + empurrão em inimigos
	for node: Node in get_tree().get_nodes_in_group(&"enemies").duplicate():
		var enemy := node as EnemyBase
		if enemy == null or not is_instance_valid(enemy):
			continue
		var diff: Vector3 = enemy.global_position - global_position
		var dist: float = Vector2(diff.x, diff.z).length()
		if dist <= BLAST_RADIUS and absf(diff.y) <= 3.6:
			var falloff: float = lerpf(1.0, 0.55, clampf(dist / BLAST_RADIUS, 0.0, 1.0))
			enemy.apply_damage(ENEMY_BLAST_DAMAGE * falloff, _last_attacker_peer_id, &"barrel_explosion", false, false, &"explosion")
			if is_instance_valid(enemy):
				enemy.apply_burn(12.0, 3.5, _last_attacker_peer_id)
				var push := Vector3(diff.x, 0.0, diff.z)
				if push.length_squared() > 0.01:
					enemy.velocity += push.normalized() * (8.5 * falloff)

	# 2. Risco tático reduzido para jogadores muito próximos
	for node: Node in get_tree().get_nodes_in_group(&"players").duplicate():
		var player := node as PlayerSoldier
		if player == null or not is_instance_valid(player):
			continue
		var diff_p: Vector3 = player.global_position - global_position
		var dist_p: float = Vector2(diff_p.x, diff_p.z).length()
		if dist_p <= BLAST_RADIUS * 0.72 and absf(diff_p.y) <= 2.6:
			var p_falloff: float = lerpf(1.0, 0.45, clampf(dist_p / (BLAST_RADIUS * 0.72), 0.0, 1.0))
			player.apply_damage(PLAYER_BLAST_DAMAGE * p_falloff, 0, &"barrel_explosion", origin)

	# 3. Reação em cadeia com outros barris próximos
	for node: Node in get_tree().get_nodes_in_group(&"explosive_barrels").duplicate():
		var other := node as ExplosiveBarrel
		if other == null or other == self or not is_instance_valid(other) or other.is_detonated:
			continue
		if global_position.distance_to(other.global_position) <= BLAST_RADIUS * 1.05:
			other.apply_damage(MAX_HEALTH * 2.0, _last_attacker_peer_id, &"barrel_chain")

	# 4. Explosão visual, áudio pesado e marca de chamuscado no piso
	if mw != null and mw.has_method("trigger_barrel_explosion_fx_server"):
		mw.call("trigger_barrel_explosion_fx_server", origin, global_position, BLAST_RADIUS)

	queue_free()
