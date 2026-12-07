class_name FPSViewmodelRig
extends Node
## Gerencia o SubViewport anti-clipping do Viewmodel em 1ª Pessoa e sua cinemática AAA:
## sway ao girar a mira, bobbing de corrida/caminhada, strafe roll, recuo físico,
## movimento de ferrolho/tambor/carregador e transição suave para Mira Precisa (ADS).

const SHELL_CASING_LIFETIME: float = 0.38
const MUZZLE_LOCAL_OFFSETS: Array[Vector3] = [
	FPSViewmodelBuilder.M4A1_MUZZLE_LOCAL,
	Vector3(0.0, 0.048, -0.58),
	Vector3(0.0, 0.046, -0.56),
	Vector3(0.0, 0.050, -0.78),
	Vector3(0.0, 0.068, -0.285),
]
const MUZZLE_WORLD_DEPTH: float = 0.78

const RELOAD_CUE_PHASES: Array[float] = [0.105, 0.67, 0.81]
const WEAPON_KICK: Array[float] = [1.0, 0.64, 1.53, 1.85, 0.82]
const WEAPON_RECOVERY: Array[float] = [7.0, 9.0, 5.0, 4.6, 8.0]

enum ReloadStage {
	IDLE,
	MAG_OUT,
	MAG_FETCH,
	MAG_IN,
	BOLT_RACK,
}

var active_weapon_index: int = 0
var ads_blend: float = 0.0
var is_ads_target: bool = false
var recoil_pos: float = 0.0
var recoil_pitch: float = 0.0
var recoil_roll: float = 0.0
var head_bob_enabled: bool = true
var last_bob_offset: Vector3 = Vector3.ZERO
var sniper_scope_overlay_active: bool = false
var sniper_scope_alpha: float = 0.0
var reload_progress: float = 0.0
var reload_stage: int = ReloadStage.IDLE
var current_visual_tier: int = 0
var current_element_mode: int = 0
var reload_sfx_events_fired: Array[StringName] = []
var last_left_hand_pos: Vector3 = Vector3.ZERO
var last_mag_offset: Vector3 = Vector3.ZERO
var last_bolt_offset_z: float = 0.0
var fire_fx_count: int = 0
var last_fire_tick_msec: int = 0
var weapon_heat: float = 0.0
const HEAT_PER_SHOT: Array[float] = [0.12, 0.16, 0.28, 0.38, 0.14]
const HEAT_COOL_RATE: float = 0.26
const HEAT_SMOKE_THRESHOLD: float = 0.30

var _canvas_layer: CanvasLayer = null
var _vp_container: SubViewportContainer = null
var _sub_viewport: SubViewport = null
var _vm_camera: Camera3D = null
var _weapon_pivot: Node3D = null

var _weapons: Array[Node3D] = []
var _muzzles: Array[Node3D] = []
var _bolts: Array[Node3D] = []
var _mags: Array[Node3D] = []
var _evo_modules: Array = []
var _heat_mats: Array = []
var _smoke_emitters: Array = []
var _drum: Node3D = null
var _arms_rig: Node3D = null
var _left_forearm: Node3D = null
var _left_glove: Node3D = null
var _right_forearm: Node3D = null
var _right_glove: Node3D = null
var _scanner: HandheldScanner
var _scanner_left: float = 0.0
var _drum_rest_pos: Vector3 = Vector3(0.0, 0.026, -0.14)
var _optic_centers: Dictionary[int, Vector3] = {}
var _bolt_rest_z: Array[float] = []
var _mag_rest_pos: Array[Vector3] = []
var _reload_active: bool = false
var _reload_elapsed: float = 0.0
var _reload_duration: float = 1.5
var _reload_weapon_idx: int = 0
var _reload_cue_mask: int = 0
var _reload_pos_cur: Vector3 = Vector3.ZERO
var _reload_rot_cur: Vector3 = Vector3.ZERO
var _mag_rest_rot: Array[Vector3] = []
var _sway_offset: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _breath_phase: float = 0.0
var _muzzle_timer: float = 0.0
var _bolt_kick: float = 0.0
var _drum_angle_target: float = 0.0
var _equip_drop: float = 0.0
var _last_weapon_idx: int = -1
var _strafe_roll_cur: float = 0.0
var _is_visible_fps: bool = false
var _swim_lower_target: bool = false
var _swim_lower_blend: float = 0.0
var _shell_casings: Array[Dictionary] = []
var _casing_mesh: CylinderMesh = null
var _casing_mat: StandardMaterial3D = null


func _ready() -> void:
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	var mount: Node3D = null

	if not is_headless:
		_canvas_layer = CanvasLayer.new()
		_canvas_layer.name = "FPSViewmodelCanvas"
		_canvas_layer.layer = 0
		_canvas_layer.visible = false
		add_child(_canvas_layer)

		_vp_container = SubViewportContainer.new()
		_vp_container.name = "ViewmodelViewportContainer"
		_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		_vp_container.stretch = true
		_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_canvas_layer.add_child(_vp_container)

		_sub_viewport = SubViewport.new()
		_sub_viewport.name = "ViewmodelSubViewport"
		_sub_viewport.transparent_bg = true
		_sub_viewport.own_world_3d = false
		_sub_viewport.msaa_3d = Viewport.MSAA_4X
		_sub_viewport.handle_input_locally = false
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_vp_container.add_child(_sub_viewport)

		_vm_camera = Camera3D.new()
		_vm_camera.name = "ViewmodelCamera3D"
		_vm_camera.cull_mask = FPSViewmodelBuilder.VIEWMODEL_RENDER_LAYER_BIT
		_vm_camera.fov = 58.0
		_vm_camera.near = 0.02
		_vm_camera.far = 8.0
		_vm_camera.current = true
		_sub_viewport.add_child(_vm_camera)

		_weapon_pivot = Node3D.new()
		_weapon_pivot.name = "WeaponPivot"
		_vm_camera.add_child(_weapon_pivot)
		mount = _weapon_pivot

	var res: Dictionary = FPSViewmodelBuilder.build_viewmodel_arsenal(mount)
	_weapons = res.get("weapons", [])
	_muzzles = res.get("muzzles", [])
	_bolts = res.get("bolts", [])
	_mags = res.get("mags", [])
	_evo_modules = res.get("evo_modules", [])
	_heat_mats = res.get("heat_mats", [])
	_smoke_emitters = res.get("smoke_emitters", [])
	_drum = res.get("drum") as Node3D
	if _drum != null:
		_drum_rest_pos = _drum.position
	_arms_rig = res.get("arms_rig") as Node3D
	if _arms_rig != null:
		_left_forearm = _arms_rig.get_node_or_null("LeftForearm") as Node3D
		_left_glove = _arms_rig.get_node_or_null("LeftGlove") as Node3D
		_right_forearm = _arms_rig.get_node_or_null("RightForearm") as Node3D
		_right_glove = _arms_rig.get_node_or_null("RightGlove") as Node3D

	for idx: int in _weapons.size():
		var optic := _weapons[idx].get_node_or_null("HoloSight/HoloDot") as Node3D
		if optic != null:
			_optic_centers[idx] = _weapon_pivot.to_local(optic.global_position)
		_mag_rest_pos.append(_mags[idx].position if _mags[idx] != null else Vector3.ZERO)
		_mag_rest_rot.append(_mags[idx].rotation if _mags[idx] != null else Vector3.ZERO)
		_bolt_rest_z.append(_bolts[idx].position.z if _bolts[idx] != null else 0.0)
	_sync_active_weapon(active_weapon_index, true)
	set_weapon_evolution(current_visual_tier, current_element_mode)


func _exit_tree() -> void:
	if _canvas_layer != null and is_instance_valid(_canvas_layer):
		_canvas_layer.queue_free()


func set_visible_fps(show_vm: bool) -> void:
	if _is_visible_fps == show_vm:
		return
	_is_visible_fps = show_vm
	if _canvas_layer != null:
		_canvas_layer.visible = show_vm
	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if show_vm else SubViewport.UPDATE_DISABLED
	if not show_vm:
		sniper_scope_overlay_active = false
		sniper_scope_alpha = 0.0
		if _weapon_pivot != null:
			_weapon_pivot.visible = true
		_muzzle_timer = 0.0
		for m: Node3D in _muzzles:
			if m != null:
				m.visible = false


func is_sniper_scope_overlay_active() -> bool:
	return sniper_scope_overlay_active


func set_ads_state(active: bool) -> void:
	is_ads_target = active and not _swim_lower_target


func set_swim_lowered(active: bool) -> void:
	_swim_lower_target = active
	if active:
		is_ads_target = false


func get_swim_lower_blend() -> float:
	return _swim_lower_blend


static func get_element_color(element_mode: int, weapon_idx: int) -> Color:
	match element_mode:
		1:
			return Color(1.0, 0.36, 0.08)
		2:
			return Color(0.24, 0.84, 1.0)
		3:
			return Color(0.50, 0.96, 1.0)
		_:
			var fallback_cols: Array[Color] = [
				Color(1.0, 0.72, 0.24),
				Color(0.22, 0.92, 1.0),
				Color(1.0, 0.44, 0.14),
				Color(0.95, 0.28, 0.34),
				Color(0.92, 0.78, 0.36),
			]
			return fallback_cols[clampi(weapon_idx, 0, fallback_cols.size() - 1)]


func set_weapon_evolution(tier: int, element_mode: int) -> void:
	current_visual_tier = clampi(tier, 0, 3)
	current_element_mode = clampi(element_mode, 0, 3)
	for i: int in range(_evo_modules.size()):
		var entry: Variant = _evo_modules[i]
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var t1 := d.get("t1") as Node3D
		var t2 := d.get("t2") as Node3D
		var t3 := d.get("t3") as Node3D
		var elem := d.get("elem") as Node3D
		var mat := d.get("mat") as StandardMaterial3D
		if t1 != null:
			t1.visible = current_visual_tier >= 1
		if t2 != null:
			t2.visible = current_visual_tier >= 2
		if t3 != null:
			t3.visible = current_visual_tier >= 3
		if elem != null:
			elem.visible = (current_element_mode > 0) or (current_visual_tier >= 3)
		if mat != null:
			var col: Color = get_element_color(current_element_mode, i)
			mat.albedo_color = col
			mat.emission = col


func get_ads_fov_multiplier(weapon_idx: int = -1) -> float:
	var idx: int = active_weapon_index if weapon_idx < 0 else weapon_idx
	return FPSViewmodelBuilder.ADS_FOV_MULTIPLIERS[clampi(idx, 0, FPSViewmodelBuilder.ADS_FOV_MULTIPLIERS.size() - 1)]


func get_optic_alignment_weight() -> float:
	if not _optic_centers.has(active_weapon_index) or _reload_active:
		return 0.0
	return smoothstep(0.66, 0.98, ads_blend) * (1.0 - smoothstep(0.10, 0.50, _equip_drop))



func feed_look_delta(dx: float, dy: float) -> void:
	var sway_scale: float = lerpf(0.0022, 0.00018, ads_blend)
	_sway_offset.x = clampf(_sway_offset.x - dx * sway_scale, -0.042, 0.042)
	_sway_offset.y = clampf(_sway_offset.y + dy * sway_scale, -0.036, 0.036)


static func compute_analytical_fps_muzzle_local(weapon_idx: int, ads_amount: float, world_fov_deg: float = 82.0) -> Vector3:
	var idx: int = clampi(weapon_idx, 0, MUZZLE_LOCAL_OFFSETS.size() - 1)
	var a: float = clampf(ads_amount, 0.0, 1.0)
	var vm_local: Vector3 = FPSViewmodelBuilder.HIP_POSITIONS[idx].lerp(FPSViewmodelBuilder.ADS_POSITIONS[idx], a) + MUZZLE_LOCAL_OFFSETS[idx]
	var vm_fov_deg: float = lerpf(58.0, 44.0, a)
	var fov_scale: float = clampf(
		tan(deg_to_rad(clampf(world_fov_deg, 10.0, 130.0)) * 0.5) / maxf(0.05, tan(deg_to_rad(vm_fov_deg) * 0.5)),
		0.45,
		2.2
	)
	var proj := Vector3(vm_local.x * fov_scale, vm_local.y * fov_scale, minf(vm_local.z, -0.40))
	return proj * (MUZZLE_WORLD_DEPTH / maxf(0.1, absf(proj.z)))


func get_world_muzzle_position(fps_cam: Camera3D, weapon_idx: int = -1, ads_amount: float = -1.0) -> Vector3:
	if fps_cam == null:
		return Vector3.ZERO
	var idx: int = clampi(active_weapon_index if weapon_idx < 0 else weapon_idx, 0, MUZZLE_LOCAL_OFFSETS.size() - 1)
	var a: float = ads_blend if ads_amount < 0.0 else clampf(ads_amount, 0.0, 1.0)
	var cam_local: Vector3
	if _vm_camera != null and idx < _muzzles.size() and _muzzles[idx] != null and _muzzles[idx].is_inside_tree() and _vm_camera.is_inside_tree():
		var vm_local: Vector3 = _vm_camera.to_local(_muzzles[idx].global_position)
		var vm_fov_deg: float = clampf(_vm_camera.fov, 20.0, 120.0)
		var world_fov_deg: float = clampf(fps_cam.fov, 10.0, 130.0)
		var fov_scale: float = clampf(
			tan(deg_to_rad(world_fov_deg) * 0.5) / maxf(0.05, tan(deg_to_rad(vm_fov_deg) * 0.5)),
			0.45,
			2.2
		)
		var proj := Vector3(vm_local.x * fov_scale, vm_local.y * fov_scale, minf(vm_local.z, -0.40))
		cam_local = proj * (MUZZLE_WORLD_DEPTH / maxf(0.1, absf(proj.z)))
	else:
		cam_local = compute_analytical_fps_muzzle_local(idx, a, fps_cam.fov)
	return fps_cam.global_transform * cam_local


func trigger_fire(weapon_idx: int, stability: float = 1.0) -> void:
	_sync_active_weapon(weapon_idx)
	var kick_scale: float = WEAPON_KICK[active_weapon_index] * stability
	var ads_damp: float = lerpf(1.0, 0.65, ads_blend)
	recoil_pos = clampf(recoil_pos + 0.048 * kick_scale * ads_damp, 0.0, 0.14)
	recoil_pitch = clampf(recoil_pitch + 0.055 * kick_scale * ads_damp, 0.0, 0.16)
	recoil_roll = randf_range(-0.025, 0.025) * ads_damp
	_bolt_kick = 1.0
	_muzzle_timer = 0.055
	fire_fx_count += 1
	last_fire_tick_msec = Time.get_ticks_msec()
	weapon_heat = clampf(weapon_heat + HEAT_PER_SHOT[clampi(weapon_idx, 0, HEAT_PER_SHOT.size() - 1)], 0.0, 1.0)
	_apply_weapon_heat_visuals()
	if _weapon_pivot != null:
		_weapon_pivot.position.z += 0.022 * kick_scale * ads_damp
	if weapon_idx == 2:
		_drum_angle_target += PI / 3.0

	var w_i: int = clampi(active_weapon_index, 0, maxi(0, _muzzles.size() - 1))
	if w_i < _muzzles.size() and _muzzles[w_i] != null:
		_muzzles[w_i].rotation.z = randf_range(0.0, TAU)
		_muzzles[w_i].visible = _is_visible_fps
	if _is_visible_fps and (w_i == 0 or w_i == 3 or w_i == 4):
		_spawn_shell_casing()


func present_scanner(count: int, elite: int, bearing: String, distance: int) -> void:
	if _weapon_pivot == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _scanner == null:
		_scanner = HandheldScanner.new()
		_weapon_pivot.add_child(_scanner)
	_scanner.set_contacts(count, elite, bearing, distance)
	_scanner_left = 2.5


func _spawn_shell_casing() -> void:
	if _vm_camera == null or _weapon_pivot == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _shell_casings.size() >= 8:
		var oldest: Dictionary = _shell_casings.pop_front()
		var old_n := oldest.get("node") as Node3D
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
	if _casing_mesh == null:
		_casing_mesh = CylinderMesh.new()
		_casing_mesh.top_radius = 0.0055
		_casing_mesh.bottom_radius = 0.006
		_casing_mesh.height = 0.026
		_casing_mesh.radial_segments = 10
	if _casing_mat == null:
		_casing_mat = StandardMaterial3D.new()
		_casing_mat.albedo_color = Color(0.92, 0.72, 0.28)
		_casing_mat.metallic = 0.92
		_casing_mat.roughness = 0.24
	var cs := MeshInstance3D.new()
	cs.mesh = _casing_mesh
	cs.material_override = _casing_mat
	cs.layers = FPSViewmodelBuilder.VIEWMODEL_RENDER_LAYER_BIT
	cs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cs.position = _weapon_pivot.position + Vector3(0.05, 0.05, -0.02)
	cs.rotation = Vector3(randf(), randf(), randf())
	_vm_camera.add_child(cs)
	_shell_casings.append({
		"node": cs,
		"vel": Vector3(randf_range(0.95, 1.45), randf_range(0.75, 1.25), randf_range(0.15, 0.45)),
		"spin": Vector3(randf_range(14.0, 24.0), randf_range(12.0, 22.0), randf_range(-18.0, 18.0)),
		"age": 0.0,
	})


func start_reload_sequence(weapon_idx: int, duration: float) -> void:
	_reload_active = true
	_reload_elapsed = 0.0
	_reload_duration = maxf(0.35, duration)
	_reload_weapon_idx = weapon_idx
	_reload_cue_mask = 0
	reload_progress = 0.0
	reload_stage = ReloadStage.MAG_OUT
	reload_sfx_events_fired.clear()


func cancel_reload_sequence() -> void:
	_reload_active = false
	_reload_elapsed = 0.0
	_reload_cue_mask = 0
	reload_progress = 0.0
	reload_stage = ReloadStage.IDLE
	last_mag_offset = Vector3.ZERO
	last_bolt_offset_z = 0.0
	for i: int in range(_mags.size()):
		if _mags[i] != null and i < _mag_rest_pos.size():
			_mags[i].position = _mag_rest_pos[i]
			if i < _mag_rest_rot.size():
				_mags[i].rotation = _mag_rest_rot[i]
			_mags[i].visible = true
	if _drum != null:
		_drum.position = _drum_rest_pos


func set_reload_preview_progress(weapon_idx: int, progress: float) -> void:
	_sync_active_weapon(weapon_idx, true)
	_reload_active = true
	_reload_weapon_idx = weapon_idx
	_reload_duration = 1.5
	reload_progress = clampf(progress, 0.0, 1.0)
	_reload_elapsed = reload_progress * _reload_duration
	_reload_cue_mask = 7


static func _smoothstep01(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _smootherstep01(t: float) -> float:
	## Curva quíntica C2 (velocidade e aceleração zero nas pontas) eliminando saltos artificiais entre estágios.
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)


static func get_weapon_grip_profile(weapon_idx: int) -> Dictionary:
	match weapon_idx:
		0: # Fuzil de Assalto M4A1
			return {
				"left_pos": Vector3(-0.020, -0.028, -0.355),
				"left_rot": Vector3(0.38, 0.24, -0.48),
				"left_grip": 0.98,
				"left_elbow": Vector3(-0.36, -0.44, 0.10),
				"right_pos": Vector3(0.008, -0.088, -0.050),
				"right_rot": Vector3(1.12, 0.04, 0.15),
				"right_grip": 1.0,
				"right_elbow": Vector3(0.30, -0.36, 0.38),
			}
		1: # Rifle de Plasma VX-9 (foregrip angular em z=-0.275, empunhadura em z=0.085)
			return {
				"left_pos": Vector3(-0.020, -0.040, -0.272),
				"left_rot": Vector3(0.42, 0.22, -0.46),
				"left_grip": 0.98,
				"left_elbow": Vector3(-0.36, -0.44, 0.12),
				"right_pos": Vector3(0.014, -0.084, 0.080),
				"right_rot": Vector3(1.12, 0.04, 0.14),
				"right_grip": 1.0,
				"right_elbow": Vector3(0.31, -0.36, 0.42),
			}
		2: # Lança-Granadas MGL-6 (foregrip vertical em y=-0.044, z=-0.28)
			return {
				"left_pos": Vector3(-0.015, -0.062, -0.274),
				"left_rot": Vector3(1.06, -0.14, -0.24),
				"left_grip": 1.0,
				"left_elbow": Vector3(-0.35, -0.45, 0.12),
				"right_pos": Vector3(0.014, -0.084, 0.084),
				"right_rot": Vector3(1.12, 0.04, 0.14),
				"right_grip": 1.0,
				"right_elbow": Vector3(0.31, -0.36, 0.42),
			}
		3: # Sniper Railgun (guarda-mão longo em z=-0.295, empunhadura em z=0.09)
			return {
				"left_pos": Vector3(-0.020, -0.030, -0.295),
				"left_rot": Vector3(0.38, 0.22, -0.46),
				"left_grip": 0.98,
				"left_elbow": Vector3(-0.36, -0.44, 0.12),
				"right_pos": Vector3(0.014, -0.084, 0.084),
				"right_rot": Vector3(1.14, 0.04, 0.14),
				"right_grip": 1.0,
				"right_elbow": Vector3(0.31, -0.36, 0.42),
			}
		4: # Pistola Tática M9-X (empunhadura dupla tática isósceles: mão esquerda envolve o punho sob o guarda-mato)
			return {
				"left_pos": Vector3(-0.018, -0.056, -0.002),
				"left_rot": Vector3(1.04, -0.36, -0.22),
				"left_grip": 1.0,
				"left_elbow": Vector3(-0.32, -0.42, 0.34),
				"right_pos": Vector3(0.014, -0.048, 0.016),
				"right_rot": Vector3(1.08, 0.05, 0.14),
				"right_grip": 1.0,
				"right_elbow": Vector3(0.28, -0.38, 0.38),
			}
		_:
			return {
				"left_pos": Vector3(-0.022, -0.034, -0.275),
				"left_rot": Vector3(0.40, 0.22, -0.46),
				"left_grip": 0.98,
				"left_elbow": Vector3(-0.36, -0.44, 0.12),
				"right_pos": Vector3(0.014, -0.082, 0.075),
				"right_rot": Vector3(1.12, 0.04, 0.14),
				"right_grip": 1.0,
				"right_elbow": Vector3(0.31, -0.36, 0.42),
			}


static func get_support_grip(weapon_idx: int) -> Vector3:
	return get_weapon_grip_profile(weapon_idx)["left_pos"] as Vector3


static func evaluate_reload_pose(p: float, weapon_idx: int) -> Dictionary:
	var pr: float = clampf(p, 0.0, 1.0)
	var prof: Dictionary = get_weapon_grip_profile(weapon_idx)
	var hand_rest: Vector3 = prof["left_pos"] as Vector3
	var hand_rot_rest: Vector3 = prof["left_rot"] as Vector3
	var left_grip_rest: float = float(prof["left_grip"])
	var r_rest: Vector3 = prof["right_pos"] as Vector3
	var r_rot_rest: Vector3 = prof["right_rot"] as Vector3
	var r_grip_rest: float = float(prof["right_grip"])

	var mag_grab := Vector3(-0.032, -0.088, -0.080)
	var mag_grab_rot := Vector3(0.86, -0.14, -0.38)
	var mag_pull_vec := Vector3(0.0, -0.125, 0.012)
	var bolt_pos := Vector3(-0.026, 0.064, -0.052)
	var bolt_rot := Vector3(0.48, -0.58, -0.22)
	var cant_pos := Vector3(-0.062, 0.058, -0.095)
	var cant_rot := Vector3(0.16, 0.24, -0.44)

	match weapon_idx:
		0: # M4A1
			mag_grab = Vector3(-0.030, -0.098, -0.211)
			mag_pull_vec = Vector3(0.0, -0.122, 0.014)
			bolt_pos = Vector3(-0.024, 0.052, -0.072)
			bolt_rot = Vector3(0.42, -0.54, -0.24)
		1: # Plasma VX-9 (célula cilíndrica + dissipador superior)
			mag_grab = Vector3(-0.028, -0.086, -0.080)
			mag_pull_vec = Vector3(0.0, -0.128, 0.0)
			bolt_pos = Vector3(-0.030, 0.068, -0.210)
			bolt_rot = Vector3(0.32, -0.34, -0.36)
			cant_rot = Vector3(0.18, 0.22, -0.46)
		2: # Lança-Granadas MGL-6 (tambor lateral basculante)
			mag_grab = Vector3(-0.056, 0.008, -0.142)
			mag_grab_rot = Vector3(0.68, -0.22, -0.32)
			cant_pos = Vector3(-0.055, 0.048, -0.085)
			cant_rot = Vector3(0.14, 0.26, -0.38)
		3: # Sniper Railgun (mão esquerda troca carregador, mão direita aciona o ferrolho lateral!)
			mag_grab = Vector3(-0.030, -0.078, -0.060)
			mag_pull_vec = Vector3(0.0, -0.125, 0.008)
			bolt_pos = Vector3(0.044, 0.056, 0.042)
			bolt_rot = Vector3(0.86, 0.24, 0.34)
			cant_pos = Vector3(-0.052, 0.050, -0.075)
			cant_rot = Vector3(0.12, 0.18, -0.34)
		4: # Pistola Tática M9-X (recarga tática ágil inclinada + puxada de ferrolho superior)
			mag_grab = Vector3(-0.022, -0.076, 0.022)
			mag_grab_rot = Vector3(0.92, -0.24, -0.34)
			mag_pull_vec = Vector3(0.0, -0.118, 0.038)
			bolt_pos = Vector3(-0.024, 0.068, -0.078)
			bolt_rot = Vector3(0.56, -0.42, -0.28)
			cant_pos = Vector3(-0.052, 0.034, -0.045)
			cant_rot = Vector3(0.18, 0.34, -0.52)

	# Bolsa tática completamente abaixo do quadro da câmera (carregador nunca "pisca" no meio da tela!)
	var belt_pos := Vector3(-0.17, -0.345, 0.02)
	var belt_rot := Vector3(0.88, -0.22, -0.42)

	var weapon_pos := Vector3.ZERO
	var weapon_rot := Vector3.ZERO
	var hand_pos: Vector3 = hand_rest
	var hand_rot: Vector3 = hand_rot_rest
	var hand_grip: float = left_grip_rest
	var r_hand_pos: Vector3 = r_rest
	var r_hand_rot: Vector3 = r_rot_rest
	var r_hand_grip: float = r_grip_rest
	var mag_offset := Vector3.ZERO
	var mag_rot := Vector3.ZERO
	var mag_visible: bool = true
	var bolt_z: float = 0.0
	var drum_swing_x: float = 0.0
	var drum_roll_z: float = 0.0
	var stage: int = ReloadStage.IDLE

	# Movimento base orgânico da arma com peso, respiração e retorno suave C2
	var tilt_in: float = _smootherstep01(pr / 0.14)
	var tilt_out: float = 1.0 - _smootherstep01((pr - 0.84) / 0.16)
	var hold_w: float = minf(tilt_in, tilt_out)
	var fetch_dip: float = sin(PI * clampf((pr - 0.22) / 0.36, 0.0, 1.0)) * hold_w
	weapon_pos = cant_pos * hold_w + Vector3(0.008, -0.022, 0.012) * fetch_dip
	weapon_rot = cant_rot * hold_w + Vector3(-0.075, -0.045, 0.065) * fetch_dip

	if pr < 0.24:
		stage = ReloadStage.MAG_OUT
		if pr < 0.105:
			var t_reach: float = _smootherstep01(pr / 0.105)
			var arc_out := Vector3(-0.026, -0.012, 0.0) * sin(PI * t_reach)
			hand_pos = hand_rest.lerp(mag_grab, t_reach) + arc_out
			hand_rot = hand_rot_rest.lerp(mag_grab_rot, t_reach)
			hand_grip = lerpf(left_grip_rest, 0.58, sin(PI * t_reach))
			# Leve antecipação da arma ao buscar o carregador
			weapon_rot.x += sin(PI * t_reach) * 0.025
		else:
			var t_pull: float = _smootherstep01((pr - 0.105) / 0.135)
			if weapon_idx == 2:
				drum_swing_x = -0.075 * t_pull
				drum_roll_z = 0.52 * t_pull
				hand_pos = mag_grab + Vector3(drum_swing_x * 0.65, -0.028 * t_pull, 0.0)
				hand_rot = mag_grab_rot + Vector3(0.0, 0.0, 0.18 * t_pull)
				weapon_rot.z -= 0.14 * sin(PI * t_pull)
			else:
				mag_offset = mag_pull_vec * t_pull
				mag_rot = Vector3(0.08 * t_pull, 0.0, -0.10 * t_pull)
				hand_pos = mag_grab + mag_offset
				hand_rot = mag_grab_rot + Vector3(0.06 * t_pull, 0.0, -0.05 * t_pull)
				# Micro-tranco de destravamento do retém do carregador
				var unseat_kick: float = sin(PI * clampf((pr - 0.105) / 0.09, 0.0, 1.0))
				weapon_pos.y -= unseat_kick * 0.008
				weapon_rot.x -= unseat_kick * 0.032
			hand_grip = 0.96
	elif pr < 0.56:
		stage = ReloadStage.MAG_FETCH
		if weapon_idx == 2:
			drum_swing_x = -0.075
			drum_roll_z = 0.52 + _smootherstep01((pr - 0.24) / 0.32) * 1.65
			weapon_rot.z -= 0.16 * sin(PI * clampf((pr - 0.24) / 0.32, 0.0, 1.0))
		if pr < 0.355:
			var t_down: float = _smootherstep01((pr - 0.24) / 0.115)
			var start_p: Vector3 = (mag_grab + mag_pull_vec) if weapon_idx != 2 else (mag_grab + Vector3(-0.049, -0.028, 0.0))
			hand_pos = start_p.lerp(belt_pos, t_down)
			hand_rot = (mag_grab_rot + Vector3(0.06, 0.0, -0.05)).lerp(belt_rot, t_down)
			mag_offset = hand_pos - mag_grab
			mag_rot = Vector3(0.14, 0.0, -0.18) * (0.6 + 0.4 * t_down)
			mag_visible = (pr <= 0.335)
			hand_grip = lerpf(0.96, 0.45, _smootherstep01((pr - 0.30) / 0.055))
		elif pr < 0.435:
			var t_pouch: float = (pr - 0.355) / 0.080
			hand_pos = belt_pos + Vector3(-0.015 * sin(PI * t_pouch), -0.022 * sin(PI * t_pouch), 0.0)
			hand_rot = belt_rot
			mag_offset = belt_pos - mag_grab
			mag_visible = false
			hand_grip = lerpf(0.45, 0.96, _smootherstep01(t_pouch))
		else:
			var t_up: float = _smootherstep01((pr - 0.435) / 0.125)
			var dest_p: Vector3 = (mag_grab + mag_pull_vec * 0.85) if weapon_idx != 2 else (mag_grab + Vector3(-0.049, -0.022, 0.0))
			hand_pos = belt_pos.lerp(dest_p, t_up) + Vector3(0.018, 0.0, -0.012) * sin(PI * t_up)
			hand_rot = belt_rot.lerp(mag_grab_rot, t_up)
			mag_offset = hand_pos - mag_grab
			mag_rot = Vector3(0.12, 0.0, -0.14) * (1.0 - t_up * 0.55)
			mag_visible = true
			hand_grip = 0.96
	elif pr < 0.73:
		stage = ReloadStage.MAG_IN
		var t_push: float = _smootherstep01((pr - 0.56) / 0.115)
		if weapon_idx == 2:
			drum_swing_x = -0.075 * (1.0 - t_push)
			drum_roll_z = 2.17 * (1.0 - t_push)
			hand_pos = mag_grab + Vector3(drum_swing_x * 0.65, -0.022 * (1.0 - t_push), 0.0)
			hand_rot = mag_grab_rot.lerp(hand_rot_rest, _smootherstep01((pr - 0.67) / 0.06))
			weapon_rot.z += 0.12 * sin(PI * clampf((pr - 0.64) / 0.09, 0.0, 1.0))
		else:
			mag_offset = (mag_pull_vec * 0.85).lerp(Vector3.ZERO, t_push)
			mag_rot = Vector3(0.055, 0.0, -0.065) * (1.0 - t_push)
			hand_pos = mag_grab + mag_offset
			hand_rot = mag_grab_rot
		hand_grip = lerpf(0.96, 0.72, _smootherstep01((pr - 0.68) / 0.05))
		# Impacto tátil de encaixe do carregador com amortecimento realista
		if pr >= 0.655:
			var t_seat: float = clampf((pr - 0.655) / 0.075, 0.0, 1.0)
			var bump: float = sin(PI * t_seat) * exp(-t_seat * 1.4)
			weapon_pos.y += bump * 0.022
			weapon_rot.x += bump * 0.072
			weapon_rot.z -= bump * 0.035
	else:
		stage = ReloadStage.BOLT_RACK
		if weapon_idx == 2:
			# Lança-Granadas: mão retorna suavemente do tambor trancado para o foregrip vertical
			var t_gl_ret: float = _smootherstep01((pr - 0.73) / 0.22)
			hand_pos = mag_grab.lerp(hand_rest, t_gl_ret) + Vector3(-0.024, -0.015, 0.0) * sin(PI * t_gl_ret)
			hand_rot = mag_grab_rot.lerp(hand_rot_rest, t_gl_ret)
			hand_grip = lerpf(0.76, left_grip_rest, t_gl_ret)
		elif weapon_idx == 3:
			# Sniper Railgun: mão esquerda estabiliza o guarda-mão enquanto a MÃO DIREITA aciona o ferrolho lateral!
			var t_l_ret: float = _smootherstep01((pr - 0.73) / 0.16)
			hand_pos = mag_grab.lerp(hand_rest, t_l_ret) + Vector3(-0.030, -0.012, 0.0) * sin(PI * t_l_ret)
			hand_rot = mag_grab_rot.lerp(hand_rot_rest, t_l_ret)
			hand_grip = lerpf(0.75, left_grip_rest, t_l_ret)

			if pr < 0.81:
				var t_rb: float = _smootherstep01((pr - 0.73) / 0.08)
				r_hand_pos = r_rest.lerp(bolt_pos, t_rb) + Vector3(0.038, 0.018, 0.0) * sin(PI * t_rb)
				r_hand_rot = r_rot_rest.lerp(bolt_rot, t_rb)
				r_hand_grip = lerpf(r_grip_rest, 0.78, sin(PI * t_rb))
			elif pr < 0.915:
				var t_rack: float = (pr - 0.81) / 0.105
				var pull_curve: float = _smootherstep01(t_rack / 0.60) if t_rack < 0.60 else (1.0 - _smootherstep01((t_rack - 0.60) / 0.40))
				bolt_z = 0.056 * pull_curve
				r_hand_pos = bolt_pos + Vector3(0.0, 0.0, bolt_z)
				r_hand_rot = bolt_rot + Vector3(-0.14 * pull_curve, 0.0, 0.0)
				r_hand_grip = 0.96
				weapon_pos.z += bolt_z * 0.28
				weapon_rot.x += pull_curve * 0.042
				weapon_rot.z += pull_curve * 0.045
			else:
				var t_r_ret: float = _smootherstep01((pr - 0.915) / 0.085)
				r_hand_pos = bolt_pos.lerp(r_rest, t_r_ret) + Vector3(0.028, 0.012, 0.0) * sin(PI * t_r_ret)
				r_hand_rot = bolt_rot.lerp(r_rot_rest, t_r_ret)
				r_hand_grip = lerpf(0.84, r_grip_rest, t_r_ret)
		else:
			# Assalto M4A1, Plasma e Pistola M9-X: arco fluido da mão esquerda até o ferrolho/trava -> puxada -> retorno
			if pr < 0.81:
				var t_to_bolt: float = _smootherstep01((pr - 0.73) / 0.08)
				hand_pos = mag_grab.lerp(bolt_pos, t_to_bolt) + Vector3(-0.048, 0.010, 0.0) * sin(PI * t_to_bolt)
				hand_rot = mag_grab_rot.lerp(bolt_rot, t_to_bolt)
				hand_grip = lerpf(0.72, 0.62, sin(PI * t_to_bolt))
			elif pr < 0.91:
				var t_rack: float = (pr - 0.81) / 0.10
				var pull_curve: float = _smootherstep01(t_rack / 0.62) if t_rack < 0.62 else (1.0 - _smootherstep01((t_rack - 0.62) / 0.38))
				bolt_z = 0.054 * pull_curve
				hand_pos = bolt_pos + Vector3(0.0, 0.0, bolt_z)
				hand_rot = bolt_rot + Vector3(-0.10 * pull_curve, 0.0, 0.0)
				hand_grip = 0.95
				weapon_pos.z += bolt_z * 0.28
				weapon_rot.x += pull_curve * 0.048
				weapon_rot.y -= pull_curve * 0.032
			else:
				var t_ret: float = _smootherstep01((pr - 0.91) / 0.09)
				hand_pos = bolt_pos.lerp(hand_rest, t_ret) + Vector3(-0.032, -0.010, 0.0) * sin(PI * t_ret)
				hand_rot = bolt_rot.lerp(hand_rot_rest, t_ret)
				hand_grip = lerpf(0.78, left_grip_rest, t_ret)

	return {
		"stage": stage,
		"weapon_pos": weapon_pos,
		"weapon_rot": weapon_rot,
		"hand_pos": hand_pos,
		"hand_rot": hand_rot,
		"hand_grip": hand_grip,
		"right_hand_pos": r_hand_pos,
		"right_hand_rot": r_hand_rot,
		"right_hand_grip": r_hand_grip,
		"mag_offset": mag_offset,
		"mag_rot": mag_rot,
		"mag_visible": mag_visible,
		"bolt_z": bolt_z,
		"drum_swing_x": drum_swing_x,
		"drum_roll_z": drum_roll_z,
	}


static func get_reload_cue_id(cue_idx: int, weapon_idx: int) -> StringName:
	var sfx_id: StringName = &"reload_mag_out"
	if cue_idx == 0:
		if weapon_idx == 1:
			sfx_id = &"reload_plasma_cell"
		elif weapon_idx == 2:
			sfx_id = &"reload_drum_spin"
		else:
			sfx_id = &"reload_mag_out"
	elif cue_idx == 1:
		sfx_id = &"reload_drum_spin" if weapon_idx == 2 else &"reload_mag_in"
	else:
		if weapon_idx == 1:
			sfx_id = &"reload_plasma_cell"
		elif weapon_idx == 2:
			sfx_id = &"reload_mag_in"
		else:
			sfx_id = &"reload_bolt_rack"
	return sfx_id


func update_rig(
	delta: float,
	fps_cam: Camera3D,
	horiz_vel: Vector2,
	cam_yaw: float,
	on_floor: bool,
	is_reloading: bool,
	is_dashing: bool,
	weapon_idx: int,
	shared_reload_phase: float = -1.0
) -> void:
	_sync_active_weapon(weapon_idx)
	_scanner_left = maxf(0.0, _scanner_left - delta)
	var scanning: bool = _scanner != null and _scanner_left > 0.0 and not is_reloading
	if _scanner != null:
		_scanner.visible = scanning
	var target_ads: float = 0.0 if is_reloading or scanning else (1.0 if is_ads_target else 0.0)
	ads_blend = lerpf(ads_blend, target_ads, minf(1.0, delta * 13.0)) if delta > 0.0 else target_ads
	var want_sniper_scope: bool = _is_visible_fps and active_weapon_index == 3 and not is_reloading and not scanning
	sniper_scope_alpha = clampf((ads_blend - 0.58) / 0.28, 0.0, 1.0) if want_sniper_scope else 0.0
	sniper_scope_overlay_active = want_sniper_scope and ads_blend >= 0.72
	if _weapon_pivot != null:
		_weapon_pivot.visible = not sniper_scope_overlay_active
	if _canvas_layer != null:
		_canvas_layer.visible = _is_visible_fps and not sniper_scope_overlay_active

	recoil_pos = maxf(0.0, recoil_pos - delta * 0.34)
	recoil_pitch = maxf(0.0, recoil_pitch - delta * 0.42)
	recoil_roll = lerpf(recoil_roll, 0.0, minf(1.0, delta * 16.0))
	_bolt_kick = maxf(0.0, _bolt_kick - delta * 14.0)
	_equip_drop = maxf(0.0, _equip_drop - delta * 3.8)
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(1.0, delta * 11.0))

	if _muzzle_timer > 0.0:
		_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
	if weapon_heat > 0.0 and delta > 0.0:
		weapon_heat = maxf(0.0, weapon_heat - HEAT_COOL_RATE * delta)
	_apply_weapon_heat_visuals()
	for i: int in range(_muzzles.size()):
		if _muzzles[i] != null:
			_muzzles[i].visible = _is_visible_fps and (_muzzle_timer > 0.0) and (i == active_weapon_index)

	if is_reloading and not _reload_active:
		start_reload_sequence(weapon_idx, 1.5)
	elif not is_reloading and _reload_active:
		cancel_reload_sequence()

	var rpose: Dictionary = {}
	if _reload_active:
		if shared_reload_phase >= 0.0:
			reload_progress = shared_reload_phase
		else:
			if delta > 0.0:
				_reload_elapsed += delta
				reload_progress = clampf(_reload_elapsed / _reload_duration, 0.0, 1.0)
			for i: int in RELOAD_CUE_PHASES.size():
				var flag: int = 1 << i
				if reload_progress >= RELOAD_CUE_PHASES[i] and (_reload_cue_mask & flag) == 0:
					_reload_cue_mask |= flag
					var cue: StringName = get_reload_cue_id(i, active_weapon_index)
					reload_sfx_events_fired.append(cue)
					AudioManager.play_sfx(cue, 0.04)
		rpose = evaluate_reload_pose(reload_progress, active_weapon_index)
		reload_stage = int(rpose.get("stage", ReloadStage.IDLE))
		last_left_hand_pos = rpose.get("hand_pos", get_support_grip(active_weapon_index)) as Vector3
		last_mag_offset = rpose.get("mag_offset", Vector3.ZERO) as Vector3
		last_bolt_offset_z = float(rpose.get("bolt_z", 0.0))
	else:
		reload_stage = ReloadStage.IDLE
		last_left_hand_pos = get_support_grip(active_weapon_index)
		last_mag_offset = Vector3.ZERO
		last_bolt_offset_z = 0.0

	var bob_on: bool = head_bob_enabled and SaveManager.is_fps_head_bob_enabled()
	var spd: float = horiz_vel.length()
	var spd_ratio: float = clampf(spd / 6.4, 0.0, 1.3)
	_breath_phase += delta * 2.1
	var bob_att: float = lerpf(1.0, 0.04, ads_blend)
	var bob_off := Vector3.ZERO
	if bob_on:
		if on_floor and spd > 0.45:
			_bob_phase += delta * (7.5 + spd_ratio * 4.0)
			bob_off.x = cos(_bob_phase) * 0.011 * spd_ratio * bob_att
			bob_off.y = absf(sin(_bob_phase)) * -0.013 * spd_ratio * bob_att
		else:
			bob_off.y = sin(_breath_phase) * 0.0022 * bob_att
		var right_world := Vector2(cos(cam_yaw), -sin(cam_yaw))
		var strafe_amt: float = horiz_vel.dot(right_world) / 6.4 if spd > 0.2 else 0.0
		_strafe_roll_cur = lerpf(_strafe_roll_cur, clampf(-strafe_amt * 0.055 * bob_att, -0.08, 0.08) * (1.0 - ads_blend), minf(1.0, delta * 12.0))
	else:
		_strafe_roll_cur = lerpf(_strafe_roll_cur, 0.0, minf(1.0, delta * 14.0))
	last_bob_offset = bob_off

	if _vm_camera == null or _weapon_pivot == null:
		return

	if fps_cam != null and fps_cam.is_inside_tree():
		_vm_camera.global_transform = fps_cam.global_transform
	_vm_camera.fov = lerpf(58.0, 44.0, ads_blend)

	var idx: int = clampi(active_weapon_index, 0, FPSViewmodelBuilder.HIP_POSITIONS.size() - 1)
	var base_pos: Vector3 = FPSViewmodelBuilder.HIP_POSITIONS[idx].lerp(FPSViewmodelBuilder.ADS_POSITIONS[idx], ads_blend)

	var target_reload_off: Vector3 = (rpose.get("weapon_pos", Vector3.ZERO) as Vector3) if _reload_active else Vector3.ZERO
	var target_reload_rot: Vector3 = (rpose.get("weapon_rot", Vector3.ZERO) as Vector3) if _reload_active else Vector3.ZERO
	if delta <= 0.0:
		_reload_pos_cur = target_reload_off
		_reload_rot_cur = target_reload_rot
	else:
		var r_blend: float = 1.0 - exp(-delta * (28.0 if _reload_active else 18.0))
		_reload_pos_cur = _reload_pos_cur.lerp(target_reload_off, r_blend)
		_reload_rot_cur = _reload_rot_cur.lerp(target_reload_rot, r_blend)
	var dash_rot := Vector3(-0.18, 0.16, 0.22) if is_dashing else Vector3.ZERO
	var equip_off := Vector3(0.0, -_equip_drop * 0.16, 0.0)

	# Transição suave de abaixamento da arma em água funda (nado/mergulho)
	var target_swim: float = 1.0 if _swim_lower_target else 0.0
	_swim_lower_blend = target_swim if delta <= 0.0 else lerpf(_swim_lower_blend, target_swim, minf(1.0, delta * 9.0))
	var swim_pos_off := Vector3(0.025, -0.27, 0.09) * _swim_lower_blend
	var swim_rot_off := Vector3(-0.78, 0.26, 0.22) * _swim_lower_blend

	_weapon_pivot.position = base_pos + bob_off + Vector3(_sway_offset.x, _sway_offset.y, recoil_pos) + _reload_pos_cur + equip_off + swim_pos_off
	_weapon_pivot.rotation = Vector3(
		recoil_pitch + _sway_offset.y * 1.15 - _equip_drop * 0.45,
		-_sway_offset.x * 1.45,
		recoil_roll + _strafe_roll_cur
	) + _reload_rot_cur + dash_rot + swim_rot_off

	# Keep the lens on the camera ray while recoil and sway rotate the rifle around the sight.
	var lock_weight: float = get_optic_alignment_weight() * (1.0 - _swim_lower_blend)
	if lock_weight > 0.0:
		var sight: Vector3 = _weapon_pivot.transform * (_optic_centers[idx] as Vector3)
		_weapon_pivot.position -= Vector3(sight.x, sight.y, 0.0) * lock_weight

	if active_weapon_index < _bolts.size() and _bolts[active_weapon_index] != null:
		var rest_bz: float = _bolt_rest_z[active_weapon_index] if active_weapon_index < _bolt_rest_z.size() else -0.02
		var r_bolt_z: float = float(rpose.get("bolt_z", 0.0)) if _reload_active else 0.0
		_bolts[active_weapon_index].position.z = rest_bz + lerpf(0.0, 0.045, _bolt_kick) + r_bolt_z
	if active_weapon_index < _mags.size() and _mags[active_weapon_index] != null and active_weapon_index != 2:
		var rest_mp: Vector3 = _mag_rest_pos[active_weapon_index] if active_weapon_index < _mag_rest_pos.size() else Vector3(0.0, -0.075, -0.062)
		var rest_mr: Vector3 = _mag_rest_rot[active_weapon_index] if active_weapon_index < _mag_rest_rot.size() else Vector3.ZERO
		if _reload_active:
			_mags[active_weapon_index].position = rest_mp + (rpose.get("mag_offset", Vector3.ZERO) as Vector3)
			_mags[active_weapon_index].rotation = rest_mr + (rpose.get("mag_rot", Vector3.ZERO) as Vector3)
			_mags[active_weapon_index].visible = bool(rpose.get("mag_visible", true))
		else:
			var mag_ret: float = 1.0 if delta <= 0.0 else minf(1.0, delta * 18.0)
			_mags[active_weapon_index].position = _mags[active_weapon_index].position.lerp(rest_mp, mag_ret)
			_mags[active_weapon_index].rotation = _mags[active_weapon_index].rotation.lerp(rest_mr, mag_ret)
			_mags[active_weapon_index].visible = true
	if _drum != null:
		if _reload_active and active_weapon_index == 2:
			_drum.position = _drum_rest_pos + Vector3(float(rpose.get("drum_swing_x", 0.0)), 0.0, 0.0)
			_drum.rotation.z = _drum_angle_target + float(rpose.get("drum_roll_z", 0.0))
		else:
			_drum.position = _drum.position.lerp(_drum_rest_pos, minf(1.0, maxf(delta, 0.016) * 16.0))
			_drum.rotation.z = lerpf(_drum.rotation.z, _drum_angle_target, minf(1.0, delta * 16.0))

	var grip_prof: Dictionary = get_weapon_grip_profile(active_weapon_index)
	var rest_l_pos: Vector3 = grip_prof["left_pos"] as Vector3
	var rest_l_rot: Vector3 = grip_prof["left_rot"] as Vector3
	var rest_l_grip: float = float(grip_prof["left_grip"])
	var rest_l_elbow: Vector3 = grip_prof["left_elbow"] as Vector3
	var rest_r_pos: Vector3 = grip_prof["right_pos"] as Vector3
	var rest_r_rot: Vector3 = grip_prof["right_rot"] as Vector3
	var rest_r_grip: float = float(grip_prof["right_grip"])
	var rest_r_elbow: Vector3 = grip_prof["right_elbow"] as Vector3

	if _left_glove != null and _left_forearm != null:
		var left_grip_pos: Vector3 = (rpose.get("hand_pos", rest_l_pos) as Vector3) if _reload_active else rest_l_pos
		var left_rot: Vector3 = (rpose.get("hand_rot", rest_l_rot) as Vector3) if _reload_active else rest_l_rot
		var left_grip_val: float = float(rpose.get("hand_grip", rest_l_grip)) if _reload_active else rest_l_grip
		if scanning:
			left_grip_pos = Vector3(-0.36, 0.095, -0.35)
			left_rot = Vector3(0.08, 0.12, 0.15)
			left_grip_val = 0.50
		# Durante a recarga a mão acompanha exatamente o carregador/ferrolho (sem atraso que descole a mão do pente!)
		var hand_follow: float = 1.0 if (_reload_active or delta <= 0.0) else (1.0 - exp(-delta * 22.0))
		_left_glove.position = _left_glove.position.lerp(left_grip_pos, hand_follow)
		_left_glove.rotation = _left_glove.rotation.lerp(left_rot, hand_follow)
		if scanning:
			_scanner.position = _weapon_pivot.to_local(_left_glove.global_position) + Vector3(-0.01, 0.090, -0.027)
			_scanner.rotation = Vector3(-0.10, 0.16, 0.10)
		_set_glove_grip(_left_glove, left_grip_val)
		var l_elbow_dyn: Vector3 = rest_l_elbow + (_left_glove.position - rest_l_pos) * Vector3(0.32, 0.45, 0.25)
		_align_sleeve(_left_forearm, _left_glove, l_elbow_dyn, 0.161)

	if _right_glove != null and _right_forearm != null:
		var r_target_pos: Vector3 = (rpose.get("right_hand_pos", rest_r_pos) as Vector3) if _reload_active else rest_r_pos
		var r_target_rot: Vector3 = (rpose.get("right_hand_rot", rest_r_rot) as Vector3) if _reload_active else rest_r_rot
		var r_target_grip: float = float(rpose.get("right_hand_grip", rest_r_grip)) if _reload_active else rest_r_grip
		var r_follow: float = 1.0 if (_reload_active or delta <= 0.0) else (1.0 - exp(-delta * 24.0))
		_right_glove.position = _right_glove.position.lerp(r_target_pos, r_follow)
		_right_glove.rotation = _right_glove.rotation.lerp(r_target_rot, r_follow)
		_set_glove_grip(_right_glove, r_target_grip)
		var r_elbow_dyn: Vector3 = rest_r_elbow + (_right_glove.position - rest_r_pos) * Vector3(0.30, 0.40, 0.22)
		_align_sleeve(_right_forearm, _right_glove, r_elbow_dyn, 0.132)

	if not _shell_casings.is_empty():
		var keep_casings: Array[Dictionary] = []
		for c_entry: Dictionary in _shell_casings:
			var c_node := c_entry.get("node") as Node3D
			var c_age: float = float(c_entry.get("age", 0.0)) + delta
			if c_node == null or not is_instance_valid(c_node) or c_age >= SHELL_CASING_LIFETIME:
				if c_node != null and is_instance_valid(c_node):
					c_node.queue_free()
				continue
			var c_vel: Vector3 = c_entry.get("vel", Vector3.ZERO) as Vector3
			var c_spin: Vector3 = c_entry.get("spin", Vector3.ZERO) as Vector3
			c_vel.y -= 6.8 * delta
			c_entry["vel"] = c_vel
			c_entry["age"] = c_age
			c_node.position += c_vel * delta
			c_node.rotation += c_spin * delta
			keep_casings.append(c_entry)
		_shell_casings = keep_casings


func _sync_active_weapon(weapon_idx: int, instant: bool = false) -> void:
	var max_idx: int = (_weapons.size() - 1) if not _weapons.is_empty() else 3
	var clamped: int = clampi(weapon_idx, 0, max_idx)
	if clamped == _last_weapon_idx:
		return
	if _last_weapon_idx >= 0 and not instant:
		_equip_drop = 0.85
	_last_weapon_idx = clamped
	active_weapon_index = clamped
	for i: int in range(_weapons.size()):
		if _weapons[i] != null:
			_weapons[i].visible = (i == active_weapon_index)
	weapon_heat *= 0.35
	_apply_weapon_heat_visuals()


func _apply_weapon_heat_visuals() -> void:
	var glow_t: float = smoothstep(0.18, 1.0, weapon_heat)
	for i: int in range(_heat_mats.size()):
		var hm := _heat_mats[i] as StandardMaterial3D
		if hm != null:
			hm.emission_energy_multiplier = (glow_t * 2.6) if (i == active_weapon_index) else 0.0
	for i: int in range(_smoke_emitters.size()):
		var sm := _smoke_emitters[i] as CPUParticles3D
		if sm != null:
			sm.emitting = _is_visible_fps and (i == active_weapon_index) and (weapon_heat >= HEAT_SMOKE_THRESHOLD)

static func _set_glove_grip(glove: Node3D, grip: float, pinch: float = 0.0) -> void:
	var mesh := glove as MeshInstance3D
	if mesh != null and mesh.get_blend_shape_count() > 0:
		mesh.set_blend_shape_value(0, clampf(grip, 0.0, 1.0))
		if mesh.get_blend_shape_count() > 1:
			mesh.set_blend_shape_value(1, clampf(pinch, 0.0, 1.0))


static func _align_sleeve(sleeve: Node3D, glove: Node3D, elbow: Vector3, half_length: float) -> void:
	var wrist: Vector3 = glove.transform * Vector3(0.0, 0.0, 0.044)
	var delta_v: Vector3 = wrist - elbow
	if delta_v.length_squared() < 0.0001:
		return
	var forearm_dir: Vector3 = delta_v.normalized()
	var up_hint: Vector3 = (Vector3.UP * 0.78 + glove.transform.basis.y * 0.22).normalized()
	if absf(forearm_dir.dot(up_hint)) > 0.96:
		up_hint = Vector3.RIGHT
	sleeve.transform = Transform3D(Basis.looking_at(forearm_dir, up_hint), wrist - forearm_dir * half_length)


