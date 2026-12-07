class_name Projectile
extends Node3D
## Projétil 3D com raycast contínuo contra as hitboxes, traçantes HDR estilo mockup e trilha Sniper.

const MASK_ALLY: int = 1 | 2 | EnemyBase.HITBOX_LAYER
const MASK_ENEMY: int = 1 | 2 | 4 | 16 # world_static + cover + player + structure
const WORLD_OR_COVER_MASK: int = 1 | 2

var direction: Vector3 = Vector3.FORWARD
var speed: float = 50.0
var damage: float = 20.0
var max_range: float = 36.0
var is_ally: bool = true
var attacker_peer_id: int = 1
var turret_ballistic: bool = false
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
var _grenade_rig: Node3D = null
var _tracer_pivot: Node3D = null
var _tracer_base_len: float = 0.0


func _get_element_mode() -> int:
	if apply_slow_on_hit:
		return 3
	if apply_shock_on_hit:
		return 2
	if apply_burn_on_hit:
		return 1
	return 0


func _get_elemental_tracer_colors(default_core: Color, default_halo: Color) -> Array[Color]:
	if not is_ally:
		return [default_core, default_halo]
	match _get_element_mode():
		1:
			return [Color(3.2, 1.85, 0.75, 1.0), Color(2.4, 0.56, 0.12, 0.94)]
		2:
			return [Color(1.7, 2.5, 3.4, 1.0), Color(0.26, 0.78, 2.6, 0.94)]
		3:
			return [Color(2.0, 3.1, 3.3, 1.0), Color(0.24, 1.85, 2.35, 0.94)]
		_:
			return [default_core, default_halo]


func _ready() -> void:
	_build_visual()
	_update_tracer_clip()


func get_start_origin() -> Vector3:
	return _start_origin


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
	turret_ballistic = src_type in [&"turret_ballistic", &"gunner_ballistic"]
	source_type = src_type
	if turret_ballistic:
		source_type = &"weapon" if src_type == &"gunner_ballistic" else &"turret"
	aoe_radius = p_aoe_radius
	pierce_remaining = p_pierce_count
	visual_style = p_visual_style
	apply_burn_on_hit = p_apply_burn
	apply_shock_on_hit = p_apply_shock
	apply_slow_on_hit = p_apply_slow
	var reference_up: Vector3 = Vector3.FORWARD if absf(direction.y) > 0.98 else Vector3.UP
	look_at(global_position + direction, reference_up)
	if is_inside_tree():
		_rebuild_visual()
	_update_tracer_clip()


func _physics_process(delta: float) -> void:
	if _traveled == 0.0 and visual_style == &"sniper":
		_resolve_instant_sniper_hitscan()
		return

	var step_dist: float = maxf(speed * delta, 14.0) if (_traveled == 0.0 and visual_style == &"bullet" and speed >= 180.0) else (speed * delta)
	step_dist = minf(step_dist, maxf(0.05, max_range - _traveled))
	var from_pos: Vector3 = global_position
	var to_pos: Vector3 = from_pos + direction * step_dist

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var mask: int = MASK_ALLY if is_ally else MASK_ENEMY
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, mask)
	query.collide_with_areas = is_ally
	query.collide_with_bodies = true
	query.exclude = _hit_rids
	var hit: Dictionary = space_state.intersect_ray(query)

	var collider: Object = hit.get("collider") if not hit.is_empty() else null
	var hit_pos: Vector3 = hit.get("position", to_pos) if not hit.is_empty() else to_pos
	var hit_rid_variant: Variant = hit.get("rid") if not hit.is_empty() else null

	if collider != null:
		global_position = hit_pos
		var blocked_by_terrain: bool = false
		var hit_destructible: bool = collider.is_in_group(&"destructible_props") if collider is Node else false
		if collider is CollisionObject3D:
			var col_obj := collider as CollisionObject3D
			blocked_by_terrain = (not hit_destructible) and ((col_obj.collision_layer & WORLD_OR_COVER_MASK) != 0)

		var material: StringName = _impact_material(collider, hit_pos)
		if aoe_radius > 0.0:
			_spawn_hit_sparks(hit_pos, material)
			_detonate_aoe(hit_pos)
			queue_free()
			return

		_present_direct_hit(collider, hit, material, blocked_by_terrain)
		if visual_style == &"bullet" and aoe_radius <= 0.0:
			_spawn_ballistic_streak(_start_origin, hit_pos)

		if not blocked_by_terrain and not hit_destructible:
			if pierce_remaining > 0:
				pierce_remaining -= 1
				if hit_rid_variant is RID:
					_hit_rids.append(hit_rid_variant as RID)
				_traveled += from_pos.distance_to(hit_pos) + 0.25
				if _traveled < max_range:
					global_position = hit_pos + direction * 0.25
					return

		if visual_style == &"sniper" and not _sniper_beam_spawned:
			_spawn_sniper_rail_beam(hit_pos)
		queue_free()
		return

	if visual_style == &"grenade":
		if _grenade_rig != null and is_instance_valid(_grenade_rig):
			_grenade_rig.rotation += Vector3(6.8, 4.4, 2.6) * delta
		if not DisplayServer.get_name().to_lower().contains("headless"):
			_trail_timer += delta
			if _trail_timer >= 0.045:
				_trail_timer = 0.0
				_spawn_grenade_trail_puff(from_pos)

	global_position = to_pos
	_traveled += step_dist
	_update_tracer_clip()
	if _traveled >= max_range:
		if aoe_radius > 0.0:
			_detonate_aoe(global_position)
		elif visual_style == &"sniper" and not _sniper_beam_spawned:
			_spawn_sniper_rail_beam(global_position)
		queue_free()


func _resolve_instant_sniper_hitscan() -> void:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var mask: int = MASK_ALLY if is_ally else MASK_ENEMY
	var cur_pos: Vector3 = global_position
	var remaining: float = max_range
	var end_pos: Vector3 = cur_pos + direction * remaining

	while remaining > 0.05:
		var seg_end: Vector3 = cur_pos + direction * remaining
		var query := PhysicsRayQueryParameters3D.create(cur_pos, seg_end, mask)
		query.collide_with_areas = is_ally
		query.collide_with_bodies = true
		query.exclude = _hit_rids
		var hit: Dictionary = space_state.intersect_ray(query)

		var collider: Object = hit.get("collider") if not hit.is_empty() else null
		var hit_pos: Vector3 = hit.get("position", seg_end) if not hit.is_empty() else seg_end
		var hit_rid_variant: Variant = hit.get("rid") if not hit.is_empty() else null

		if collider == null:
			end_pos = seg_end
			break

		var blocked_by_terrain: bool = false
		var hit_destructible: bool = collider.is_in_group(&"destructible_props") if collider is Node else false
		if collider is CollisionObject3D:
			blocked_by_terrain = (not hit_destructible) and (((collider as CollisionObject3D).collision_layer & WORLD_OR_COVER_MASK) != 0)

		var material: StringName = _impact_material(collider, hit_pos)
		_present_direct_hit(collider, hit, material, blocked_by_terrain)
		end_pos = hit_pos

		if not blocked_by_terrain and not hit_destructible:
			if pierce_remaining > 0:
				pierce_remaining -= 1
				if hit_rid_variant is RID:
					_hit_rids.append(hit_rid_variant as RID)
				var adv: float = cur_pos.distance_to(hit_pos) + 0.25
				remaining -= adv
				cur_pos = hit_pos + direction * 0.25
				continue
		break

	global_position = end_pos
	_traveled = _start_origin.distance_to(end_pos)
	if not _sniper_beam_spawned:
		_spawn_sniper_rail_beam(end_pos)
	queue_free()


func _present_direct_hit(collider: Object, hit: Dictionary, material: StringName, blocked_by_terrain: bool) -> void:
	var hit_pos: Vector3 = hit["position"]
	var target: Object = collider.get_parent() if collider is Area3D else collider
	var critical: bool = false
	var factor: float = 1.0
	if not blocked_by_terrain:
		var enemy := target as EnemyBase
		if enemy != null:
			var shape_index: int = int(hit.get("shape", -1))
			critical = source_type == &"weapon" and not turret_ballistic and enemy.is_weakpoint_shape(shape_index)
			factor = enemy.projectile_damage_factor(direction, critical, shape_index)
		if NetworkManager.is_host():
			if factor < 1.0 and enemy is EnemyShieldbearer:
				enemy.present_blocked_shot(hit_pos)
			_apply_direct_damage(target, critical, factor)
	var blocked_armor: bool = factor < 1.0
	_spawn_hit_sparks(hit_pos, &"metal" if blocked_armor else material, critical, blocked_armor)


func _apply_direct_damage(target: Object, critical: bool, factor: float) -> void:
	_apply_elemental_statuses(target)
	if target is EnemyBase:
		target.apply_damage(impact_damage(target) * factor, attacker_peer_id, source_type, critical, true)
	elif target is PlayerSoldier:
		target.apply_damage(damage, attacker_peer_id, source_type, _start_origin)
	elif target != null and target.has_method("apply_damage"):
		target.call("apply_damage", damage, attacker_peer_id, source_type)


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
				if n3d is PlayerSoldier:
					(n3d as PlayerSoldier).apply_damage(damage, attacker_peer_id, source_type, _start_origin)
				elif n3d is EnemyBase:
					(n3d as EnemyBase).apply_damage(impact_damage(n3d), attacker_peer_id, source_type, false, false, &"explosion")
				else:
					n3d.call("apply_damage", impact_damage(n3d), attacker_peer_id, source_type)
		for prop_node: Node in get_tree().get_nodes_in_group(&"destructible_props").duplicate():
			var p3d := prop_node as Node3D
			if p3d == null or not is_instance_valid(p3d):
				continue
			var p_dist: float = Vector2(p3d.global_position.x - center_pos.x, p3d.global_position.z - center_pos.z).length()
			if p_dist <= aoe_radius + 0.5 and p3d.has_method("apply_damage"):
				p3d.call("apply_damage", damage, attacker_peer_id, source_type)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.play_explosion_at(center_pos, aoe_radius)
		var parent_fx: Node = get_parent()
		if parent_fx != null:
			var vfx := ExplosionVFX.new()
			parent_fx.add_child(vfx)
			var exp_col := Color(1.0, 0.52, 0.14, 0.78)
			var em: int = _get_element_mode()
			if em != 0:
				var et: Color = ElementalReactionVFX.get_element_tint(em)
				exp_col = Color(et.r, et.g, et.b, 0.86)
			vfx.setup(center_pos, aoe_radius, exp_col)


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
		enemy.apply_slow(0.55, 2.8, true, attacker_peer_id)


func _impact_material(collider: Object, hit_pos: Vector3) -> StringName:
	return &"concrete" if AudioManager._is_headless() else SurfaceAudio.material_at(collider as Node, hit_pos)


func _spawn_hit_sparks(hit_pos: Vector3, material: StringName, critical: bool = false, blocked_armor: bool = false) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var impact: StringName = &"metal" if material == &"grate" else material
	if blocked_armor:
		AudioManager.play_cinematic_cue(&"shield_deflect", hit_pos)
	else:
		AudioManager.play_sfx_3d(SurfaceAudio.impact_id(impact), hit_pos, 0.10)
	var spark_color: Color = SurfaceAudio.COLORS.get(impact, SurfaceAudio.COLORS[&"concrete"])
	var em_spark: int = _get_element_mode() if is_ally else 0
	if em_spark != 0:
		spark_color = spark_color.lerp(ElementalReactionVFX.get_element_tint(em_spark), 0.72)
	elif visual_style == &"plasma":
		spark_color = spark_color.lerp(Color(0.25, 0.95, 1.0), 0.40)
	elif visual_style == &"sniper":
		spark_color = spark_color.lerp(Color(0.78, 0.96, 1.0), 0.30)
	elif visual_style == &"enemy_plasma":
		spark_color = spark_color.lerp(Color(1.0, 0.25, 0.4), 0.40)
	var spark := HitSparkVFX.new()
	parent_fx.add_child(spark)
	var impact_normal: Vector3 = (-direction + Vector3(0.0, 0.28, 0.0)).normalized()
	if blocked_armor:
		spark.setup(hit_pos, Color(0.81, 0.89, 1.0), 11, impact_normal, &"armor")
		return
	var hit_kind: StringName = &"critical" if critical else (&"armor" if impact == &"metal" else impact)
	var count: int = 8 if impact in [&"dirt", &"wood", &"chitin"] else 12
	spark.setup(hit_pos, Color(1.0, 0.73, 0.20) if critical else spark_color, 14 if critical or visual_style == &"sniper" else count, impact_normal, hit_kind)


func _spawn_grenade_trail_puff(world_pos: Vector3) -> void:
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	puff.mesh = sm
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var em_puff: int = _get_element_mode()
	if em_puff != 0:
		var et_p: Color = ElementalReactionVFX.get_element_tint(em_puff)
		pmat.albedo_color = Color(et_p.r, et_p.g, et_p.b, 0.62)
	else:
		pmat.albedo_color = Color(0.75, 0.68, 0.60, 0.55)
	puff.material_override = pmat
	parent_fx.add_child(puff)
	puff.global_position = world_pos
	var tw := puff.create_tween().set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * 2.1, 0.28)
	tw.tween_property(pmat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(puff.queue_free)


static func _make_tracer_shader_mat(core_col: Color, halo_col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var sh := load("res://assets/shaders/tracer_streak.gdshader") as Shader
	if sh != null:
		mat.shader = sh
		mat.set_shader_parameter("core_color", core_col)
		mat.set_shader_parameter("halo_color", halo_col)
		mat.set_shader_parameter("fade_alpha", 1.0)
	return mat


static func _build_crossed_ribbon(parent: Node3D, width: float, length: float, mat: Material) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(width, length)
	for rot_z: float in [0.0, PI * 0.5]:
		var holder := Node3D.new()
		holder.rotation.z = rot_z
		parent.add_child(holder)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.rotation.x = -PI * 0.5
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)


func _spawn_ballistic_streak(from_pos: Vector3, end_pos: Vector3) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var seg: Vector3 = end_pos - from_pos
	var dist: float = seg.length()
	if dist < 0.45:
		return
	var streak_holder := Node3D.new()
	parent_fx.add_child(streak_holder)
	streak_holder.global_position = (from_pos + end_pos) * 0.5
	var dir_n: Vector3 = seg / dist
	var ref_up := Vector3.UP if absf(dir_n.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	streak_holder.look_at(end_pos, ref_up)

	var def_core := Color(3.0, 2.55, 1.75, 1.0) if is_ally else Color(2.4, 0.45, 0.35, 1.0)
	var def_halo := Color(1.95, 0.92, 0.20, 0.90) if is_ally else Color(1.6, 0.22, 0.20, 0.85)
	var cols: Array[Color] = _get_elemental_tracer_colors(def_core, def_halo)
	var smat: ShaderMaterial = _make_tracer_shader_mat(cols[0], cols[1])
	_build_crossed_ribbon(streak_holder, 0.085, dist, smat)
	var tw := streak_holder.create_tween()
	tw.tween_method(func(val: float) -> void:
		smat.set_shader_parameter("fade_alpha", val)
	, 1.0, 0.0, 0.075)
	tw.tween_callback(streak_holder.queue_free)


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
	parent_fx.add_child(beam_holder)
	beam_holder.global_position = (_start_origin + end_pos) * 0.5
	var dir_n: Vector3 = seg / dist
	var ref_up := Vector3.UP if absf(dir_n.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	beam_holder.look_at(end_pos, ref_up)

	var rail_cols: Array[Color] = _get_elemental_tracer_colors(
		Color(2.4, 2.9, 3.2, 1.0),
		Color(0.35, 1.45, 2.2, 0.90)
	)
	var rmat: ShaderMaterial = _make_tracer_shader_mat(rail_cols[0], rail_cols[1])
	_build_crossed_ribbon(beam_holder, 0.14, dist, rmat)

	var tw := beam_holder.create_tween()
	tw.tween_method(func(val: float) -> void:
		rmat.set_shader_parameter("fade_alpha", val)
	, 1.0, 0.0, 0.24)
	tw.tween_callback(beam_holder.queue_free)


func _update_tracer_clip() -> void:
	if _tracer_pivot == null or _tracer_base_len <= 0.0:
		return
	var min_bolt: float = minf(0.42, _tracer_base_len)
	var vis_len: float = clampf(maxf(_traveled, min_bolt), min_bolt, _tracer_base_len)
	var z_tail: float = _traveled if _traveled < vis_len else vis_len
	var z_front: float = z_tail - vis_len
	_tracer_pivot.scale = Vector3(1.0, 1.0, vis_len / _tracer_base_len)
	_tracer_pivot.position = Vector3(0.0, 0.0, (z_front + z_tail) * 0.5)


func _rebuild_visual() -> void:
	if _grenade_rig != null and is_instance_valid(_grenade_rig):
		_grenade_rig.queue_free()
		_grenade_rig = null
	if _mesh_instance != null and is_instance_valid(_mesh_instance):
		_mesh_instance.queue_free()
		_mesh_instance = null
	if _tracer_pivot != null and is_instance_valid(_tracer_pivot):
		_tracer_pivot.queue_free()
		_tracer_pivot = null
	_build_visual()


func _build_visual() -> void:
	if visual_style == &"grenade":
		_tracer_base_len = 0.0
		_grenade_rig = ElementalReactionVFX.build_tactical_grenade_mesh(self, _get_element_mode())
		_mesh_instance = _grenade_rig.get_node_or_null("GrenadeBody") as MeshInstance3D
		return

	_tracer_pivot = Node3D.new()
	_tracer_pivot.name = "TracerPivot"
	add_child(_tracer_pivot)

	var rib_w: float = 0.075
	var rib_len: float = 4.2
	var core_c := Color(3.0, 2.55, 1.75, 1.0)
	var halo_c := Color(1.95, 0.92, 0.20, 0.90)

	match visual_style:
		&"plasma":
			rib_w = 0.11
			rib_len = 2.4
			core_c = Color(1.8, 2.7, 3.0, 1.0)
			halo_c = Color(0.22, 1.35, 2.2, 0.90)
		&"sniper":
			rib_w = 0.09
			rib_len = 5.5
			core_c = Color(2.4, 2.9, 3.2, 1.0)
			halo_c = Color(0.35, 1.45, 2.2, 0.90)
		&"cannon":
			rib_w = 0.18
			rib_len = 2.6
			core_c = Color(3.0, 2.15, 0.95, 1.0)
			halo_c = Color(2.1, 0.85, 0.18, 0.92)
		&"enemy_plasma":
			rib_w = 0.14
			rib_len = 1.4
			core_c = Color(2.6, 0.75, 1.25, 1.0)
			halo_c = Color(1.8, 0.18, 0.42, 0.88)
		_:
			if not is_ally:
				rib_w = 0.08
				rib_len = 2.6
				core_c = Color(2.4, 0.45, 0.35, 1.0)
				halo_c = Color(1.6, 0.22, 0.20, 0.85)

	_tracer_base_len = rib_len
	var t_cols: Array[Color] = _get_elemental_tracer_colors(core_c, halo_c)
	var tmat: ShaderMaterial = _make_tracer_shader_mat(t_cols[0], t_cols[1])
	_build_crossed_ribbon(_tracer_pivot, rib_w, rib_len, tmat)

func impact_damage(target: Node) -> float:
	var enemy := target as EnemyBase
	if not turret_ballistic or enemy == null:
		return damage
	var amount: float = damage * (1.20 if enemy.cryo_brittle_left > 0.0 else 1.0)
	if visual_style == &"cannon" and enemy.enemy_data != null and enemy.enemy_data.id in [&"enemy_brute", &"enemy_artillery", &"enemy_boss"]:
		amount *= 1.18
	return amount
