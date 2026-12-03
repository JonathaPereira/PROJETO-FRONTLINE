class_name HazardZone
extends Area3D
## Zona ambiental interativa orgânica (Lava vulcânica ou Água rasa) com checagem XZ e contorno em rochas 360°.

enum HazardType {
	LAVA,
	SHALLOW_WATER,
}

const LAVA_SHADER: Shader = preload("res://assets/shaders/lava_hazard.gdshader")
const WATER_SHADER: Shader = preload("res://assets/shaders/water_surface.gdshader")
const LAVA_TICK_INTERVAL: float = 0.45
const VOLCANIC_RIM_MODELS: Array[String] = [
	"res://assets/models/nature/moon_rock_01/moon_rock_01_1k.gltf",
	"res://assets/models/nature/rock_07/rock_07_1k.gltf",
	"res://assets/models/nature/rock_09/rock_09_1k.gltf",
]
const COASTAL_RIM_MODELS: Array[String] = [
	"res://assets/models/nature/coast_rocks_01/coast_rocks_01_1k.gltf",
	"res://assets/models/nature/rock_07/rock_07_1k.gltf",
	"res://assets/models/nature/rock_09/rock_09_1k.gltf",
]

@export var hazard_type: int = HazardType.LAVA
@export var zone_size: Vector2 = Vector2(8.0, 8.0)
@export var dps_player: float = 18.0
@export var dps_enemy: float = 10.0
@export var water_speed_mult: float = 0.82

var _player_tick_timers: Dictionary = {} # peer_id -> float
var _enemy_tick_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"hazard_zones")
	collision_layer = 0
	collision_mask = 0
	monitorable = false
	monitoring = false

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(zone_size.x, 1.8, zone_size.y)
	col.shape = sh
	add_child(col)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		_build_visuals()


func setup(p_type: int, p_center: Vector3, p_size: Vector2) -> void:
	hazard_type = p_type
	position = p_center
	zone_size = p_size


func get_rect_2d() -> Rect2:
	return Rect2(
		global_position.x - zone_size.x * 0.5,
		global_position.z - zone_size.y * 0.5,
		zone_size.x,
		zone_size.y
	)


func contains_world_point(world_pos: Vector3) -> bool:
	if absf(world_pos.y - global_position.y) > 1.2:
		return false
	var hx: float = zone_size.x * 0.5
	var hz: float = zone_size.y * 0.5
	return absf(world_pos.x - global_position.x) <= hx and absf(world_pos.z - global_position.z) <= hz


func _build_visuals() -> void:
	var surface := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = zone_size * 1.18
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	surface.mesh = plane
	surface.position = Vector3(0.0, 0.08, 0.0)

	var smat := ShaderMaterial.new()
	if hazard_type == HazardType.LAVA:
		smat.shader = LAVA_SHADER
		smat.set_shader_parameter("edge_fade", 1.0)
	else:
		smat.shader = WATER_SHADER
		smat.set_shader_parameter("edge_fade", 1.0)
	surface.material_override = smat
	add_child(surface)

	# Contorno orgânico irregular composto por rochas 360° enterradas na borda (sem caixas retas)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 37.0 + position.z * 73.0)) + 19
	var rim_models: Array[String] = VOLCANIC_RIM_MODELS if hazard_type == HazardType.LAVA else COASTAL_RIM_MODELS
	var rock_tint := Color(0.28, 0.22, 0.20) if hazard_type == HazardType.LAVA else Color(0.56, 0.64, 0.68)
	var rock_count: int = 7
	for i: int in range(rock_count):
		var ang: float = (TAU * float(i) / float(rock_count)) + rng.randf_range(-0.24, 0.24)
		var rx: float = cos(ang) * zone_size.x * rng.randf_range(0.42, 0.52)
		var rz: float = sin(ang) * zone_size.y * rng.randf_range(0.42, 0.52)
		var rscale: float = rng.randf_range(1.15, 2.05)
		var r_holder := Node3D.new()
		r_holder.position = Vector3(rx, -0.14, rz)
		add_child(r_holder)
		var m_path: String = rim_models[i % rim_models.size()]
		var attached := AssetSwapHelper.attach_fitted_model(
			r_holder,
			m_path,
			Vector3(rscale, rscale * 0.65, rscale),
			true,
			rng.randf_range(0.0, TAU),
			0.0
		)
		if attached != null:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(attached, rock_tint, 0.0)

	if hazard_type == HazardType.LAVA:
		var embers := CPUParticles3D.new()
		embers.position = Vector3(0.0, 0.16, 0.0)
		embers.amount = clampi(int((zone_size.x * zone_size.y) * 0.32), 8, 20)
		embers.lifetime = 1.5
		embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		embers.emission_ring_radius = minf(zone_size.x, zone_size.y) * 0.38
		embers.emission_ring_inner_radius = 0.2
		embers.emission_ring_height = 0.12
		embers.direction = Vector3(0.0, 1.0, 0.0)
		embers.spread = 20.0
		embers.gravity = Vector3(0.0, 0.85, 0.0)
		embers.initial_velocity_min = 0.8
		embers.initial_velocity_max = 1.9
		var pmesh := SphereMesh.new()
		pmesh.radius = 0.06
		pmesh.height = 0.12
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(1.0, 0.56, 0.14)
		pmesh.material = pmat
		embers.mesh = pmesh
		add_child(embers)


func _physics_process(delta: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	if hazard_type == HazardType.SHALLOW_WATER:
		for node: Node in tree.get_nodes_in_group(&"players"):
			var p := node as PlayerSoldier
			if p == null or p.life_state != PlayerSoldier.LifeState.ALIVE:
				continue
			if contains_world_point(p.global_position):
				p.set_environmental_hazard(&"water", 0.25, water_speed_mult)
		return

	# LAVA: host aplica dano contínuo real ao jogador e inimigos não-boss
	if not NetworkManager.is_host():
		return

	for node: Node in tree.get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p == null or p.life_state != PlayerSoldier.LifeState.ALIVE:
			continue
		if contains_world_point(p.global_position):
			var pid: int = p.peer_id
			var acc: float = float(_player_tick_timers.get(pid, LAVA_TICK_INTERVAL)) + delta
			p.set_environmental_hazard(&"lava", 0.35, 1.0)
			if acc >= LAVA_TICK_INTERVAL:
				acc = 0.0
				p.apply_hazard_damage(dps_player * LAVA_TICK_INTERVAL, &"lava")
			_player_tick_timers[pid] = acc
		else:
			_player_tick_timers[p.peer_id] = LAVA_TICK_INTERVAL * 0.65

	_enemy_tick_timer += delta
	if _enemy_tick_timer >= 0.5:
		_enemy_tick_timer = 0.0
		for e_node: Node in tree.get_nodes_in_group(&"enemies").duplicate():
			var e := e_node as EnemyBase
			if e == null or not is_instance_valid(e) or e.health <= 0.0:
				continue
			if e.enemy_data != null and e.enemy_data.id == &"enemy_boss":
				continue
			if contains_world_point(e.global_position):
				e.apply_damage(dps_enemy * 0.5, 0, &"lava")
