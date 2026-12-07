class_name TacticalMinimap
extends Control
## Radar circular tático estilo mockup Godot 4 projetando terreno, perigos orgânicos, CORE, estruturas e unidades.

const MAP_HALF_EXTENT: float = 50.0

var _match_world: MatchWorld = null
var _sweep_angle: float = 0.0
var bio_scanner_active: bool = true
var _bio_pulse_timer: float = 1.2
var _bio_pulse_progress: float = 1.0
var _bio_pulse_origin_world: Vector3 = Vector3.ZERO
var _bio_echoes: Array[Dictionary] = []
var last_bio_threat_count: int = 0
var last_bio_elite_count: int = 0


func bind_match_world(mw: MatchWorld) -> void:
	_match_world = mw


func trigger_bio_scanner_pulse(play_audio: bool = true) -> int:
	_bio_pulse_progress = 0.0
	_bio_pulse_timer = 0.0
	var lp: PlayerSoldier = _match_world.get_local_player() if _match_world != null else null
	_bio_pulse_origin_world = lp.global_position if (lp != null and is_instance_valid(lp)) else Vector3.ZERO
	_bio_echoes.clear()
	var total_threats: int = 0
	var elite_threats: int = 0
	if _match_world != null:
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e := node as EnemyBase
			if e == null or not is_instance_valid(e):
				continue
			total_threats += 1
			var is_heavy: bool = e.is_in_group(&"bosses") or (e.enemy_data != null and e.enemy_data.id in [
				&"enemy_boss", &"enemy_brute", &"enemy_shieldbearer", &"enemy_leaper", &"enemy_artillery", &"enemy_support", &"enemy_saboteur"
			])
			if is_heavy:
				elite_threats += 1
			_bio_echoes.append({
				"pos": e.global_position,
				"age": 0.0,
				"max_age": 2.4,
				"is_heavy": is_heavy,
				"is_boss": e.is_in_group(&"bosses"),
			})
	last_bio_threat_count = total_threats
	last_bio_elite_count = elite_threats
	if play_audio and not DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.play_sfx(&"ui_click", 0.05)
	queue_redraw()
	return total_threats


func _process(delta: float) -> void:
	if visible and _match_world != null:
		_sweep_angle = wrapf(_sweep_angle + delta * 1.45, 0.0, TAU)
		if bio_scanner_active:
			var interval: float = 3.2 if (_match_world.map_root != null and _match_world.map_root.is_enclosed_map) else 4.6
			_bio_pulse_timer += delta
			if _bio_pulse_timer >= interval:
				trigger_bio_scanner_pulse(false)
			if _bio_pulse_progress < 1.0:
				_bio_pulse_progress = minf(1.0, _bio_pulse_progress + delta * 0.88)
			var keep_echoes: Array[Dictionary] = []
			for ec: Dictionary in _bio_echoes:
				var next_age: float = float(ec.get("age", 0.0)) + delta
				if next_age < float(ec.get("max_age", 2.4)):
					ec["age"] = next_age
					keep_echoes.append(ec)
			_bio_echoes = keep_echoes
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 4.0 or h <= 4.0:
		return

	var center := Vector2(w * 0.5, h * 0.5)
	var radius: float = minf(w, h) * 0.47

	# Disco radar escuro translúcido + anéis concêntricos e marcas de grau
	draw_circle(center, radius, Color(0.03, 0.05, 0.07, 0.86))
	for f: float in [0.34, 0.68]:
		draw_arc(center, radius * f, 0.0, TAU, 48, Color(0.20, 0.34, 0.44, 0.42), 1.0)
	draw_line(center - Vector2(radius, 0.0), center + Vector2(radius, 0.0), Color(0.18, 0.30, 0.38, 0.36), 1.0)
	draw_line(center - Vector2(0.0, radius), center + Vector2(0.0, radius), Color(0.18, 0.30, 0.38, 0.36), 1.0)
	for tick_i: int in range(8):
		var t_ang: float = TAU * float(tick_i) / 8.0
		var t_dir := Vector2(cos(t_ang), sin(t_ang))
		draw_line(center + t_dir * (radius - 5.5), center + t_dir * radius, Color(0.42, 0.64, 0.78, 0.55), 1.2)

	# Linha de varredura tática sutil
	var sweep_end: Vector2 = center + Vector2(cos(_sweep_angle), sin(_sweep_angle)) * radius
	draw_line(center, sweep_end, Color(0.22, 0.88, 1.0, 0.20), 1.5)

	if _match_world == null:
		draw_arc(center, radius, 0.0, TAU, 48, Color(0.56, 0.66, 0.74, 0.72), 2.0)
		return

	var half_ext: float = _get_half_extent()
	var scale_px: float = radius / half_ext
	var cam_yaw: float = _get_local_camera_yaw()

	var core_discovered: bool = _match_world.expedition == null or _match_world.expedition.has_found_core()
	var laboratory: bool = _match_world.selected_map_id == CircularLaboratoryBuilder.MAP_ID
	var woods: bool = _match_world.selected_map_id == BunkerWoods.MAP_ID
	if _match_world.expedition != null:
		for deck: Rect2i in _match_world.map_root.expedition_decks:
			_draw_rotated_world_rect(Rect2(deck), center, radius, half_ext, cam_yaw, Color(0.10, 0.25, 0.30, 0.60), Color(0.26, 0.58, 0.67, 0.58), 1.0)
	elif woods:
		var passage := Rect2(-4, BunkerWoods.DESCENT_START, 8, BunkerWoods.ASCENT_END - BunkerWoods.DESCENT_START)
		_draw_rotated_world_rect(passage, center, radius, half_ext, cam_yaw, Color(0.73, 0.48, 0.22, 0.27), Color(1.0, 0.66, 0.34, 0.83), 1.0)
		_draw_rotated_world_rect(BunkerWoods.BUNKER_FOOTPRINT, center, radius, half_ext, cam_yaw, Color(0.15, 0.36, 0.30, 0.60), Color(0.35, 0.77, 0.59, 0.72), 1.2)
		for z: float in [BunkerWoods.DESCENT_START, BunkerWoods.ASCENT_END]:
			var end_point: Vector2 = _world_to_circle(Vector3(0, 0, z), center, radius, half_ext, cam_yaw)
			draw_circle(end_point, 2.6, Color(1.0, 0.66, 0.34))
	elif laboratory:
		_draw_laboratory_outline(center, radius, half_ext, cam_yaw)
	else:
		# Silhueta da fortaleza octogonal e 4 pontes N/S/L/O rotacionadas pela câmera (estilo mockup topográfico)
		var oct_pts := PackedVector2Array()
		for oct_i: int in range(8):
			var oa: float = TAU * float(oct_i) / 8.0 + PI / 8.0
			oct_pts.append(_world_to_circle(Vector3(cos(oa) * 11.0, 0.0, sin(oa) * 11.0), center, radius, half_ext, cam_yaw))
		draw_colored_polygon(oct_pts, Color(0.14, 0.22, 0.28, 0.45))
		var oct_loop := PackedVector2Array(oct_pts)
		oct_loop.append(oct_pts[0])
		draw_polyline(oct_loop, Color(0.32, 0.72, 0.86, 0.48), 1.2)
		for br_rect: Rect2 in [
			Rect2(-2.2, -24.0, 4.4, 13.5),
			Rect2(-2.2, 10.5, 4.4, 13.5),
			Rect2(-24.0, -2.2, 13.5, 4.4),
			Rect2(10.5, -2.2, 13.5, 4.4),
		]:
			_draw_rotated_world_rect(br_rect, center, radius, half_ext, cam_yaw, Color(0.16, 0.25, 0.32, 0.42), Color.TRANSPARENT, 0.0)

	if _match_world.map_root != null:
		for haz: HazardZone in _match_world.map_root.hazard_zones:
			if haz == null or not is_instance_valid(haz):
				continue
			var hp: Vector2 = _world_to_circle(haz.global_position, center, radius, half_ext, cam_yaw)
			var hr_px: float = clampf(minf(haz.zone_size.x, haz.zone_size.y) * 0.45 * scale_px, 3.0, radius * 0.32)
			var hcol := Color(1.0, 0.38, 0.10, 0.62) if haz.hazard_type == HazardZone.HazardType.LAVA else Color(0.14, 0.62, 0.80, 0.48)
			var hrim := Color(1.0, 0.72, 0.18, 0.85) if haz.hazard_type == HazardZone.HazardType.LAVA else Color(0.32, 0.88, 0.98, 0.70)
			draw_circle(hp, hr_px, hcol)
			draw_arc(hp, hr_px, 0.0, TAU, 20, hrim, 1.0)

		for deck: Dictionary in _match_world.map_root.elevated_decks:
			var dc: Vector3 = deck.get("center", Vector3.ZERO)
			var ds: Vector2 = deck.get("size", Vector2(9.6, 9.6))
			var deck_rect := Rect2(dc.x - ds.x * 0.5, dc.z - ds.y * 0.5, ds.x, ds.y)
			_draw_rotated_world_rect(deck_rect, center, radius, half_ext, cam_yaw, Color(0.18, 0.52, 0.68, 0.40), Color(0.28, 0.84, 0.98, 0.68), 1.0)

		for sb: Dictionary in _match_world.map_root.skybridges:
			var sx: float = float(sb.get("x", 0.0))
			var sw: float = float(sb.get("width", 3.4))
			var zs: float = float(sb.get("z_start", -11.2))
			var ze: float = float(sb.get("z_end", 11.2))
			var sb_rect := Rect2(sx - sw * 0.5, zs, sw, ze - zs)
			_draw_rotated_world_rect(sb_rect, center, radius, half_ext, cam_yaw, Color(0.26, 0.86, 1.0, 0.50), Color.TRANSPARENT, 0.0)

		for r: Rect2 in _match_world.map_root.static_obstacle_rects:
			var rc := Vector3(r.position.x + r.size.x * 0.5, 0.0, r.position.y + r.size.y * 0.5)
			var rp: Vector2 = _world_to_circle(rc, center, radius, half_ext, cam_yaw)
			if not laboratory and not woods and rp.distance_to(center) <= radius * 0.94:
				_draw_rotated_world_rect(r, center, radius, half_ext, cam_yaw, Color(0.22, 0.27, 0.34, 0.78), Color.TRANSPARENT, 0.0)

		if core_discovered:
			for pad_pos: Vector3 in _match_world.map_root.turret_pad_positions:
				var pp: Vector2 = _world_to_circle(pad_pos, center, radius, half_ext, cam_yaw)
				draw_circle(pp, 2.2, Color(0.22, 0.74, 0.92, 0.40))

	if core_discovered and _match_world.core_machine != null:
		var cpos: Vector2 = _world_to_circle(_match_world.core_machine.global_position, center, radius, half_ext, cam_yaw)
		var ccol: Color = FrontlineTheme.ACCENT_CYAN
		if _match_world.core_machine.core_state == CoreMachine.CoreState.UNDER_ATTACK:
			ccol = FrontlineTheme.ACCENT_AMBER
		elif _match_world.core_machine.core_state >= CoreMachine.CoreState.CRITICAL:
			ccol = FrontlineTheme.ACCENT_RED
		draw_circle(cpos, 4.6, ccol)
		draw_arc(cpos, 6.2, 0.0, TAU, 18, Color(ccol.r, ccol.g, ccol.b, 0.55), 1.2)

	# Estruturas defensivas
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not is_instance_valid(s):
			continue
		var spos: Vector2 = _world_to_circle(s.global_position, center, radius, half_ext, cam_yaw)
		var scol := Color(0.30, 0.74, 1.0)
		if s is CannonTurret:
			scol = Color(1.0, 0.62, 0.20)
		elif s is FreezeTurret:
			scol = Color(0.36, 0.96, 1.0)
		elif s is DefenseBarrier:
			scol = Color(0.58, 0.68, 0.78)
		draw_rect(Rect2(spos - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), scol, true)

	# Portal Dimensional
	for p_node: Node in get_tree().get_nodes_in_group(&"stage_portals"):
		var sp := p_node as Node3D
		if sp == null or not is_instance_valid(sp):
			continue
		var sp_mini: Vector2 = _world_to_circle(sp.global_position, center, radius, half_ext, cam_yaw)
		draw_circle(sp_mini, 4.4, Color(0.68, 0.34, 1.0, 0.92))
		draw_arc(sp_mini, 6.4, 0.0, TAU, 18, Color(0.24, 0.95, 1.0, 0.95), 1.6)

	# Caixas de suprimentos
	for node: Node in get_tree().get_nodes_in_group(&"supply_crates"):
		var c := node as SupplyCrate
		if c == null or not is_instance_valid(c):
			continue
		var lpos: Vector2 = _world_to_circle(c.global_position, center, radius, half_ext, cam_yaw)
		if c.exploration_only:
			draw_colored_polygon(PackedVector2Array([
				lpos + Vector2.UP * 2.8, lpos + Vector2.RIGHT * 2.8,
				lpos + Vector2.DOWN * 2.8, lpos + Vector2.LEFT * 2.8,
			]), Color(1.0, 0.73, 0.26))
		else:
			draw_rect(Rect2(lpos - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), Color(1.0, 0.85, 0.22), true)

	# Inimigos e Bosses + Ecos do Pulso Bio-Scanner (estilo GTFO)
	if bio_scanner_active and _bio_pulse_progress < 1.0:
		var pulse_origin_px: Vector2 = _world_to_circle(_bio_pulse_origin_world, center, radius, half_ext, cam_yaw)
		var max_inner_r: float = maxf(2.0, radius - pulse_origin_px.distance_to(center) - 2.0)
		var pulse_r: float = clampf(_bio_pulse_progress * radius * 0.96, 4.0, max_inner_r)
		var pulse_a: float = clampf((1.0 - _bio_pulse_progress) * 0.85, 0.0, 0.85)
		draw_arc(pulse_origin_px, pulse_r, 0.0, TAU, 48, Color(0.22, 0.96, 0.70, pulse_a), 2.0)
		draw_arc(center, clampf(_bio_pulse_progress * radius * 0.95, 4.0, radius - 2.0), 0.0, TAU, 56, Color(0.18, 0.88, 0.66, pulse_a * 0.45), 1.2)

	for ec: Dictionary in _bio_echoes:
		var ec_pos: Vector2 = _world_to_circle(ec["pos"] as Vector3, center, radius, half_ext, cam_yaw)
		var ec_fade: float = clampf(1.0 - float(ec["age"]) / maxf(0.1, float(ec["max_age"])), 0.0, 1.0)
		var ec_heavy: bool = bool(ec.get("is_heavy", false))
		if ec_heavy:
			var dr: float = 5.4 + (1.0 - ec_fade) * 3.5
			var d_col := Color(1.0, 0.42, 0.16, ec_fade * 0.90) if bool(ec.get("is_boss", false)) else Color(0.26, 0.98, 0.72, ec_fade * 0.88)
			draw_polyline(PackedVector2Array([
				ec_pos + Vector2(0.0, -dr), ec_pos + Vector2(dr, 0.0),
				ec_pos + Vector2(0.0, dr), ec_pos + Vector2(-dr, 0.0),
				ec_pos + Vector2(0.0, -dr),
			]), d_col, 1.4)
		else:
			draw_arc(ec_pos, 3.6 + (1.0 - ec_fade) * 2.2, 0.0, TAU, 14, Color(0.24, 0.95, 0.70, ec_fade * 0.72), 1.1)

	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as Node3D
		if e == null or not is_instance_valid(e):
			continue
		var epos: Vector2 = _world_to_circle(e.global_position, center, radius, half_ext, cam_yaw)
		if e.is_in_group(&"bosses"):
			draw_circle(epos, 5.0, Color(1.0, 0.18, 0.16))
			draw_arc(epos, 6.8, 0.0, TAU, 18, Color(1.0, 0.68, 0.20), 1.4)
		else:
			draw_circle(epos, 2.4, Color(1.0, 0.28, 0.26))

	var objective: FieldObjectiveManager = _match_world.field_objectives
	if objective != null and objective.active_id != 0:
		var marker: Vector2 = _world_to_circle(objective.objective_position, center, radius, half_ext, cam_yaw)
		var tint: Color = FieldObjectiveNode.tint_for(objective.kind)
		draw_circle(marker, 6.9, Color(0.025, 0.047, 0.071, 0.95))
		draw_colored_polygon(PackedVector2Array([
			marker + Vector2.UP * 5.8, marker + Vector2.RIGHT * 5.8,
			marker + Vector2.DOWN * 5.8, marker + Vector2.LEFT * 5.8,
		]), tint)

	# Jogadores (seta chevron tática apontando para a mira)
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p == null or not is_instance_valid(p) or p.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
			continue
		var ppos: Vector2 = _world_to_circle(p.global_position, center, radius, half_ext, cam_yaw)
		var pcol: Color = FrontlineTheme.ACCENT_RED if p.life_state == PlayerSoldier.LifeState.DOWNED else p.get_player_color()
		var dir2d: Vector2 = project_world_xz_to_radar(Vector2(sin(p.aim_yaw), cos(p.aim_yaw)), cam_yaw).normalized()
		var perp2d := Vector2(-dir2d.y, dir2d.x)
		draw_colored_polygon(PackedVector2Array([
			ppos + dir2d * 7.2,
			ppos - dir2d * 4.2 + perp2d * 4.0,
			ppos - dir2d * 2.0,
			ppos - dir2d * 4.2 - perp2d * 4.0,
		]), pcol)

	# Arco sutil indicando a frente da câmera no topo do radar
	draw_arc(center, radius - 3.5, -PI * 0.62, -PI * 0.38, 16, Color(0.32, 0.90, 1.0, 0.45), 2.0)

	# Aro duplo usinado em aço-prata e filete ciano (padrão mockup)
	draw_arc(center, radius, 0.0, TAU, 72, Color(0.56, 0.66, 0.74, 0.72), 2.2)
	draw_arc(center, radius + 3.0, 0.0, TAU, 72, Color(0.20, 0.56, 0.72, 0.48), 1.2)

	# Indicador de Norte (N) girando na borda conforme a rotação da câmera
	var north_dir: Vector2 = project_world_xz_to_radar(Vector2(0.0, -1.0), cam_yaw).normalized()
	var north_tip: Vector2 = center + north_dir * (radius + 1.5)
	var north_perp := Vector2(-north_dir.y, north_dir.x)
	var tri_pts := PackedVector2Array([
		north_tip,
		north_tip - north_dir * 6.0 + north_perp * 3.8,
		north_tip - north_dir * 6.0 - north_perp * 3.8,
	])
	draw_colored_polygon(tri_pts, Color(1.0, 0.78, 0.24, 0.95))
	var f: Font = ThemeDB.fallback_font
	if f != null:
		var lbl_pos: Vector2 = center + north_dir * (radius - 14.0) - Vector2(4.0, -3.5)
		draw_string(f, lbl_pos, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.84, 0.34, 0.95))
		if bio_scanner_active and last_bio_threat_count > 0:
			var bio_txt: String = "BIO %d • ELITE %d" % [last_bio_threat_count, last_bio_elite_count]
			var bw: float = f.get_string_size(bio_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 9).x
			draw_string(f, Vector2(center.x - bw * 0.5, center.y + radius - 10.0), bio_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.28, 0.96, 0.72, 0.92))


func _draw_laboratory_outline(center: Vector2, radius: float, extent: float, yaw: float) -> void:
	var plate_color := Color(0.26, 0.58, 0.67, 0.58)
	for marking: float in [14.0, 32.0, 56.0]:
		draw_arc(center, radius * marking / extent, 0, TAU, 56, plate_color, 1.0)
	var half_size: Vector2 = CircularLaboratoryBuilder.SECTOR_SIZE * 0.5
	var corners: Array[Vector3] = [
		Vector3(-half_size.x, 0, -half_size.y), Vector3(half_size.x, 0, -half_size.y),
		Vector3(half_size.x, 0, half_size.y), Vector3(-half_size.x, 0, half_size.y),
	]
	for i: int in range(4):
		var sector_yaw: float = PI * (float(i) * 0.5 + 0.25)
		var position: Vector3 = Vector3.BACK.rotated(Vector3.UP, sector_yaw) * CircularLaboratoryBuilder.SECTOR_RADIUS
		var outline := PackedVector2Array()
		for corner: Vector3 in corners:
			outline.append(_world_to_circle(position + corner.rotated(Vector3.UP, sector_yaw), center, radius, extent, yaw))
		draw_colored_polygon(outline, Color(0.07, 0.22, 0.28, 0.54))
		outline.append(outline[0])
		draw_polyline(outline, plate_color, 1.0)


func _get_half_extent() -> float:
	if _match_world != null and _match_world.expedition != null:
		return 82.0
	if _match_world != null and _match_world.map_root != null:
		return maxf(20.0, _match_world.map_root.map_half_extent)
	return MAP_HALF_EXTENT


func _get_local_camera_yaw() -> float:
	if _match_world != null:
		var lp: PlayerSoldier = _match_world.get_local_player()
		if lp != null:
			return lp.get_camera_yaw()
	return deg_to_rad(-38.0)


static func project_world_xz_to_radar(world_xz: Vector2, cam_yaw: float) -> Vector2:
	var c: float = cos(cam_yaw)
	var s: float = sin(cam_yaw)
	return Vector2(world_xz.x * c - world_xz.y * s, world_xz.x * s + world_xz.y * c)


func _world_to_circle(world_pos: Vector3, center: Vector2, radius: float, half_ext: float, cam_yaw: float = 0.0) -> Vector2:
	var offset: Vector2 = project_world_xz_to_radar(Vector2(world_pos.x, world_pos.z), cam_yaw) / half_ext
	if offset.length() > 0.95:
		offset = offset.normalized() * 0.95
	return center + offset * radius


func _draw_rotated_world_rect(world_rect: Rect2, center: Vector2, radius: float, half_ext: float, cam_yaw: float, fill_col: Color, rim_col: Color, rim_w: float) -> void:
	var p0: Vector2 = _world_to_circle(Vector3(world_rect.position.x, 0.0, world_rect.position.y), center, radius, half_ext, cam_yaw)
	var p1: Vector2 = _world_to_circle(Vector3(world_rect.position.x + world_rect.size.x, 0.0, world_rect.position.y), center, radius, half_ext, cam_yaw)
	var p2: Vector2 = _world_to_circle(Vector3(world_rect.position.x + world_rect.size.x, 0.0, world_rect.position.y + world_rect.size.y), center, radius, half_ext, cam_yaw)
	var p3: Vector2 = _world_to_circle(Vector3(world_rect.position.x, 0.0, world_rect.position.y + world_rect.size.y), center, radius, half_ext, cam_yaw)
	var poly := PackedVector2Array([p0, p1, p2, p3])
	draw_colored_polygon(poly, fill_col)
	if rim_w > 0.0 and rim_col.a > 0.01:
		draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), rim_col, rim_w)
