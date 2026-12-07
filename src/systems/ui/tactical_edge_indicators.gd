class_name TacticalEdgeIndicators
extends Control
## Indicadores direcionais nas bordas da tela para CORE, aliados abatidos e frentes de ataque.

const MARGIN_PX: float = 54.0

var _match_world: MatchWorld = null


func bind_match_world(mw: MatchWorld) -> void:
	_match_world = mw


func _process(_delta: float) -> void:
	if not DisplayServer.get_name().to_lower().contains("headless"):
		queue_redraw()


func _draw() -> void:
	if _match_world == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var local_p: PlayerSoldier = _match_world.get_local_player()
	if local_p == null:
		return

	var cam: Camera3D = local_p.get_active_camera()
	if cam == null:
		return
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		return

	# 1. CORE (sempre mostra quando fora da tela ou sob ataque)
	var core_node := _match_world.core_machine
	var mission: ExpeditionDirector = _match_world.expedition
	if mission != null and mission.stage == ExpeditionDirector.Stage.REACTOR_FOUND:
		_draw_world_marker(cam, vp_size, ExpeditionLaboratory.CONSOLE_POSITION + Vector3.UP, local_p.global_position, "TERMINAL", FrontlineTheme.ACCENT_AMBER, false)
	elif core_node != null and core_node.core_state != CoreMachine.CoreState.DESTROYED and (mission == null or mission.has_found_core()):
		var is_threatened: bool = core_node.core_state != CoreMachine.CoreState.OPERATIONAL
		var core_col: Color = FrontlineTheme.ACCENT_RED if is_threatened else FrontlineTheme.ACCENT_CYAN
		var tag: String = "CORE!" if is_threatened else "CORE"
		_draw_world_marker(cam, vp_size, core_node.global_position + Vector3(0.0, 2.0, 0.0), local_p.global_position, tag, core_col, is_threatened)

	# 2. Aliados abatidos precisando de resgate
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var ally := node as PlayerSoldier
		if ally == null or ally == local_p:
			continue
		if ally.life_state == PlayerSoldier.LifeState.DOWNED:
			_draw_world_marker(
				cam,
				vp_size,
				ally.global_position + Vector3(0.0, 1.4, 0.0),
				local_p.global_position,
				"RESGATE %.0fs" % ally.downed_timer,
				FrontlineTheme.ACCENT_RED,
				true
			)

	# 3. Frentes de ataque ativas durante ondas
	if _match_world.wave_director != null and _match_world.wave_director.current_phase == WaveDirector.Phase.WAVE_ACTIVE:
		if _match_world.map_root != null:
			var sp_dirs: Dictionary = {} # Vector3 -> int count
			for node: Node in get_tree().get_nodes_in_group(&"enemies"):
				var e := node as EnemyBase
				if e == null or not is_instance_valid(e) or e.health <= 0.0:
					continue
				var dir: Vector3 = e.global_position
				if absf(dir.x) > absf(dir.z):
					var key: int = 2 if dir.x > 0.0 else 3
					sp_dirs[key] = int(sp_dirs.get(key, 0)) + 1
				else:
					var key_z: int = 1 if dir.z > 0.0 else 0
					sp_dirs[key_z] = int(sp_dirs.get(key_z, 0)) + 1

			var points: Array[Vector3] = _match_world.map_root.enemy_spawn_points
			for idx_v: Variant in sp_dirs.keys():
				var idx: int = int(idx_v)
				if idx >= 0 and idx < points.size():
					_draw_world_marker(
						cam,
						vp_size,
						points[idx] + Vector3(0.0, 1.2, 0.0),
						local_p.global_position,
						"HORDA (%d)" % int(sp_dirs[idx_v]),
						FrontlineTheme.ACCENT_AMBER,
						false
					)

	# 4. Chefe de Cerco (se fora da tela)
	for node: Node in get_tree().get_nodes_in_group(&"bosses"):
		var boss := node as EnemyBase
		if boss != null and is_instance_valid(boss) and boss.health > 0.0:
			_draw_world_marker(
				cam,
				vp_size,
				boss.global_position + Vector3(0.0, 2.2, 0.0),
				local_p.global_position,
				"CHEFE!",
				FrontlineTheme.ACCENT_RED,
				true
			)

	# 5. Caixa de suprimentos mais próxima fora da tela
	var nearest_crate: SupplyCrate = null
	var nearest_dist: float = 999999.0
	for node: Node in get_tree().get_nodes_in_group(&"supply_crates"):
		var c := node as SupplyCrate
		if c == null or not is_instance_valid(c):
			continue
		var d: float = local_p.global_position.distance_to(c.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest_crate = c
	if nearest_crate != null:
		_draw_world_marker(
			cam,
			vp_size,
			nearest_crate.global_position + Vector3(0.0, 1.0, 0.0),
			local_p.global_position,
			"SUCATA" if nearest_crate.exploration_only else "SUPRIMENTO",
			Color(1.0, 0.85, 0.22),
			false
		)

	var objective: FieldObjectiveManager = _match_world.field_objectives
	if objective != null and objective.active_id != 0:
		_draw_world_marker(
			cam, vp_size, objective.objective_position + Vector3.UP * 1.65, local_p.global_position,
			"◆ CAMPO", FieldObjectiveNode.tint_for(objective.kind), false
		)


static func compute_edge_direction(cam_local_pt: Vector3, screen_pos: Vector2, vp_size: Vector2, behind: bool) -> Vector2:
	if behind:
		var b_dir := Vector2(cam_local_pt.x, maxf(0.45, -cam_local_pt.y))
		if b_dir.length_squared() < 0.0001:
			return Vector2.DOWN
		return b_dir.normalized()
	var dir: Vector2 = screen_pos - (vp_size * 0.5)
	if dir.length_squared() < 1.0:
		return Vector2.UP
	return dir.normalized()


func _draw_world_marker(
	cam: Camera3D,
	vp_size: Vector2,
	world_pos: Vector3,
	player_pos: Vector3,
	label_text: String,
	color: Color,
	force_pulse: bool
) -> void:
	var screen_pos: Vector2 = cam.unproject_position(world_pos)
	var behind: bool = cam.is_position_behind(world_pos)
	var cam_local_pt: Vector3 = cam.global_transform.affine_inverse() * world_pos

	var in_view: bool = (
		not behind
		and screen_pos.x >= MARGIN_PX
		and screen_pos.x <= vp_size.x - MARGIN_PX
		and screen_pos.y >= MARGIN_PX
		and screen_pos.y <= vp_size.y - MARGIN_PX
	)
	if in_view:
		return

	var center: Vector2 = vp_size * 0.5
	var dir: Vector2 = compute_edge_direction(cam_local_pt, screen_pos, vp_size, behind)
	var half_w: float = maxf(10.0, vp_size.x * 0.5 - MARGIN_PX)
	var half_h: float = maxf(10.0, vp_size.y * 0.5 - MARGIN_PX)
	var tx: float = half_w / absf(dir.x) if absf(dir.x) > 0.0001 else 1e9
	var ty: float = half_h / absf(dir.y) if absf(dir.y) > 0.0001 else 1e9
	var clamped: Vector2 = center + dir * minf(tx, ty)
	var pulse: float = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.01) if force_pulse else 0.90
	var draw_col := Color(color.r, color.g, color.b, pulse)

	# Seta apontando para o alvo fora da tela
	var perp := Vector2(-dir.y, dir.x)
	var tip: Vector2 = clamped + dir * 14.0
	var p1: Vector2 = clamped - dir * 8.0 + perp * 9.0
	var p2: Vector2 = clamped - dir * 8.0 - perp * 9.0
	draw_colored_polygon(PackedVector2Array([tip, p1, p2]), draw_col)
	draw_circle(clamped - dir * 2.0, 5.0, Color(0.05, 0.07, 0.11, 0.9))

	var dist_m: int = roundi(Vector2(world_pos.x - player_pos.x, world_pos.z - player_pos.z).length())
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var txt := "%s %dm" % [label_text, dist_m]
		var txt_pos := clamped - dir * 22.0 + Vector2(-36.0, 4.0)
		txt_pos.x = clampf(txt_pos.x, 24.0, vp_size.x - 130.0)
		txt_pos.y = clampf(txt_pos.y, 24.0, vp_size.y - 24.0)
		draw_string(font, txt_pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 11, draw_col)
