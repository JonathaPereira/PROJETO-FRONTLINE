class_name Projectile
extends Node3D
## Projétil 3D com raycast contínuo + tolerância de proximidade, traçantes HDR estilo mockup e trilha Sniper.

const MASK_ALLY: int = 1 | 2 | 8 # world_static + cover + enemy
const MASK_ENEMY: int = 1 | 2 | 4 | 16 # world_static + cover + player + structure
const WORLD_OR_COVER_MASK: int = 1 | 2
const TOLERANT_ENEMY_HIT_RADIUS: float = 0.48

var direction: Vector3 = Vector3.FORWARD
var speed: float = 50.0
var damage: float = 20.0
var max_range: float = 36.0
var is_ally: bool = true
var attacker_peer_id: int = 1
var source_type: StringName = &"weapon"
var aoe_radius: float = 0.0
var pierce_remaining: int = 0
var visual_style: StringName = &"bullet"
var apply_burn_on_hit: bool = false
var apply_shock_on_hit: bool = false
var apply_slow_on_hit: bool = false

var _start_origin: Vector3 = Vector3.ZERO
var _traveled: float = 0.0
var _hit_rids: Array[RID] = []
var _trail_timer: float = 0.0
var _sniper_beam_spawned: bool = false
var _mesh_instance: MeshInstance3D = null


func _ready() -> void:
	_build_visual()


func setup(
	start_pos: Vector3,
	dir: Vector3,
	proj_speed: float,
	proj_damage: float,
	proj_range: float,
	ally: bool,
	owner_peer_id: int,
	src_type: StringName,
	p_aoe_radius: float = 0.0,
	p_pierce_count: int = 0,
	p_visual_style: StringName = &"bullet",
	p_apply_burn: bool = false,
	p_apply_shock: bool = false,
	p_apply_slow: bool = false
) -> void:
	_start_origin = start_pos
	global_position = start_pos
	direction = dir.normalized()
	if direction.length_squared() < 0.0001:
		direction = Vector3.FORWARD
	speed = proj_speed
	damage = proj_damage
	max_range = proj_range
	is_ally = ally
	attacker_peer_id = owner_peer_id
	source_type = src_type
	aoe_radius = p_aoe_radius
	pierce_remaining = p_pierce_count
	visual_style = p_visual_style
	apply_burn_on_hit = p_apply_burn
	apply_shock_on_hit = p_apply_shock
	apply_slow_on_hit = p_apply_slow
	look_at(global_position + direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	var step_dist: float = speed * delta
	var from_pos: Vector3 = global_position
	var to_pos: Vector3 = from_pos + direction * step_dist

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var mask: int = MASK_ALLY if is_ally else MASK_ENEMY
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = _hit_rids
	var hit: Dictionary = space_state.intersect_ray(query)

	var collider: Object = hit.get("collider") if not hit.is_empty() else null
	var hit_pos: Vector3 = hit.get("position", to_pos) if not hit.is_empty() else to_pos
	var hit_rid_variant: Variant = hit.get("rid") if not hit.is_empty() else null

	# Checagem tolerante para inimigos baixos (Aranha/Horda) caso o raio fino passe na altura do tronco
	if collider == null and is_ally and source_type == &"weapon":
		var fallback_enemy: EnemyBase = _find_tolerant_enemy_hit(from_pos, to_pos)
		if fallback_enemy != null:
			collider = fallback_enemy
			hit_pos = Vector3(fallback_enemy.global_position.x, from_pos.y, fallback_enemy.global_position.z)
			hit_rid_variant = fallback_enemy.get_rid()

	if collider != null:
		global_position = hit_pos
		var blocked_by_terrain: bool = false
		if collider is CollisionObject3D:
			var col_obj := collider as CollisionObject3D
			blocked_by_terrain = (col_obj.collision_layer & WORLD_OR_COVER_MASK) != 0

		if aoe_radius > 0.0:
			_detonate_aoe(hit_pos)
			queue_free()
			return

		_spawn_hit_sparks(hit_pos)

		if not blocked_by_terrain and collider.has_method("apply_damage"):
			if NetworkManager.is_host():
				_apply_elemental_statuses(collider)
				collider.call("apply_damage", damage, attacker_peer_id, source_type)
			if pierce_remaining > 0:
				pierce_remaining -= 1
				if hit_rid_variant is RID:
					_hit_rids.append(hit_rid_variant as RID)
				global_position = hit_pos + direction * 0.25
				return

		if visual_style == &"sniper" and not _sniper_beam_spawned:
			_spawn_sniper_rail_beam(hit_pos)
		queue_free()
		return

	if visual_style == &"grenade" and not DisplayServer.get_name().to_lower().contains("headless"):
		_trail_timer += delta
		if _trail_timer >= 0.045:
			_trail_timer = 0.0
			_spawn_grenade_trail_puff(from_pos)

	global_position = to_pos
	_traveled += step_dist
	if _traveled >= max_range:
		if aoe_radius > 0.0:
			_detonate_aoe(global_position)
		elif visual_style == &"sniper" and not _sniper_beam_spawned:
			_spawn_sniper_rail_beam(global_position)
		queue_free()


func _find_tolerant_enemy_hit(from_pos: Vector3, to_pos: Vector3) -> EnemyBase:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var seg2 := Vector2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)
	var seg_len_sq: float = seg2.length_squared()
	if seg_len_sq < 0.0001:
		return null
	var best: EnemyBase = null
	var best_t: float = 2.0
	for node: Node in tree.get_nodes_in_group(&"enemies"):
		var e := node as EnemyBase
		if e == null or not is_instance_valid(e) or e.health <= 0.0:
			continue
		if _hit_rids.has(e.get_rid()):
			continue
		if absf(e.global_position.y + 0.65 - from_pos.y) > 1.35:
			continue
		var rel2 := Vector2(e.global_position.x - from_pos.x, e.global_position.z - from_pos.z)
		var t: float = clampf(rel2.dot(seg2) / seg_len_sq, 0.0, 1.0)
		var closest2 := Vector2(from_pos.x, from_pos.z) + seg2 * t
		var dist2: float = closest2.distance_to(Vector2(e.global_position.x, e.global_position.z))
		if dist2 <= TOLERANT_ENEMY_HIT_RADIUS and t < best_t:
			best_t = t
			best = e
	return best


func _detonate_aoe(center_pos: Vector3) -> void:
	if NetworkManager.is_host():
		var targets_group: StringName = &"enemies" if is_ally else &"players"
		var targets: Array[Node] = get_tree().get_nodes_in_group(targets_group).duplicate()
		for node: Node in targets:
			var n3d := node as Node3D
			if n3d == null or not is_instance_valid(n3d):
				continue
			var dist: float = Vector2(n3d.global_position.x - center_pos.x, n3d.global_position.z - center_pos.z).length()
			if dist <= aoe_radius and n3d.has_method("apply_damage"):
				_apply_elemental_statuses(n3d)
				n3d.call("apply_damage", damage, attacker_peer_id, source_type)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.play_sfx_3d(&"explosion", center_pos, 0.09)
		var parent_fx: Node = get_parent()
		if parent_fx != null:
			var vfx := ExplosionVFX.new()
			parent_fx.add_child(vfx)
			vfx.setup(center_pos, aoe_radius, Color(1.0, 0.52, 0.14, 0.78))


func _apply_elemental_statuses(target: Object) -> void:
	if not is_ally:
		return
	var enemy := target as EnemyBase
	if enemy == null or not is_instance_valid(enemy):
		return
	if apply_burn_on_hit:
		enemy.apply_burn(14.0, 3.5, attacker_peer_id)
	if apply_shock_on_hit:
		enemy.apply_shock(3.0, attacker_peer_id)
	if apply_slow_on_hit:
		enemy.apply_slow(0.55, 2.8)


func _spawn_hit_sparks(hit_pos: Vector3) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var spark_color := Color(1.0, 0.85, 0.35)
	if visual_style == &"plasma":
		spark_color = Color(0.25, 0.95, 1.0)
	elif visual_style == &"sniper":
		spark_color = Color(0.78, 0.96, 1.0)
	elif visual_style == &"enemy_plasma":
		spark_color = Color(1.0, 0.25, 0.4)
	var spark := HitSparkVFX.new()
	parent_fx.add_child(spark)
	spark.setup(hit_pos, spark_color, 5 if visual_style == &"sniper" else 4)


func _spawn_grenade_trail_puff(world_pos: Vector3) -> void:
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	puff.mesh = sm
	puff.global_position = world_pos
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.75, 0.68, 0.60, 0.55)
	puff.material_override = pmat
	parent_fx.add_child(puff)
	var tw := puff.create_tween().set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * 2.1, 0.28)
	tw.tween_property(pmat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(puff.queue_free)


func _spawn_sniper_rail_beam(end_pos: Vector3) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_sniper_beam_spawned = true
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var seg: Vector3 = end_pos - _start_origin
	var dist: float = seg.length()
	if dist < 0.4:
		return

	var beam_holder := Node3D.new()
	beam_holder.global_position = (_start_origin + end_pos) * 0.5
	parent_fx.add_child(beam_holder)
	var dir_n: Vector3 = seg / dist
	var ref_up := Vector3.UP if absf(dir_n.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	beam_holder.look_at(end_pos, ref_up)

	var rail := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.045
	rcyl.bottom_radius = 0.045
	rcyl.height = dist
	rail.mesh = rcyl
	rail.rotation.x = PI * 0.5
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.88, 0.98, 1.0, 0.92)
	rail.material_override = rmat
	beam_holder.add_child(rail)

	var tw := beam_holder.create_tween().set_parallel(true)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 0.30)
	tw.tween_property(rail, "scale", Vector3(0.25, 1.0, 0.25), 0.30)
	tw.chain().tween_callback(beam_holder.queue_free)


func _build_visual() -> void:
	if visual_style == &"plasma":
		_mesh_instance = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.075
		cyl.bottom_radius = 0.075
		cyl.height = 1.25
		_mesh_instance.mesh = cyl
		_mesh_instance.rotation.x = PI * 0.5
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.42, 1.45, 1.75, 1.0)
		_mesh_instance.material_override = pmat
		add_child(_mesh_instance)

		var aura := MeshInstance3D.new()
		var acyl := CylinderMesh.new()
		acyl.top_radius = 0.14
		acyl.bottom_radius = 0.14
		acyl.height = 1.35
		aura.mesh = acyl
		aura.rotation.x = PI * 0.5
		var amat := StandardMaterial3D.new()
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.albedo_color = Color(0.18, 0.85, 1.0, 0.35)
		aura.material_override = amat
		add_child(aura)
		return

	if visual_style == &"grenade":
		_mesh_instance = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.18
		sph.height = 0.34
		_mesh_instance.mesh = sph
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.22, 0.24, 0.28)
		gmat.metallic = 0.65
		gmat.roughness = 0.35
		gmat.emission_enabled = true
		gmat.emission = Color(1.0, 0.48, 0.10)
		gmat.emission_energy_multiplier = 1.4
		_mesh_instance.material_override = gmat
		add_child(_mesh_instance)
		return

	_mesh_instance = MeshInstance3D.new()
	var cyl_b := CylinderMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	match visual_style:
		&"sniper":
			cyl_b.top_radius = 0.038
			cyl_b.bottom_radius = 0.055
			cyl_b.height = 2.8
			mat.albedo_color = Color(1.25, 1.60, 1.75, 1.0)
		&"cannon":
			cyl_b.top_radius = 0.09
			cyl_b.bottom_radius = 0.14
			cyl_b.height = 1.75
			mat.albedo_color = Color(1.65, 0.92, 0.24, 1.0)
		&"enemy_plasma":
			cyl_b.top_radius = 0.10
			cyl_b.bottom_radius = 0.12
			cyl_b.height = 0.95
			mat.albedo_color = Color(1.55, 0.22, 0.42, 1.0)
		_:
			# Traçante dourado longo e afilado com halo âmbar fiel ao mockup Godot 4
			cyl_b.top_radius = 0.014
			cyl_b.bottom_radius = 0.044
			cyl_b.height = 3.25
			mat.albedo_color = Color(1.95, 1.55, 0.62, 1.0) if is_ally else Color(1.5, 0.26, 0.24, 1.0)
			if is_ally:
				var halo := MeshInstance3D.new()
				var halo_cyl := CylinderMesh.new()
				halo_cyl.top_radius = 0.028
				halo_cyl.bottom_radius = 0.082
				halo_cyl.height = 3.45
				halo.mesh = halo_cyl
				halo.rotation.x = PI * 0.5
				var hmat := StandardMaterial3D.new()
				hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				hmat.albedo_color = Color(1.45, 0.88, 0.22, 0.34)
				halo.material_override = hmat
				add_child(halo)

	_mesh_instance.mesh = cyl_b
	_mesh_instance.rotation.x = PI * 0.5
	_mesh_instance.material_override = mat
	add_child(_mesh_instance)
