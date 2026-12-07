class_name TacticalEnemyRig
extends RefCounted
## Componentes industriais montados sobre o chassi aracnídeo animado.

const PIPE_KIT: String = "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"
const STEEL: String = "res://assets/textures/pbr/metal_plate_02"
const PLATE_OUTLINE := [
	Vector2(-0.28, -0.50), Vector2(0.28, -0.50), Vector2(0.50, -0.29), Vector2(0.50, 0.31),
	Vector2(0.30, 0.50), Vector2(-0.30, 0.50), Vector2(-0.50, 0.31), Vector2(-0.50, -0.29),
]

static var _pipe_meshes: Dictionary = {}


static func mount(visual: Node3D, enemy_id: StringName) -> void:
	var rig := Node3D.new()
	rig.name = "TacticalRig"
	visual.add_child(rig)
	match enemy_id:
		&"enemy_saboteur":
			_mount_saboteur(rig)
		&"enemy_leaper":
			_mount_leaper(rig)
		&"enemy_shieldbearer":
			_mount_shieldbearer(rig)
		&"enemy_horde":
			_mount_horde(rig)
		&"enemy_runner":
			_mount_runner(rig)
		&"enemy_brute":
			_mount_brute(rig)
		&"enemy_artillery":
			_mount_artillery(rig)
		&"enemy_support":
			_mount_support(rig)
		&"enemy_boss":
			_mount_boss(rig)
		_:
			rig.queue_free()


static func _mount_horde(rig: Node3D) -> void:
	var chitin_plate: StandardMaterial3D = _steel(Color(0.24, 0.27, 0.31), 0.34)
	var eye_glow: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.44, 0.14), 1.35)
	_plate(rig, "DorsalCarapacePlate", Vector3(0.0, 0.90, -0.05), Vector2(0.56, 0.72), 0.09, chitin_plate, Vector3(-PI * 0.5, 0.0, 0.0))
	_plate(rig, "BrowShield", Vector3(0.0, 0.84, 0.64), Vector2(0.42, 0.16), 0.07, chitin_plate, Vector3(-0.22, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_plate(rig, "OcularSlit", Vector3(side * 0.14, 0.85, 0.71), Vector2(0.11, 0.042), 0.03, eye_glow)
		_plate(rig, "FlankRib", Vector3(side * 0.44, 0.72, 0.02), Vector2(0.14, 0.52), 0.07, chitin_plate, Vector3(-PI * 0.5, 0.0, side * 0.35))


static func _mount_runner(rig: Node3D) -> void:
	var crimson_steel: StandardMaterial3D = _steel(Color(0.52, 0.20, 0.18), 0.30)
	var visor_glow: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.24, 0.12), 1.55)
	_plate(rig, "AeroSpinePlate", Vector3(0.0, 1.06, -0.08), Vector2(0.54, 0.94), 0.09, crimson_steel, Vector3(-PI * 0.5, 0.0, 0.0))
	_plate(rig, "SpeedVisor", Vector3(0.0, 1.04, 0.86), Vector2(0.48, 0.065), 0.04, visor_glow)
	for side: float in [-1.0, 1.0]:
		_pipe(rig, "pipe02", Vector3(side * 0.34, 1.02, -0.32), Vector3(0.14, 0.16, 0.68), side * 0.16)
		_plate(rig, "SweptFin", Vector3(side * 0.46, 1.10, -0.20), Vector2(0.14, 0.62), 0.07, crimson_steel, Vector3(-1.35, 0.0, side * 0.32))


static func _mount_brute(rig: Node3D) -> void:
	var heavy_plate: StandardMaterial3D = _steel(Color(0.42, 0.38, 0.34), 0.40)
	var bronze_trim: StandardMaterial3D = _steel(Color(0.66, 0.44, 0.24), 0.34)
	var core_glow: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.46, 0.10), 1.45)
	# Placa frontal de aríete + ombreiras blindadas + colar do reator traseiro (ponto fraco)
	_plate(rig, "RammingBrowPlate", Vector3(0.0, 1.38, 1.24), Vector2(1.22, 0.64), 0.18, heavy_plate, Vector3(-0.24, 0.0, 0.0))
	_plate(rig, "BrowOpticSlit", Vector3(0.0, 1.54, 1.32), Vector2(0.76, 0.075), 0.045, core_glow)
	_plate(rig, "RearReactorCollar", Vector3(0.0, 1.72, -0.53), Vector2(0.88, 0.68), 0.14, bronze_trim, Vector3(-PI * 0.5, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_plate(rig, "HeavyPauldron", Vector3(side * 0.96, 1.42, 0.18), Vector2(0.68, 0.96), 0.16, heavy_plate, Vector3(-1.38, side * 0.15, side * 0.42))
		_pipe(rig, "pipe03", Vector3(side * 0.62, 1.58, -0.44), Vector3(0.26, 0.28, 0.86), side * -0.18)


static func _mount_artillery(rig: Node3D) -> void:
	var siege_steel: StandardMaterial3D = _steel(Color(0.48, 0.38, 0.26), 0.36)
	var plasma_glow: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.54, 0.12), 1.50)
	_plate(rig, "MortarBreechArmor", Vector3(0.0, 0.94, -0.16), Vector2(0.62, 0.46), 0.12, siege_steel, Vector3(-PI * 0.5, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_plate(rig, "StabilizerFin", Vector3(side * 0.44, 0.84, 0.02), Vector2(0.18, 0.56), 0.08, siege_steel, Vector3(-1.35, 0.0, side * 0.25))
		_plate(rig, "CapacitorCoil", Vector3(side * 0.26, 0.98, 0.12), Vector2(0.075, 0.34), 0.05, plasma_glow, Vector3(-PI * 0.5, 0.0, 0.0))


static func _mount_support(rig: Node3D) -> void:
	var ti_shell: StandardMaterial3D = _steel(Color(0.36, 0.48, 0.58), 0.30)
	var cyan_glow: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(0.22, 0.92, 1.0), 1.55)
	_plate(rig, "DroneCrownRing", Vector3(0.0, 2.52, -0.06), Vector2(0.76, 0.76), 0.10, ti_shell, Vector3(-PI * 0.5, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_plate(rig, "StabilizerWing", Vector3(side * 0.76, 2.10, 0.06), Vector2(0.46, 0.18), 0.08, ti_shell, Vector3(0.0, 0.0, side * 0.24))
		_plate(rig, "RepairEmitterStrip", Vector3(side * 0.76, 2.12, 0.14), Vector2(0.34, 0.055), 0.04, cyan_glow, Vector3(0.0, 0.0, side * 0.24))
		_pipe(rig, "pipe02", Vector3(side * 0.42, 1.88, -0.14), Vector3(0.16, 0.18, 0.58), side * 0.18)


static func _mount_boss(rig: Node3D) -> void:
	var dread_plate: StandardMaterial3D = _steel(Color(0.30, 0.26, 0.28), 0.36)
	var crimson_trim: StandardMaterial3D = _steel(Color(0.56, 0.20, 0.18), 0.32)
	var furnace_glow: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.26, 0.10), 1.85)
	# Peitoral de couraça + fornalha central + ombreiras colossais + coroa blindada do ponto fraco
	_plate(rig, "BossChestArmor", Vector3(0.0, 3.05, 0.62), Vector2(2.15, 1.65), 0.28, dread_plate, Vector3(-0.10, 0.0, 0.0))
	_plate(rig, "BossFurnaceCore", Vector3(0.0, 2.98, 0.78), Vector2(0.86, 0.48), 0.08, furnace_glow)
	_plate(rig, "BossCrownCollar", Vector3(0.0, 4.18, -0.52), Vector2(1.42, 1.12), 0.22, crimson_trim, Vector3(-PI * 0.5, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_plate(rig, "BossPauldron", Vector3(side * 1.48, 3.55, -0.22), Vector2(1.18, 1.24), 0.26, dread_plate, Vector3(-0.25, side * 0.22, side * 0.35))
		_plate(rig, "BossPauldronTrim", Vector3(side * 1.56, 3.74, -0.18), Vector2(0.86, 0.18), 0.09, furnace_glow, Vector3(-0.25, side * 0.22, side * 0.35))
		_pipe(rig, "pipe03", Vector3(side * 0.92, 3.92, -0.95), Vector3(0.42, 0.46, 1.38), side * -0.16)
		_plate(rig, "BossKneeGuard", Vector3(side * 0.82, 1.32, 0.62), Vector2(0.64, 0.78), 0.18, crimson_trim, Vector3(-0.18, 0.0, 0.0))


static func _mount_saboteur(rig: Node3D) -> void:
	var violet: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(0.68, 0.36, 1.0), 1.14)
	var amber: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.63, 0.14), 1.05)
	var steel: StandardMaterial3D = _steel(Color(0.39, 0.36, 0.43), 0.38)
	_plate(rig, "ReactorSaddle", Vector3(0.0, 0.99, -0.21), Vector2(0.72, 0.49), 0.13, steel, Vector3(-PI * 0.5, 0, 0))
	_plate(rig, "ReactorHousing", Vector3(0, 1.098, -0.21), Vector2(0.42, 0.41), 0.13, steel, Vector3(-PI * 0.5, 0, 0))
	_plate(rig, "ReactorLens", Vector3(0, 1.169, -0.21), Vector2(0.26, 0.24), 0.032, amber, Vector3(-PI * 0.5, 0, 0))
	for side: float in [-1.0, 1.0]:
		_pipe(rig, "pipe02", Vector3(side * 0.36, 0.92, -0.13), Vector3(0.18, 0.19, 0.70))
		_pipe(rig, "pipe03", Vector3(side * 0.51, 0.72, 0.66), Vector3(0.32, 0.24, 0.59), side * -0.25)
		var emitter: Vector3 = Vector3(side * 0.28, 1.064, -0.16)
		_plate(rig, "PulseFilament", emitter, Vector2(0.095, 0.38), 0.048, violet, Vector3(-PI * 0.5, 0, 0))
		_plate(rig, "ContactStrip", Vector3(side * 0.47, 0.77, 0.96), Vector2(0.14, 0.065), 0.07, amber)


static func _mount_leaper(rig: Node3D) -> void:
	var steel: StandardMaterial3D = _steel(Color(0.45, 0.24, 0.22), 0.34)
	var red: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.19, 0.08), 1.26)
	for side: float in [-1.0, 1.0]:
		_pipe(rig, "pipe02", Vector3(side * 0.48, 0.89, -0.10), Vector3(0.12, 0.14, 0.65), side * 0.20)
		_plate(rig, "SpringCover", Vector3(side * 0.40, 0.96, -0.12), Vector2(0.22, 0.63), 0.10, steel, Vector3(-1.44, 0, 0.16 * side))
	_plate(rig, "PredatorVisor", Vector3(0, 0.99, 0.79), Vector2(0.62, 0.12), 0.09, steel)
	_plate(rig, "OpticalSlit", Vector3(0, 1.032, 0.844), Vector2(0.51, 0.050), 0.035, red)


static func _mount_shieldbearer(rig: Node3D) -> void:
	var shell: StandardMaterial3D = _steel(Color(0.64, 0.71, 0.74), 0.42)
	var inlay: StandardMaterial3D = _steel(Color(0.39, 0.46, 0.53), 0.50)
	var optic: StandardMaterial3D = IndustrialRigBuilder._make_emissive(Color(1.0, 0.57, 0.18), 1.2)
	_plate(rig, "CNCBallisticPlate", Vector3(0, 1.015, 1.225), Vector2(1.94, 1.16), 0.23, shell, Vector3(-0.08, 0, 0))
	_plate(rig, "RecessedShieldFace", Vector3(0, 1.015, 1.354), Vector2(1.68, 0.92), 0.072, inlay, Vector3(-0.08, 0, 0))
	_plate(rig, "ArmoredOpticFrame", Vector3(0, 1.606, 1.20), Vector2(0.85, 0.27), 0.20, shell)
	_plate(rig, "AmberOptic", Vector3(0, 1.705, 1.311), Vector2(0.66, 0.061), 0.046, optic)
	for side: float in [-1.0, 1.0]:
		_pipe(rig, "pipe02", Vector3(side * 0.44, 0.97, 0.67), Vector3(0.27, 0.28, 0.90))
		_plate(rig, "ShieldBrace", Vector3(side * 0.71, 0.98, 1.328), Vector2(0.18, 0.78), 0.08, shell, Vector3(0, side * 0.11, side * 0.18))


static func _steel(tint: Color, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		STEEL, "metal_plate_02", tint, 0.83, roughness, Vector3.ONE * 1.55
	)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic = 0.65
	material.normal_scale = 0.72
	return material


static func _pipe(rig: Node3D, piece: String, position: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	if _pipe_meshes.is_empty():
		var kit := (load(PIPE_KIT) as PackedScene).instantiate()
		for kind: String in ["pipe02", "pipe03"]:
			var source := kit.get_node("modular_industrial_pipes_01_%s" % kind) as MeshInstance3D
			_pipe_meshes[kind] = source.mesh
		kit.free()
	var part := MeshInstance3D.new()
	part.name = "IndustrialJoint"
	part.mesh = _pipe_meshes[piece]
	var bounds: AABB = part.get_aabb()
	part.scale = size / bounds.size
	part.rotation.y = yaw
	part.position = position - (bounds.get_center() * part.scale).rotated(Vector3.UP, yaw)
	rig.add_child(part)


static func _plate(
	rig: Node3D, name: String, position: Vector3, size: Vector2, depth: float,
	material: StandardMaterial3D, rotation: Vector3 = Vector3.ZERO
) -> void:
	var part := MeshInstance3D.new()
	part.name = name
	part.position = position
	part.rotation = rotation
	part.material_override = material
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strips: Array[Vector2] = [Vector2(0.87, -0.5), Vector2(1.0, -0.29), Vector2(1.0, 0.22), Vector2(0.87, 0.5)]
	for i: int in PLATE_OUTLINE.size():
		var k: int = (i + 1) % PLATE_OUTLINE.size()
		_tri(mesh, Vector3(0, 0, depth * 0.50), _vertex(i, size, depth, strips[3]), _vertex(k, size, depth, strips[3]), size)
		_tri(mesh, Vector3(0, 0, -depth * 0.50), _vertex(k, size, depth, strips[0]), _vertex(i, size, depth, strips[0]), size)
		for j: int in range(3):
			var a: Vector3 = _vertex(i, size, depth, strips[j])
			var b: Vector3 = _vertex(k, size, depth, strips[j])
			var c: Vector3 = _vertex(i, size, depth, strips[j + 1])
			var d: Vector3 = _vertex(k, size, depth, strips[j + 1])
			_tri(mesh, a, b, c, size)
			_tri(mesh, b, d, c, size)
	mesh.generate_normals()
	mesh.generate_tangents()
	part.mesh = mesh.commit()
	rig.add_child(part)


static func _vertex(index: int, size: Vector2, depth: float, strip: Vector2) -> Vector3:
	var corner: Vector2 = (PLATE_OUTLINE[index] as Vector2) * size * strip.x
	return Vector3(corner.x, corner.y, depth * strip.y)


static func _tri(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, size: Vector2) -> void:
	for pos: Vector3 in [a, c, b]:
		mesh.set_uv(Vector2(pos.x / size.x + pos.z * 0.21, pos.y / size.y + pos.z * 0.42) + Vector2(0.5, 0.5))
		mesh.add_vertex(pos)
