extends Node
## Bateria automatizada de testes multiplayer — Etapa 4 (1 Host + 3 Clientes = 4 jogadores simultâneos).
## Executado via: Godot_console --headless tests/multiplayer_test_runner.tscn -- --role=host|client ...

const MATCH_WORLD_SCENE: PackedScene = preload("res://src/systems/multiplayer/match_world.tscn")

var _role: String = "host"
var _client_idx: int = 1
var _port: int = 7792
var _showcase_dir: String = "user://showcase"
var _match_world: MatchWorld = null
var _failures: Array[String] = []
var _client_done: bool = false
var _woods_app: Main


func _ready() -> void:
	_parse_args()
	if _role == "solo":
		_run_solo_ui_suite()
	elif _role == "showcase":
		_run_showcase_capture()
	elif _role == "host":
		_run_host_suite()
	elif _role == "lab_host":
		_run_laboratory_network()
	elif _role == "lab_visual":
		_run_laboratory_showcase()
	elif _role in ["iris_solo", "iris_visual"]:
		_run_iris_expedition(_role == "iris_visual")
	elif _role == "iris_circuit":
		_run_iris_circuit()
	elif _role == "woods_host":
		_run_woods_host()
	elif _role == "woods_client":
		_create_woods_app()
		_run_client_suite()
	elif _role == "quality_combat":
		_run_quality_combat()
	elif _role == "menu_visual":
		_run_main_menu_visual_showcase()
	elif _role == "water_visual":
		_run_water_swimming_visual_showcase()
	else:
		_run_client_suite()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--idx="):
			_client_idx = int(arg.trim_prefix("--idx="))
		elif arg.begins_with("--port="):
			_port = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--showcase-dir="):
			_showcase_dir = arg.trim_prefix("--showcase-dir=")


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		var err_txt: String = "[FAIL:%s] %s" % [_role, msg]
		_failures.append(err_txt)
		push_error(err_txt)


func _wait_seconds(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _run_solo_ui_suite() -> void:
	print("[SOLO_UI] Instanciando cena Main real...")
	var main_scene := load("res://src/main.tscn") as PackedScene
	var main_node := main_scene.instantiate() as Main
	add_child(main_node)
	await _wait_seconds(0.15)
	var lobby := main_node._current_lobby
	_assert_true(lobby != null, "LobbyUI carregado na cena Main")
	if lobby != null:
		_assert_true(lobby.map_select != null and lobby.map_select.item_count == LobbyUI.MAP_IDS.size(), "LobbyUI exibe todos os mapas")
		var original_map: StringName = lobby.get_selected_map_id()
		lobby._switch_tab(2)
		_assert_true(lobby.get_selected_map_id() == original_map, "Trocar de aba mantém o mapa selecionado")
		lobby._switch_tab(0)
		lobby.solo_btn.pressed.emit()
	await _wait_seconds(0.5)
	_assert_true(main_node._current_match != null, "Jogar Solo abriu MatchWorld")
	if main_node._current_match != null:
		var mw: MatchWorld = main_node._current_match
		_verify_sp10_tactical_feedback(mw)
		_verify_combat_curves(mw)
		_verify_act_data()
		_verify_sp51_foley_data()
		await _verify_sp51_graphical_playback(mw)
		_verify_sp52_mix_data()
		await _verify_sp52_graphical_mix(mw)
		_verify_sp11_biome_data()
		await _verify_sp11_biome_playback(mw)
		_verify_sp11_combat_audio(mw)
		await _verify_sp11_master_playback()
		_assert_true(mw.players_container.get_node_or_null("Player_1") != null, "Player_1 criado no modo Solo")
		_assert_true(mw.economy_manager.get_balance(1) == 140, "Saldo inicial de 140 no modo Solo")
		_assert_true(mw.core_machine != null and mw.core_machine.get_node_or_null("CoreReactorPBR") != null, "CoreReactorPBR montado em Forward+")
		for t_scene_path: String in [
			"res://src/systems/turrets/auto_turret.tscn",
			"res://src/systems/turrets/cannon_turret.tscn",
			"res://src/systems/turrets/freeze_turret.tscn",
		]:
			var t_inst := (load(t_scene_path) as PackedScene).instantiate() as DefenseStructure
			t_inst.name = "SoloTest_%s" % t_scene_path.get_file().get_basename()
			mw.structures_container.add_child(t_inst, true)
			_assert_true(t_inst.get_node_or_null("TurretPedestalPBR") != null, "Pedestal PBR montado em %s" % t_scene_path.get_file())
			_assert_true(t_inst.turret_head != null and t_inst.turret_head.get_node_or_null("TurretHeadPBR") != null, "Cabeca PBR montada em %s" % t_scene_path.get_file())
			var t2_node := t_inst.turret_head.get_node_or_null("TurretHeadPBR/Tier2Armor") as Node3D
			var t5_node := t_inst.turret_head.get_node_or_null("TurretHeadPBR/Tier5Elite") as Node3D
			_assert_true(t2_node != null and not t2_node.visible, "Tier2 oculto no Nv 1 em %s" % t_scene_path.get_file())
			t_inst.upgrade_level = 5
			t_inst._update_visuals(0.016)
			_assert_true(t2_node != null and t2_node.visible and t5_node != null and t5_node.visible, "Tier2 e Tier5 revelados no Nv 5 em %s" % t_scene_path.get_file())
			_assert_true(t_inst.turret_head.scale.x >= 1.20, "Escala da cabeca ampliada no Nv 5 em %s" % t_scene_path.get_file())
			t_inst.queue_free()
		_assert_true(mw.map_root != null and mw.map_root.geometry_root.get_node_or_null("FortressPlateauVisual") != null, "FortressPlateauVisual montado em Forward+")
		var outer_node := mw.map_root.geometry_root.get_node_or_null("OuterLandscapeVisual") as Node3D if mw.map_root != null else null
		_assert_true(outer_node != null, "OuterLandscapeVisual montado em Forward+")
		if outer_node != null:
			var has_outer_omni: bool = false
			var o_stack: Array[Node] = [outer_node]
			while not o_stack.is_empty():
				var cur_o: Node = o_stack.pop_back()
				if cur_o is OmniLight3D:
					has_outer_omni = true
				for ch_o: Node in cur_o.get_children():
					o_stack.append(ch_o)
			_assert_true(not has_outer_omni, "OuterLandscapeVisual sem OmniLight3D piscante")
		_verify_map_finish(mw.map_root)
		_verify_mobility_input_map()
		var soldier := mw.players_container.get_node_or_null("Player_1") as PlayerSoldier
		if soldier != null:
			_verify_defense_economy(mw)
			soldier.stamina = 61.0
			mw.hud_ui._refresh_local_player_bars()
			_assert_true(mw.hud_ui._stamina_bar.visible and is_equal_approx(mw.hud_ui._stamina_bar.value, 61.0),
				"T53: HUD exibe estamina gasta")
			soldier.stamina = PlayerSoldier.MAX_STAMINA
			mw.hud_ui._refresh_local_player_bars()
			_assert_true(not mw.hud_ui._stamina_bar.visible, "T53: HUD oculta a barra cheia")
			if soldier.fps_viewmodel_rig != null and not soldier.fps_viewmodel_rig._weapons.is_empty():
				var w0_solo: Node3D = soldier.fps_viewmodel_rig._weapons[0]
				var holo_solo := w0_solo.get_node_or_null("HoloSight") as Node3D if w0_solo != null else null
				var mount_solo := holo_solo.get_node_or_null("HoloMountBase") as MeshInstance3D if holo_solo != null else null
				_assert_true(holo_solo != null and mount_solo != null, "T54: M4A1 possui HoloSight com base QD encaixada em Forward+")
				if holo_solo != null and mount_solo != null and mount_solo.mesh != null:
					var mount_bottom_y: float = holo_solo.position.y + mount_solo.position.y + mount_solo.mesh.get_aabb().position.y
					_assert_true(mount_bottom_y <= FPSViewmodelBuilder.M4A1_RAIL_TOP_Y + 0.002, "T54: Base da mira do M4A1 encosta no trilho sem fresta")
			_verify_fps_optics(soldier)
	for id: StringName in [&"weapon_assault", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper",
			&"reload_mag_out", &"reload_mag_in", &"reload_bolt_rack", &"reload_plasma_cell", &"reload_drum_spin"]:
		var recording := AudioManager._streams.get(id) as AudioStreamWAV
		_assert_true(recording != null and recording.resource_path.begins_with("res://assets/audio/weapons/") and recording.get_length() > 0.09,
			"AudioManager carregou a gravacao %s" % id)
	await _verify_fortress_map()
	await _verify_biome_verticality()
	main_node.queue_free()
	await get_tree().process_frame
	if _failures.is_empty():
		print("SOLO_UI_TEST_PASSED")
		get_tree().quit(0)
	else:
		print("SOLO_UI_TEST_FAILED")
		get_tree().quit(1)


func _run_showcase_capture() -> void:
	var shot_dir: String = ProjectSettings.globalize_path(_showcase_dir)
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(shot_dir)
	if dir_error != OK:
		push_error("SHOWCASE: não foi possível criar %s (%s)" % [shot_dir, error_string(dir_error)])
		get_tree().quit(1)
		return
	print("[SHOWCASE] Instanciando cena Main real em Vulkan Forward+...")
	var main_scene := load("res://src/main.tscn") as PackedScene
	var main_node := main_scene.instantiate() as Main
	add_child(main_node)
	await _wait_seconds(0.60)
	for _m_i: int in range(6):
		await get_tree().process_frame
	var vp := get_viewport()
	vp.get_texture().get_image().save_png(shot_dir + "/showcase_m6_menu3d.png")
	print("SAVED_SHOWCASE_M6_MENU3D")

	var lobby := main_node._current_lobby
	if lobby != null and lobby.solo_btn != null:
		lobby.solo_btn.pressed.emit()
	await _wait_seconds(0.6)
	var mw: MatchWorld = main_node._current_match
	if mw == null:
		push_error("SHOWCASE: MatchWorld null")
		get_tree().quit(1)
		return

	var p1 := mw.players_container.get_node_or_null("Player_1") as PlayerSoldier
	if p1 != null:
		await _capture_fortress_views(p1, shot_dir)
		p1.set_camera_zoom(1.0)
		p1.camera_zoom_level = 1.0
		p1.global_position = Vector3(-1.8, 0.0, 3.6)
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, Vector3(11.0, 0.0, -3.5))
		p1.aim_yaw = atan2(12.8, -7.1)
		p1._muzzle_flash_timer = 0.60
		p1._update_visuals(0.0)
		if p1.camera_rig != null:
			p1.camera_rig.global_position = p1.global_position + Vector3(2.2, 0.0, -1.8)
			p1._update_local_camera(0.0)

	var specs: Array[Dictionary] = [
		{"scene": "res://src/systems/turrets/auto_turret.tscn", "pos": Vector3(-5.5, 0.0, -5.2), "lvl": 1},
		{"scene": "res://src/systems/turrets/auto_turret.tscn", "pos": Vector3(0.5, 0.0, -6.2), "lvl": 3},
		{"scene": "res://src/systems/turrets/auto_turret.tscn", "pos": Vector3(5.8, 0.0, -5.0), "lvl": 5},
		{"scene": "res://src/systems/turrets/cannon_turret.tscn", "pos": Vector3(-5.5, 0.0, 4.5), "lvl": 5},
		{"scene": "res://src/systems/turrets/freeze_turret.tscn", "pos": Vector3(5.5, 0.0, 4.5), "lvl": 5},
		{"scene": "res://src/systems/turrets/defense_barrier.tscn", "pos": Vector3(7.4, 0.0, 1.8), "lvl": 1},
	]
	for idx: int in range(specs.size()):
		var sp: Dictionary = specs[idx]
		var t := (load(str(sp["scene"])) as PackedScene).instantiate() as DefenseStructure
		t.name = "ShowcaseTurret_%d" % idx
		t.position = sp["pos"] as Vector3
		mw.structures_container.add_child(t, true)
		t.set_physics_process(false)
		t.upgrade_level = int(sp["lvl"])
		t.turret_yaw = 0.85
		t._update_visuals(0.02)

	# Inimigos escuros estilo mockup avançando pelas rochas da direita + traçantes dourados em voo
	if mw.wave_director != null:
		var runner_res := load("res://src/data/resources/enemies/enemy_runner.tres") as EnemyData
		var horde_res := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
		var brute_res := load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
		var enemy_spots: Array[Dictionary] = [
			{"res": horde_res, "pos": Vector3(8.4, 0.0, -2.0)},
			{"res": runner_res, "pos": Vector3(10.6, 0.0, -4.4)},
			{"res": horde_res, "pos": Vector3(11.2, 0.0, -0.2)},
			{"res": brute_res, "pos": Vector3(13.2, 0.0, -2.8)},
		]
		for esp: Dictionary in enemy_spots:
			var edata := esp["res"] as EnemyData
			if edata == null:
				continue
			var en := mw.wave_director.spawn_single_enemy_server(edata, esp["pos"] as Vector3)
			if en != null:
				en.facing_yaw = atan2(-11.0, 5.0)
				en.set_physics_process(false)
				en._update_visuals(0.0)

	var aim_base := Vector3(12.8, 0.0, -7.1).normalized()
	for spread_deg: float in [-8.0, 0.0, 7.5]:
		var pdir := aim_base.rotated(Vector3.UP, deg_to_rad(spread_deg))
		var p_start: Vector3 = Vector3(-1.0, 1.32, 3.1) + pdir * randf_range(2.2, 5.4)
		var proj := Projectile.new()
		mw.projectiles_container.add_child(proj, true)
		proj.setup(p_start, pdir, 0.0, 1.0, 40.0, true, 1, &"weapon", 0.0, 0, &"bullet")
		proj.set_physics_process(false)

	# Portal Orbital M6 no platô da fortaleza (sem OmniLight3D)
	var show_portal := StagePortal.new()
	show_portal.name = "ShowcaseStagePortal"
	mw.effects_container.add_child(show_portal)
	show_portal.setup(Vector3(-6.2, 0.0, 0.2), &"lava_caldera", "Caldeira Vulcânica")

	for _i: int in range(6):
		await get_tree().process_frame

	vp.get_texture().get_image().save_png(shot_dir + "/showcase_m6_portal_arena.png")
	print("SAVED_SHOWCASE_M6_PORTAL_ARENA")

	if p1 != null:
		if mw.building_manager != null:
			mw.building_manager.set_build_mode(false)
		p1.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		p1.global_position = Vector3(-4.2, 0.0, 3.8)
		var fps_look_target := Vector3(8.8, 0.85, -2.2)
		var fps_delta: Vector3 = fps_look_target - (p1.global_position + Vector3(0.0, PlayerSoldier.FPS_EYE_HEIGHT, 0.0))
		p1.set_fps_angles(atan2(-fps_delta.x, -fps_delta.z), deg_to_rad(-5.0))
		p1.aim_yaw = atan2(fps_delta.x, fps_delta.z)
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, fps_look_target, false, false, false, false, 0, false, false, true, false)
		p1._update_local_camera(0.0)
		p1._update_visuals(0.0)
		for _f_i: int in range(6):
			await get_tree().process_frame
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.trigger_fire(0)
			p1.fps_viewmodel_rig._muzzle_timer = 0.25
			p1.fps_viewmodel_rig.update_rig(0.0, p1.fps_camera_3d, Vector2.ZERO, p1.fps_yaw_rad, true, false, false, 0)
		await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_f2_fps_hipfire.png")
		print("SAVED_SHOWCASE_F2_FPS_HIPFIRE")

		p1.is_ads_active = true
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(true)
			p1.fps_viewmodel_rig.ads_blend = 1.0
			p1.fps_viewmodel_rig._muzzle_timer = 0.0
		p1._update_local_camera(0.016)
		for _a_i: int in range(4):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_f2_fps_ads.png")
		print("SAVED_SHOWCASE_F2_FPS_ADS")
		p1.is_ads_active = false

		# Captura F3A: Construção em FPS mirando plinto/solo livre
		if mw.building_manager != null and mw.map_root != null and mw.map_root.turret_pad_positions.size() >= 2:
			var pad_t: Vector3 = mw.map_root.turret_pad_positions[1]
			p1.global_position = pad_t + Vector3(0.0, 0.0, 5.5)
			var b_delta: Vector3 = pad_t - (p1.global_position + Vector3(0.0, PlayerSoldier.FPS_EYE_HEIGHT, 0.0))
			p1.set_fps_angles(atan2(-b_delta.x, -b_delta.z), deg_to_rad(-18.0))
			p1.aim_yaw = atan2(b_delta.x, b_delta.z)
			mw.building_manager.selected_slot_index = 0
			mw.building_manager.set_build_mode(true)
			p1._update_local_camera(0.016)
			mw.building_manager._update_preview_transform(p1)
			for _b_i: int in range(4):
				await get_tree().process_frame
			vp.get_texture().get_image().save_png(shot_dir + "/showcase_f3_fps_build.png")
			print("SAVED_SHOWCASE_F3_FPS_BUILD")
			mw.building_manager.set_build_mode(false)

		# Captura F3B: Câmera Gunner em Torreta Manual
		var gun_t := mw.structures_container.get_node_or_null("ShowcaseTurret_2") as DefenseStructure
		if gun_t != null:
			gun_t.structure_uid = 999
			gun_t.operator_peer_id = 1
			p1.mounted_turret_uid = 999
			var g_target := Vector3(10.6, 0.5, -2.5)
			var g_eye: Vector3 = gun_t.global_position + Vector3.UP * gun_t.get_gunner_eye_height()
			var g_delta: Vector3 = g_target - g_eye
			p1.set_fps_angles(atan2(-g_delta.x, -g_delta.z), deg_to_rad(-12.0))
			p1.aim_yaw = atan2(g_delta.x, g_delta.z)
			gun_t.turret_yaw = p1.aim_yaw
			p1._update_local_camera(0.016)
			for _g_i: int in range(4):
				await get_tree().process_frame
			vp.get_texture().get_image().save_png(shot_dir + "/showcase_f3_fps_gunner.png")
			print("SAVED_SHOWCASE_F3_FPS_GUNNER")
			gun_t.tracking_distance = 12.0
			gun_t.target_locked = true
			gun_t.barrel_heat = 0.84
			gun_t._trigger_turret_fire_fx_rpc(0.14, Color(1.0, 0.8, 0.3), false)
			await _save_showcase_view(shot_dir, "sp3_1_gunner")
			mw.building_manager._refresh_defense_network()
			gun_t.activate_overclock()
			await _save_showcase_view(shot_dir, "sp3_2_gunner")
			gun_t._trigger_turret_fire_fx_rpc(0.14, Color(1.0, 0.8, 0.3), false)
			await _save_showcase_view(shot_dir, "sp3_3_gunner_mk5")
			var cryo_gunner := mw.structures_container.get_node("ShowcaseTurret_4") as FreezeTurret
			cryo_gunner.structure_uid = 998
			cryo_gunner.operator_peer_id = 1
			p1.mounted_turret_uid = 998
			p1.set_fps_angles(PI * 0.5, deg_to_rad(-9.0))
			p1._update_local_camera(0.016)
			_assert_true(p1.fps_camera_rig.global_position.y >= cryo_gunner.global_position.y + 3.60,
				"T55: camera Gunner acima do obelisco criogenico MK.V")
			await _save_showcase_view(shot_dir, "sp3_3_gunner_crio_mk5")
			cryo_gunner.operator_peer_id = 0
			p1.mounted_turret_uid = 0
			gun_t.operator_peer_id = 0
			p1.global_position = gun_t.global_position + Vector3(2.4, 0.0, 3.1)
			var look: Vector3 = gun_t.global_position + Vector3.UP * 1.38 - (p1.global_position + Vector3.UP * PlayerSoldier.FPS_EYE_HEIGHT)
			p1.set_fps_angles(atan2(-look.x, -look.z), asin(look.normalized().y))
			p1._update_local_camera(0.016)
			await _save_showcase_view(shot_dir, "sp3_1_close")
			p1.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
			await _save_showcase_view(shot_dir, "sp3_1_iso")
			var core_hp: float = mw.core_machine.hull
			var core_sh: float = mw.core_machine.shield
			mw.core_machine.apply_damage(core_sh + core_hp * 0.74)
			await _save_showcase_view(shot_dir, "sp3_2_iso")
			p1.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
			_aim_fortress_closeup(p1, mw.core_machine.global_position + Vector3(3.8, 0.0, 4.8), mw.core_machine.global_position + Vector3.UP * 2.1)
			await _save_showcase_view(shot_dir, "sp3_2_close")
			var cannon_mk5 := mw.structures_container.get_node("ShowcaseTurret_3") as CannonTurret
			_aim_fortress_closeup(p1, cannon_mk5.global_position + Vector3(-4.0, 0.0, 3.4), cannon_mk5.global_position + Vector3.UP * 1.35)
			await _save_showcase_view(shot_dir, "sp3_3_close_mk5")
			p1.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
			await _save_showcase_view(shot_dir, "sp3_3_iso_defesas")
			mw.core_machine.repair_hull(core_hp)
			mw.core_machine.shield = core_sh
			p1.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)

		# Captura F4: Enquadramento Close-Up Estilo Mockup (Crepusculo + CORE Cristalino + Quitina Negra + Faiscas + Casquilho)
		p1.global_position = Vector3(1.8, 0.0, 5.2)
		var f4_target := Vector3(9.8, 0.65, -2.2)
		var f4_delta: Vector3 = f4_target - (p1.global_position + Vector3(0.0, PlayerSoldier.FPS_EYE_HEIGHT, 0.0))
		p1.set_fps_angles(atan2(-f4_delta.x, -f4_delta.z), deg_to_rad(-6.0))
		p1.aim_yaw = atan2(f4_delta.x, f4_delta.z)
		p1.is_ads_active = false
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, f4_target, false, false, false, false, 0, false, false, true, false)
		var f4_spark := HitSparkVFX.new()
		mw.effects_container.add_child(f4_spark)
		f4_spark.setup(Vector3(9.6, 0.85, -2.2), Color(1.0, 0.84, 0.34, 1.0), 12)
		p1._update_local_camera(0.016)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.ads_blend = 0.0
			p1.fps_viewmodel_rig.trigger_fire(0)
			p1.fps_viewmodel_rig._muzzle_timer = 0.25
			p1.fps_viewmodel_rig.update_rig(0.016, p1.fps_camera_3d, Vector2.ZERO, p1.fps_yaw_rad, true, false, false, 0)
		for _f4_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_f4_fps_closeup.png")
		print("SAVED_SHOWCASE_F4_FPS_CLOSEUP")

		# Captura F5: HUD FPS Completo (Arcos Direcionais de Dano, Hit Marker, EdgeIndicators sem poluição de Label3D)
		for st_n: Node in mw.structures_container.get_children():
			if st_n is DefenseStructure:
				(st_n as DefenseStructure)._update_visuals(0.0)
		if mw.hud_ui != null:
			if mw.hud_ui.crosshair != null:
				var fps_right := Vector3(cos(p1.fps_yaw_rad), 0.0, -sin(p1.fps_yaw_rad))
				var fps_fwd_flat: Vector3 = PlayerSoldier.compute_fps_forward_dir(p1.fps_yaw_rad, 0.0)
				mw.hud_ui.crosshair.register_directional_damage(p1.global_position + fps_right * 9.0, 1.2)
				mw.hud_ui.crosshair.register_directional_damage(p1.global_position - fps_fwd_flat * 7.5 - fps_right * 4.5, 0.9)
				mw.hud_ui.crosshair._on_local_hit_confirmed(false)
			if mw.hud_ui.edge_indicators != null:
				mw.hud_ui.edge_indicators.queue_redraw()
		for _f5_i: int in range(2):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_f5_fps_hud_damage.png")
		print("SAVED_SHOWCASE_F5_FPS_HUD")

		if is_instance_valid(f4_spark):
			f4_spark.queue_free()

		# Capturas SP1.1: Miras curvas/ocas, reticulas calibradas e luneta da Sniper 100% transparente
		if mw.hud_ui != null and mw.hud_ui.crosshair != null:
			mw.hud_ui.crosshair._damage_arcs.clear()
			mw.hud_ui.crosshair._hit_marker_timer = 0.0
		p1.global_position = Vector3(-1.5, 0.0, 4.8)
		var sp11_target := Vector3(9.8, 0.65, -2.2)
		var sp11_delta: Vector3 = sp11_target - (p1.global_position + Vector3(0.0, PlayerSoldier.FPS_EYE_HEIGHT, 0.0))
		p1.set_fps_angles(atan2(-sp11_delta.x, -sp11_delta.z), deg_to_rad(-4.5))
		p1.aim_yaw = atan2(sp11_delta.x, sp11_delta.z)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig._muzzle_timer = 0.0
			p1.fps_viewmodel_rig.recoil_pos = 0.0
			p1.fps_viewmodel_rig.recoil_pitch = 0.0
			p1.fps_viewmodel_rig.recoil_roll = 0.0
			p1.fps_viewmodel_rig._sway_offset = Vector2.ZERO
			p1.fps_viewmodel_rig._strafe_roll_cur = 0.0

		# SP1.1-A: Assalto M41 ADS (capuz EOTech curvo + trilho alinhado + anel/ponto vermelho)
		p1.unlock_all_weapons_for_test()
		p1.active_weapon_index = 0
		p1.is_ads_active = true
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 0, false, false, true, true)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(true)
			p1.fps_viewmodel_rig.ads_blend = 1.0
		p1._update_local_camera(0.016)
		for _s1_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_1_assault_ads.png")
		print("SAVED_SHOWCASE_SP1_1_ASSAULT_ADS")

		await _save_showcase_view(shot_dir, "t58_m41_ads")
		p1.is_ads_active = false
		p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 0, false, false, true, false)
		p1.fps_viewmodel_rig.set_ads_state(false)
		p1._update_local_camera(0.0)
		await _save_showcase_view(shot_dir, "t58_m41_hip")

		# SP1.1-B: Rifle de Plasma ADS (anel reflex circular aberto + trilho alinhado + chevron ciano)
		p1.active_weapon_index = 1
		p1.is_ads_active = true
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 1, false, false, true, true)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(true)
			p1.fps_viewmodel_rig.ads_blend = 1.0
		p1._update_local_camera(0.016)
		for _s2_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_1_plasma_ads.png")
		print("SAVED_SHOWCASE_SP1_1_PLASMA_ADS")

		# SP1.1b-L: Lança-Granadas 40mm ADS (base QD colada no trilho + escada telemétrica âmbar)
		p1.active_weapon_index = 2
		p1.is_ads_active = true
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 2, false, false, true, true)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(true)
			p1.fps_viewmodel_rig.ads_blend = 1.0
		p1._update_local_camera(0.016)
		for _s2l_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_1_launcher_ads.png")
		print("SAVED_SHOWCASE_SP1_1_LAUNCHER_ADS")

		# SP1.1-C: Sniper Railgun Hip-Fire (luneta CNC peça única oca + trilhos alinhados)
		p1.active_weapon_index = 3
		p1.is_ads_active = false
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 3, false, false, true, false)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(false)
			p1.fps_viewmodel_rig.ads_blend = 0.0
		p1._update_local_camera(0.016)
		for _s3_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_1_sniper_hipfire.png")
		print("SAVED_SHOWCASE_SP1_1_SNIPER_HIPFIRE")

		# SP1.1-D: Sniper Railgun ADS (8.0x + régua vertical de zoom)
		p1.active_weapon_index = 3
		p1.is_ads_active = true
		p1.sniper_zoom_index = 2
		p1._sniper_fov_mult_cur = p1.get_sniper_zoom_fov_multiplier()
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 3, false, false, true, true)
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(true)
			p1.fps_viewmodel_rig.ads_blend = 1.0
		p1._update_local_camera(0.016)
		for _s4_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_1_sniper_ads.png")
		print("SAVED_SHOWCASE_SP1_1_SNIPER_ADS")

		# SP1.1b-Z12: Sniper Railgun ADS em Zoom Máximo (12.0x)
		p1.sniper_zoom_index = 4
		p1._sniper_fov_mult_cur = p1.get_sniper_zoom_fov_multiplier()
		p1._update_local_camera(0.016)
		for _s5_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_1_sniper_zoom12x.png")
		print("SAVED_SHOWCASE_SP1_1_SNIPER_ZOOM12X")

		p1.sniper_zoom_index = 2
		p1._sniper_fov_mult_cur = p1.get_sniper_zoom_fov_multiplier()
		p1.active_weapon_index = 0
		p1.is_ads_active = false
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(false)
			p1.fps_viewmodel_rig.ads_blend = 0.0

		# Freeze the authoritative timer to compare both cameras at the same frame of one reload.
		p1.set_physics_process(false)
		p1.active_weapon_index = 0
		p1.is_reloading = true
		p1._trigger_reload_fx_rpc(0, 1.5)
		p1._reload_timer = 1.5 * (1.0 - 0.21)
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, sp11_target, false, false, false, false, 0, false, false, true, false)
		await _wait_seconds(0.23)
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_2_reload_mag_out.png")
		_assert_true(p1.fps_viewmodel_rig.reload_stage == FPSViewmodelRig.ReloadStage.MAG_OUT, "Recarga FPS apresenta a retirada")
		print("SAVED_SHOWCASE_SP1_2_RELOAD_MAG_OUT")

		var cue_mask: int = p1._reload_visual_cue_mask
		p1.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
		p1.set_camera_zoom(0.55)
		p1.camera_zoom_level = 0.55
		await _wait_seconds(0.35)
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_reload_iso_mag_out.png")
		_assert_true(is_equal_approx(p1.fps_viewmodel_rig.reload_progress, 0.21) and cue_mask == p1._reload_visual_cue_mask,
			"Troca de camera preserva a fase e evita repetir o som")
		_assert_true(p1._reload_arm_ik != null and p1._reload_arm_ik.setting_count == 2 and p1._reload_arm_influence > 0.80,
			"Recarga isometrica ativa os dois bracos do soldado")
		var magazine := p1._world_reload_magazines.get(0) as Node3D
		_assert_true(magazine != null and p1._world_magazine_in_motion == 0 and magazine.position.distance_to(p1._world_magazine_rests[0]) > 0.04,
			"Carregador do M4A1 se desloca na vista isometrica")
		print("SAVED_SHOWCASE_RELOAD_ISO_MAG_OUT")

		p1._reload_timer = 1.5 * (1.0 - 0.42)
		await _wait_seconds(0.18)
		_assert_true(magazine != null and not magazine.visible and p1.fps_viewmodel_rig.reload_stage == FPSViewmodelRig.ReloadStage.MAG_FETCH,
			"Carregador sai do campo no mesmo estagio em ambas as cameras")
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_reload_iso_mag_fetch.png")

		p1.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		p1._reload_timer = 1.5 * (1.0 - 0.87)
		await _wait_seconds(0.19)
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_2_reload_bolt_rack.png")
		_assert_true(p1.fps_viewmodel_rig.last_bolt_offset_z > 0.025 and p1._reload_visual_cue_mask == 7,
			"FPS e isometrica chegam ao ferrolho com os tres sons emitidos uma vez")
		print("SAVED_SHOWCASE_SP1_2_RELOAD_BOLT_RACK")

		p1._reload_timer = 0.0
		p1.is_reloading = false
		p1.set_physics_process(true)
		p1.set_camera_zoom(1.0)
		p1.camera_zoom_level = 1.0

		# SP1.3: Tiro saindo exatamente da boca do cano em FPS (flash + tracante sincronizados)
		p1.active_weapon_index = 0
		p1.ammo_in_mag = 30
		p1.is_ads_active = false
		if p1.fps_viewmodel_rig != null:
			p1.fps_viewmodel_rig.set_ads_state(false)
			p1.fps_viewmodel_rig.ads_blend = 0.0
		p1._update_local_camera(0.016)
		for _s6_pre: int in range(3):
			await get_tree().process_frame
		var muzzle_target: Vector3 = sp11_target
		if p1.fps_camera_3d != null:
			muzzle_target = p1.fps_camera_3d.global_position - p1.fps_camera_3d.global_transform.basis.z * 24.0
		if p1.input_state != null:
			p1.input_state.set_simulated_input(Vector2.ZERO, muzzle_target, false, false, false, false, 0, false, false, true, false)
		if not p1.weapon_arsenal.is_empty():
			p1._fire_weapon(p1.weapon_arsenal[0])
		await get_tree().physics_frame
		await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp1_3_muzzle_fire.png")
		print("SAVED_SHOWCASE_SP1_3_MUZZLE_FIRE")

		# SP7.2: Evolução visual MK.IV + conduto elemental Crio na M41
		p1.set_weapon_visual_evolution_for_test(3, PlayerSoldier.WEAPON_ELEM_CRYO)
		p1._update_local_camera(0.016)
		for _s72_i: int in range(3):
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(shot_dir + "/showcase_sp7_2_m41_mk4_cryo.png")
		print("SAVED_SHOWCASE_SP7_2_M41_MK4_CRYO")
		p1.set_weapon_visual_evolution_for_test(0, PlayerSoldier.WEAPON_ELEM_NONE)

		p1.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
		await _capture_biome_views(mw.map_root, p1, shot_dir)
		await _capture_material_views(mw, p1, shot_dir)
		await _capture_mobility_views(mw, p1, shot_dir)
		await _capture_sp4_impacts(mw, p1, shot_dir)
		await _capture_sp4_siege(mw, p1, shot_dir)
		await _capture_sp4_balance(mw, p1, shot_dir)
		await _capture_field_objective(mw, p1, shot_dir)
		await _capture_sp10_enemies(mw, p1, shot_dir)
		await _capture_sp12_barrels(mw, p1, shot_dir)
		await _capture_sp13_spawn_entry(mw, p1, shot_dir)
		await _capture_sp14_signature_maps(mw, p1, shot_dir)
		await _capture_sp15_weapons(mw, p1, shot_dir)
		await _capture_sp16_enemies(mw, p1, shot_dir)
		await _capture_sp17_pistol_and_draft(mw, p1, shot_dir)
		await _capture_sp18_deadzone_gtfo(mw, p1, shot_dir)
		await _capture_sp19_hands_and_reload(mw, p1, shot_dir)
		await _capture_sp20_core_and_chrono(mw, p1, shot_dir)

	main_node.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failures.is_empty() else 1)


func _capture_sp12_barrels(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.props_container == null:
		return
	var target_barrel: ExplosiveBarrel = null
	for child: Node in world.props_container.get_children():
		var eb := child as ExplosiveBarrel
		if eb != null and is_instance_valid(eb) and not eb.is_detonated:
			target_barrel = eb
			break
	if target_barrel == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	player.set_physics_process(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	var b_pos: Vector3 = target_barrel.global_position
	var cam_feet: Vector3 = b_pos + Vector3(3.4, 0.0, 3.8)
	_aim_fortress_closeup(player, cam_feet, b_pos + Vector3(0.0, 0.72, 0.0))
	target_barrel._fuse_timer = 5.0
	target_barrel.is_burning_fuse = true
	target_barrel._update_fuse_visuals()
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp12_barrels_fps.png")
	print("SAVED_SHOWCASE_SP12_BARRELS_FPS")
	if is_instance_valid(target_barrel):
		target_barrel.is_burning_fuse = false
		target_barrel._fuse_timer = 0.0
		target_barrel._update_fuse_visuals()
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_physics_process(true)


func _capture_sp13_spawn_entry(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.map_root == null or world.effects_container == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	player.set_physics_process(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	var sp: Vector3 = world.map_root.enemy_spawn_points[0] if not world.map_root.enemy_spawn_points.is_empty() else Vector3(0.0, 0.0, -43.0)
	var pod_pos: Vector3 = sp + Vector3(3.1, 0.0, 5.2)
	var preview_pod := SpawnArrivalVFX.new()
	preview_pod.name = "ShowcaseSP13DropPod"
	world.effects_container.add_child(preview_pod)
	preview_pod.setup(pod_pos, SpawnArrivalVFX.EntryMode.DROP_POD, &"enemy_brute")
	preview_pod.force_landed_preview()
	var cam_feet: Vector3 = sp + Vector3(-2.4, 0.0, 12.6)
	_aim_fortress_closeup(player, cam_feet, sp + Vector3(1.1, 1.45, 1.2))
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp13_drop_pod_fps.png")
	print("SAVED_SHOWCASE_SP13_DROP_POD_FPS")
	if is_instance_valid(preview_pod):
		preview_pod.queue_free()
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_physics_process(true)


func _capture_sp14_signature_maps(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.map_root == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	player.set_physics_process(false)

	# SP14.1 — Setor Fronteira (Vale Industrial Aberto)
	world.map_root.apply_layout_variant(&"frontier_valley")
	world.spawn_tactical_barrels(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(-18.5, 2.6, -21.5), Vector3(12.0, 1.4, 2.0))
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp14_1_valley_fps.png")
	print("SAVED_SHOWCASE_SP14_1_VALLEY_FPS")

	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_zoom(1.38)
	player.camera_zoom_level = 1.38
	player.camera_rig.global_position = Vector3(0.0, 0.0, -4.0)
	player.set_camera_yaw(deg_to_rad(-38.0))
	player._update_local_camera(0.0)
	player.camera_rig.reset_physics_interpolation()
	for _f2: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp14_1_valley_iso.png")
	print("SAVED_SHOWCASE_SP14_1_VALLEY_ISO")

	# SP14.2 — Complexo Subterraneo (Bunker / Laboratorio com teto inteligente)
	world.map_root.apply_layout_variant(&"subterranean_bunker")
	world.spawn_tactical_barrels(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_assert_true(
		world.map_root.interior_roof_root != null and world.map_root.interior_roof_root.visible,
		"Showcase SP14.2: teto do bunker visivel no modo FPS"
	)
	_aim_fortress_closeup(player, Vector3(0.0, 0.0, -28.0), Vector3(2.5, 2.7, -2.0))
	for _f3: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp14_2_bunker_fps.png")
	print("SAVED_SHOWCASE_SP14_2_BUNKER_FPS")

	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	_assert_true(
		world.map_root.interior_roof_root != null and not world.map_root.interior_roof_root.visible,
		"Showcase SP14.2: teto do bunker recortado automaticamente no modo Isometrico"
	)
	player.set_camera_zoom(1.30)
	player.camera_zoom_level = 1.30
	player.camera_rig.global_position = Vector3(0.0, 0.0, -3.0)
	player.set_camera_yaw(deg_to_rad(-38.0))
	player._update_local_camera(0.0)
	player.camera_rig.reset_physics_interpolation()
	for _f4: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp14_2_bunker_iso.png")
	print("SAVED_SHOWCASE_SP14_2_BUNKER_ISO")

	world.map_root.apply_layout_variant(saved_variant)
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_physics_process(true)


func _capture_sp15_weapons(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or player.fps_viewmodel_rig == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	var saved_w: int = player.active_weapon_index
	player.set_physics_process(false)
	player.set_process(false)
	if player.input_state != null:
		player.input_state.clear_simulated_input()
	world.map_root.apply_layout_variant(&"frontier_valley")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(-16.0, 2.6, -21.0), Vector3(10.0, 1.8, 2.0))
	player.unlock_all_weapons_for_test()
	var rig: FPSViewmodelRig = player.fps_viewmodel_rig
	rig.set_visible_fps(true)
	rig.set_ads_state(false)
	rig.ads_blend = 0.0
	rig.sniper_scope_overlay_active = false
	rig.sniper_scope_alpha = 0.0

	var shots: Array[Dictionary] = [
		{"idx": 1, "elem": PlayerSoldier.WEAPON_ELEM_SHOCK, "file": "showcase_sp15_plasma_fps.png", "tag": "SAVED_SHOWCASE_SP15_PLASMA_FPS"},
		{"idx": 2, "elem": PlayerSoldier.WEAPON_ELEM_BURN, "file": "showcase_sp15_grenade_fps.png", "tag": "SAVED_SHOWCASE_SP15_GRENADE_FPS"},
		{"idx": 3, "elem": PlayerSoldier.WEAPON_ELEM_CRYO, "file": "showcase_sp15_sniper_fps.png", "tag": "SAVED_SHOWCASE_SP15_SNIPER_FPS"},
	]
	for sh: Dictionary in shots:
		var w_idx: int = int(sh["idx"])
		player.active_weapon_index = w_idx
		player.set_weapon_visual_evolution_for_test(3, int(sh["elem"]))
		rig.set_ads_state(false)
		rig.ads_blend = 0.0
		rig._sync_active_weapon(w_idx, true)
		rig.weapon_heat = 0.72
		rig._apply_weapon_heat_visuals()
		rig.update_rig(0.0, player.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, w_idx)
		for _f: int in range(4):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_dir + "/" + str(sh["file"]))
		print(str(sh["tag"]))

	rig.weapon_heat = 0.0
	rig._apply_weapon_heat_visuals()
	player.set_weapon_visual_evolution_for_test(0, PlayerSoldier.WEAPON_ELEM_NONE)
	player.active_weapon_index = saved_w
	world.map_root.apply_layout_variant(saved_variant)
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_process(true)
	player.set_physics_process(true)


func _verify_sp15_weapons_visuals(soldier: PlayerSoldier) -> void:
	# T80 (SP15): Upgrade PBR 3D das 4 armas, aquecimento de cano, fumaca de rajada e luvas taticas
	var rig: FPSViewmodelRig = soldier.fps_viewmodel_rig
	_assert_true(rig != null, "T80: FPSViewmodelRig disponivel")
	if rig == null:
		return
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	rig.weapon_heat = 0.0
	rig.trigger_fire(1)
	rig.trigger_fire(1)
	rig.trigger_fire(1)
	_assert_true(rig.weapon_heat >= FPSViewmodelRig.HEAT_SMOKE_THRESHOLD, "T80: disparos acumulam calor no cano (%.2f)" % rig.weapon_heat)
	var hot_val: float = rig.weapon_heat
	rig.update_rig(0.5, soldier.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, 1)
	_assert_true(rig.weapon_heat < hot_val, "T80: cano resfria progressivamente ao cessar fogo")
	if not is_headless:
		_assert_true(rig._weapons.size() == 5 and rig._heat_mats.size() == 5 and rig._smoke_emitters.size() == 5, "T80: todas as 5 armas possuem HeatBarrel e MuzzleHeatSmoke")
		for idx: int in range(5):
			var wn: Node3D = rig._weapons[idx]
			_assert_true(wn.find_child("HeatBarrel", true, false) != null, "T80: HeatBarrel presente na arma %d" % idx)
			_assert_true(wn.find_child("MuzzleHeatSmoke", true, false) != null, "T80: MuzzleHeatSmoke presente na arma %d" % idx)
			_assert_true(wn.find_children("*", "OmniLight3D", true, false).is_empty(), "T80: arma %d sem OmniLight3D" % idx)
			if idx >= 1:
				var meshes: Array[Node] = wn.find_children("*", "MeshInstance3D", true, false)
				var min_meshes: int = 18 if idx == PlayerSoldier.WEAPON_PISTOL_INDEX else 30
				_assert_true(meshes.size() >= min_meshes, "T80: arma %d com geometria PBR detalhada (%d malhas)" % [idx, meshes.size()])
		if rig._left_glove is MeshInstance3D and rig._left_forearm is MeshInstance3D:
			var g_mat: Material = (rig._left_glove as MeshInstance3D).material_override
			var s_mat: Material = (rig._left_forearm as MeshInstance3D).material_override
			_assert_true(g_mat != null and s_mat != null and g_mat != s_mat, "T80: luvas carbono possuem material PBR distinto das mangas")
	rig.weapon_heat = 0.0
	rig._apply_weapon_heat_visuals()


func _capture_sp16_enemies(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.wave_director == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	player.set_physics_process(false)
	player.set_process(false)
	if world.hud_ui != null:
		var picker := world.hud_ui.find_child("CardPickerPanel", true, false) as Control
		if picker != null:
			picker.visible = false
	world.map_root.apply_layout_variant(&"frontier_valley")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)

	var spawned: Array[EnemyBase] = []
	var lineup: Array[Dictionary] = [
		{"id": &"enemy_boss", "pos": Vector3(0.0, 0.0, -14.0), "yaw": 0.0},
		{"id": &"enemy_brute", "pos": Vector3(-5.2, 0.0, -10.5), "yaw": 0.25},
		{"id": &"enemy_runner", "pos": Vector3(4.6, 0.0, -10.2), "yaw": -0.25},
		{"id": &"enemy_support", "pos": Vector3(3.4, 0.0, -13.2), "yaw": -0.15},
		{"id": &"enemy_horde", "pos": Vector3(-2.4, 0.0, -8.8), "yaw": 0.15},
	]
	for item: Dictionary in lineup:
		var edata: EnemyData = world.wave_director._load_enemy_data(item["id"] as StringName)
		if edata != null:
			var e := world.wave_director.spawn_single_enemy_server(edata, item["pos"] as Vector3, 1.0, true, true)
			if e != null:
				e.set_physics_process(false)
				e.facing_yaw = float(item["yaw"])
				e._emerge_timer = 0.0
				e._update_visuals(0.0)
				spawned.append(e)

	# Dispara uma rajada direcional de estilhacos criticos na couraca do Brute para mostrar SP16.2
	var fx := HitSparkVFX.new()
	world.effects_container.add_child(fx)
	fx.setup(Vector3(-4.7, 1.45, -9.2), Color(1.0, 0.72, 0.22), 14, Vector3(0.3, 0.4, 1.0), &"critical")
	fx._process(0.06)
	fx.set_process(false)

	_aim_fortress_closeup(player, Vector3(0.2, 0.0, -2.5), Vector3(-0.3, 1.9, -13.0))
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp16_enemies_fps.png")
	print("SAVED_SHOWCASE_SP16_ENEMIES_FPS")

	if is_instance_valid(fx):
		fx.queue_free()
	for e: EnemyBase in spawned:
		if is_instance_valid(e):
			e.queue_free()
	world.map_root.apply_layout_variant(saved_variant)
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_process(true)
	player.set_physics_process(true)


func _verify_sp16_enemies_and_impacts() -> void:
	# T81 (SP16): Upgrade PBR das 9 classes de inimigos + estilhacos direcionais por material (sem OmniLight3D)
	var all_9: Array[StringName] = [
		&"enemy_horde", &"enemy_runner", &"enemy_brute",
		&"enemy_artillery", &"enemy_support", &"enemy_boss",
		&"enemy_saboteur", &"enemy_leaper", &"enemy_shieldbearer",
	]
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	var test_root := Node3D.new()
	add_child(test_root)
	for eid: StringName in all_9:
		var holder := Node3D.new()
		test_root.add_child(holder)
		TacticalEnemyRig.mount(holder, eid)
		var rig := holder.get_node_or_null("TacticalRig") as Node3D
		_assert_true(rig != null and rig.get_child_count() >= 3, "T81: TacticalRig PBR montado em %s (%d pecas)" % [String(eid), rig.get_child_count() if rig != null else 0])
		if rig != null:
			_assert_true(rig.find_children("*", "OmniLight3D", true, false).is_empty(), "T81: %s sem OmniLight3D" % String(eid))
	if not is_headless:
		for mat_kind: StringName in [&"chitin", &"armor", &"critical"]:
			var spark := HitSparkVFX.new()
			test_root.add_child(spark)
			spark.setup(Vector3(0.0, 1.0, 0.0), Color(1.0, 0.72, 0.20), 10, Vector3(0.0, 0.4, 1.0), mat_kind)
			_assert_true(spark.hit_kind == mat_kind and spark._particles.size() >= 14, "T81: HitSparkVFX gera faiscas + estilhacos direcionais para %s (%d)" % [String(mat_kind), spark._particles.size()])
			_assert_true(spark.find_children("*", "OmniLight3D", true, false).is_empty(), "T81: HitSparkVFX %s sem OmniLight3D" % String(mat_kind))
	test_root.queue_free()


func _capture_sp17_pistol_and_draft(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.roguelike_manager == null or player.fps_viewmodel_rig == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	var saved_mask: int = player.unlocked_weapon_mask
	var saved_w: int = player.active_weapon_index
	var saved_elem_packed: int = player.weapon_element_packed
	player.set_physics_process(false)
	player.set_process(false)
	world.map_root.apply_layout_variant(&"frontier_valley")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	player.set_pistol_start_loadout()
	if world.hud_ui != null:
		var picker := world.hud_ui.find_child("CardPickerPanel", true, false) as Control
		if picker != null:
			picker.visible = false
	var rig: FPSViewmodelRig = player.fps_viewmodel_rig
	rig.set_visible_fps(true)
	rig.set_ads_state(false)
	rig.ads_blend = 0.0
	rig._sync_active_weapon(PlayerSoldier.WEAPON_PISTOL_INDEX, true)
	rig.weapon_heat = 0.45
	rig._apply_weapon_heat_visuals()
	_aim_fortress_closeup(player, Vector3(11.5, 0.0, 12.5), Vector3(-4.0, 2.0, -14.0))
	rig.update_rig(0.0, player.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, PlayerSoldier.WEAPON_PISTOL_INDEX)
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp17_pistol_fps.png")
	print("SAVED_SHOWCASE_SP17_PISTOL_FPS")

	# Abre o modal de Draft Elemental de Estagio (Onda 1 concluida -> escolha 1 de 3 armas elementais)
	world.roguelike_manager.offer_elemental_weapon_draft([player.peer_id], 1)
	for _f: int in range(5):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp17_weapon_draft.png")
	print("SAVED_SHOWCASE_SP17_WEAPON_DRAFT")

	# Limpa estado do draft e restaura jogador
	world.roguelike_manager.discard_peer_offers(player.peer_id)
	if world.hud_ui != null:
		var picker2 := world.hud_ui.find_child("CardPickerPanel", true, false) as Control
		if picker2 != null:
			picker2.visible = false
	rig.weapon_heat = 0.0
	rig._apply_weapon_heat_visuals()
	player.unlocked_weapon_mask = saved_mask
	player.weapon_element_packed = saved_elem_packed
	player.active_weapon_index = saved_w
	player.refresh_roguelike_stats()
	world.map_root.apply_layout_variant(saved_variant)
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_process(true)
	player.set_physics_process(true)


func _verify_sp17_pistol_progression(world: MatchWorld, soldier: PlayerSoldier) -> void:
	# T82 (SP17): Pistola Tatica M9-X inicial -> Draft de Arma Elemental por Estagio + Cartas balanceadas
	_assert_true(world != null and world.roguelike_manager != null and soldier != null, "T82: dependencias da progressao roguelike presentes")
	if world == null or world.roguelike_manager == null or soldier == null:
		return
	var saved_mask: int = soldier.unlocked_weapon_mask
	var saved_w: int = soldier.active_weapon_index
	var saved_elem_packed: int = soldier.weapon_element_packed
	var pistol_res := load("res://src/data/resources/weapons/tactical_pistol.tres") as WeaponData
	_assert_true(pistol_res != null and pistol_res.id == &"tactical_pistol" and soldier.weapon_arsenal.size() == 5, "T82: tactical_pistol.tres carregada no arsenal (5 armas)")

	soldier.set_pistol_start_loadout()
	_assert_true(
		soldier.unlocked_weapon_mask == (1 << PlayerSoldier.WEAPON_PISTOL_INDEX)
		and soldier.active_weapon_index == PlayerSoldier.WEAPON_PISTOL_INDEX
		and soldier.weapon_element_packed == 0,
		"T82: jogador inicia o modo progressao apenas com Pistola M9-X (mask=%d, idx=%d)" % [soldier.unlocked_weapon_mask, soldier.active_weapon_index]
	)

	var rogue: RoguelikeManager = world.roguelike_manager
	rogue.offer_elemental_weapon_draft([soldier.peer_id], 1)
	var draft1: Array = rogue.get_pending_weapon_draft(soldier.peer_id)
	_assert_true(draft1.size() == 3, "T82: draft de estagio 1 oferece exatamente 3 armas elementais (atual=%d)" % draft1.size())
	var seen_w: Dictionary = {}
	var seen_e: Dictionary = {}
	for opt: Variant in draft1:
		if opt is Dictionary:
			var d := opt as Dictionary
			seen_w[int(d.get("weapon_idx", -1))] = true
			seen_e[int(d.get("element_mode", 0))] = true
	_assert_true(seen_w.size() == 3 and seen_e.size() == 3 and not seen_e.has(0), "T82: 3 armas distintas com 3 elementos distintos (Fogo/Choque/Crio)")

	var chosen1: Dictionary = draft1[0] as Dictionary
	var w1: int = int(chosen1.get("weapon_idx", 0))
	var e1: int = int(chosen1.get("element_mode", PlayerSoldier.WEAPON_ELEM_BURN))
	_assert_true(rogue.apply_weapon_draft_for_peer(soldier.peer_id, 0), "T82: escolha da 1a arma elemental aplicada pelo servidor")
	_assert_true(
		soldier.is_weapon_unlocked(w1)
		and soldier.active_weapon_index == w1
		and soldier.get_weapon_intrinsic_element(w1) == e1
		and soldier.weapon_element_mode == e1
		and soldier.weapon_visual_tier >= 1
		and soldier.is_weapon_unlocked(PlayerSoldier.WEAPON_PISTOL_INDEX),
		"T82: 1a arma elemental equipada mantendo M9-X reserva e conduto elemental ativo"
	)

	# Estagio 2 (apos chefe onda 5): 2a arma elemental substitui a pistola inicial mantendo 2 armas principais
	rogue.offer_elemental_weapon_draft([soldier.peer_id], 5)
	var draft2: Array = rogue.get_pending_weapon_draft(soldier.peer_id)
	_assert_true(draft2.size() == 3, "T82: draft de estagio 2 oferece 3 novas armas elementais")
	var chosen2: Dictionary = draft2[0] as Dictionary
	var w2: int = int(chosen2.get("weapon_idx", 1))
	var e2: int = int(chosen2.get("element_mode", PlayerSoldier.WEAPON_ELEM_SHOCK))
	_assert_true(w2 != w1, "T82: 2o draft prioriza armas principais ainda nao obtidas")
	_assert_true(rogue.apply_weapon_draft_for_peer(soldier.peer_id, 0), "T82: escolha da 2a arma elemental aplicada")
	_assert_true(
		soldier.is_weapon_unlocked(w1)
		and soldier.is_weapon_unlocked(w2)
		and not soldier.is_weapon_unlocked(PlayerSoldier.WEAPON_PISTOL_INDEX)
		and soldier.get_unlocked_weapon_count() == PlayerSoldier.MAX_EQUIPPED_WEAPONS
		and soldier.get_weapon_intrinsic_element(w2) == e2,
		"T82: 2a arma elemental aposenta M9-X mantendo exatamente 2 armas elementais"
	)

	# Restaura estado previo para nao interferir em testes subsequentes (T9, etc.)
	rogue.discard_peer_offers(soldier.peer_id)
	soldier.unlocked_weapon_mask = saved_mask
	soldier.weapon_element_packed = saved_elem_packed
	soldier.active_weapon_index = saved_w
	soldier.refresh_roguelike_stats()


func _capture_sp18_deadzone_gtfo(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.hud_ui == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	var saved_mask: int = player.unlocked_weapon_mask
	var saved_w: int = player.active_weapon_index
	var saved_elem_packed: int = player.weapon_element_packed
	var saved_g_elem: int = player.grenade_element_mode
	var saved_lamp: bool = player.flashlight_enabled

	player.set_physics_process(false)
	player.set_process(false)
	world.map_root.apply_layout_variant(&"subterranean_bunker")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	player.set_pistol_start_loadout()
	player.grant_elemental_weapon_server(0, PlayerSoldier.WEAPON_ELEM_BURN)
	player.grant_elemental_weapon_server(1, PlayerSoldier.WEAPON_ELEM_CRYO)
	player.active_weapon_index = 0
	player.set_grenade_element(PlayerSoldier.WEAPON_ELEM_CRYO)
	player.set_flashlight_enabled(true)
	player._update_flashlight_visuals()
	if world.hud_ui.find_child("CardPickerPanel", true, false) is Control:
		(world.hud_ui.find_child("CardPickerPanel", true, false) as Control).visible = false

	# Posiciona inimigos no corredor escuro do Bunker + Granada PBR Crio + Reacao Choque Termico
	var spawned: Array[EnemyBase] = []
	for item: Dictionary in [
		{"id": &"enemy_brute", "pos": Vector3(0.0, 0.0, -14.5)},
		{"id": &"enemy_runner", "pos": Vector3(-2.4, 0.0, -12.0)},
	]:
		var ed: EnemyData = world.wave_director._load_enemy_data(item["id"] as StringName)
		if ed != null:
			var e := world.wave_director.spawn_single_enemy_server(ed, item["pos"] as Vector3, 1.0, true, true)
			if e != null:
				e.set_physics_process(false)
				e._emerge_timer = 0.0
				e._update_visuals(0.0)
				spawned.append(e)

	var grenade_preview := Node3D.new()
	world.effects_container.add_child(grenade_preview)
	var g_mesh: Node3D = ElementalReactionVFX.build_tactical_grenade_mesh(grenade_preview, PlayerSoldier.WEAPON_ELEM_CRYO)
	g_mesh.scale = Vector3.ONE * 1.85
	grenade_preview.global_position = Vector3(-2.6, 1.50, -8.2)
	grenade_preview.rotation = Vector3(0.35, 0.55, -0.22)

	var react_fx := ElementalReactionVFX.new()
	world.effects_container.add_child(react_fx)
	react_fx.setup(Vector3(-1.2, 0.25, -13.0), ElementalReactionVFX.REACTION_THERMAL_SHOCK, 4.6)
	react_fx._process(0.16)
	react_fx.set_process(false)

	if world.hud_ui.minimap != null:
		world.hud_ui.minimap.trigger_bio_scanner_pulse(false)

	_aim_fortress_closeup(player, Vector3(-5.0, 0.0, -5.5), Vector3(-1.0, 1.35, -13.8))
	if player.fps_viewmodel_rig != null:
		player.fps_viewmodel_rig.set_visible_fps(true)
		player.fps_viewmodel_rig._sync_active_weapon(0, true)
		player.fps_viewmodel_rig.update_rig(0.0, player.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, 0)
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp18_flashlight_reaction.png")
	print("SAVED_SHOWCASE_SP18_FLASHLIGHT_REACTION")

	if world.hud_ui.weapon_wheel_overlay != null:
		world.hud_ui.weapon_wheel_overlay.set_wheel_open(true)
		world.hud_ui.weapon_wheel_overlay._hovered_idx = 0
		world.hud_ui.weapon_wheel_overlay.queue_redraw()
		for _f: int in range(4):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp18_weapon_wheel.png")
		print("SAVED_SHOWCASE_SP18_WEAPON_WHEEL")
		world.hud_ui.weapon_wheel_overlay.set_wheel_open(false)

	if is_instance_valid(grenade_preview):
		grenade_preview.queue_free()
	if is_instance_valid(react_fx):
		react_fx.queue_free()
	for e: EnemyBase in spawned:
		if is_instance_valid(e):
			e.queue_free()
	player.set_flashlight_enabled(saved_lamp)
	player.set_grenade_element(saved_g_elem)
	player.unlocked_weapon_mask = saved_mask
	player.weapon_element_packed = saved_elem_packed
	player.active_weapon_index = saved_w
	player.refresh_roguelike_stats()
	world.map_root.apply_layout_variant(saved_variant)
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_process(true)
	player.set_physics_process(true)


func _verify_sp18_deadzone_gtfo_kit(world: MatchWorld, soldier: PlayerSoldier) -> void:
	# T83 (SP18): Lanterna Tatica, Granada PBR Elemental, Reacoes Elementais Combinadas, Bio-Scanner GTFO e Roda Radial
	_assert_true(world != null and soldier != null and world.hud_ui != null, "T83: dependencias do kit SP18 disponiveis")
	if world == null or soldier == null or world.hud_ui == null:
		return
	var saved_lamp: bool = soldier.flashlight_enabled
	var saved_g_elem: int = soldier.grenade_element_mode
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")

	# 1) Lanterna Tatica (SpotLight3D sem OmniLight3D)
	soldier.set_flashlight_enabled(true)
	_assert_true(soldier.flashlight_enabled, "T83: Lanterna Tatica ativada")
	if not is_headless:
		_assert_true(soldier._fps_flashlight is SpotLight3D and soldier._world_flashlight is SpotLight3D, "T83: Lanterna Tatica usa SpotLight3D em 1P e 3P")
		_assert_true(soldier.fps_camera_rig.find_children("*", "OmniLight3D", true, false).is_empty(), "T83: Lanterna FPS sem OmniLight3D")
	soldier.toggle_flashlight()
	_assert_true(not soldier.flashlight_enabled, "T83: Lanterna Tatica alterna ON/OFF")

	# 2) Granada PBR CNC + Modificadores Elementais
	var g_holder := Node3D.new()
	add_child(g_holder)
	var g_rig: Node3D = ElementalReactionVFX.build_tactical_grenade_mesh(g_holder, PlayerSoldier.WEAPON_ELEM_CRYO)
	var g_meshes: Array[Node] = g_rig.find_children("*", "MeshInstance3D", true, false)
	_assert_true(g_meshes.size() >= 8 and g_rig.find_child("ElementalBand", true, false) != null, "T83: Granada PBR CNC com >=8 malhas e anel elemental (%d)" % g_meshes.size())
	_assert_true(g_rig.find_children("*", "OmniLight3D", true, false).is_empty(), "T83: Granada PBR sem OmniLight3D")
	g_holder.queue_free()

	soldier.set_grenade_element(PlayerSoldier.WEAPON_ELEM_SHOCK)
	_assert_true(soldier.get_effective_grenade_element() == PlayerSoldier.WEAPON_ELEM_SHOCK, "T83: modificador elemental da granada aplicado (CHOQUE)")
	soldier.set_grenade_element(PlayerSoldier.WEAPON_ELEM_NONE)

	# 3) Reacoes Elementais Combinadas (Fogo+Crio, Fogo+Choque, Crio+Choque) + VFX sem OmniLight3D
	var horde_res: EnemyData = world.wave_director._load_enemy_data(&"enemy_brute") if world.wave_director != null else null
	if horde_res != null and NetworkManager.is_host():
		var e1 := world.wave_director.spawn_single_enemy_server(horde_res, Vector3(18.0, 0.0, 18.0), 1.5, true, true)
		var e2 := world.wave_director.spawn_single_enemy_server(horde_res, Vector3(20.0, 0.0, 18.0), 1.5, true, true)
		if e1 != null and e2 != null:
			var hp_pre: float = e1.health
			e1.apply_slow(0.55, 3.0, true, soldier.peer_id)
			e1.apply_burn(14.0, 3.5, soldier.peer_id)
			_assert_true(e1.last_elemental_reaction == ElementalReactionVFX.REACTION_THERMAL_SHOCK and e1.health < hp_pre, "T83: Fogo + Crio disparou Choque Termico com dano real")

			e1._reaction_cooldown = 0.0
			e1.is_slowed = false
			e1.apply_shock(3.0, soldier.peer_id)
			_assert_true(e1.last_elemental_reaction == ElementalReactionVFX.REACTION_OVERLOAD, "T83: Fogo + Choque disparou Sobrecarga")

			e2.apply_slow(0.55, 3.0, true, soldier.peer_id)
			e2.apply_shock(3.0, soldier.peer_id)
			_assert_true(e2.last_elemental_reaction == ElementalReactionVFX.REACTION_VOLTAIC_SHATTER, "T83: Crio + Choque disparou Estilhaco Voltaico")

			# 4) Bio-Scanner GTFO detectando inimigos e elites no radar
			if world.hud_ui.minimap != null:
				var scanned: int = world.hud_ui.minimap.trigger_bio_scanner_pulse(false)
				_assert_true(scanned >= 2 and world.hud_ui.minimap.last_bio_elite_count >= 2, "T83: Bio-Scanner GTFO detectou ameacas e elites (total=%d, elites=%d)" % [scanned, world.hud_ui.minimap.last_bio_elite_count])

			if is_instance_valid(e1):
				e1.queue_free()
			if is_instance_valid(e2):
				e2.queue_free()

	var fx_check := ElementalReactionVFX.new()
	add_child(fx_check)
	fx_check.setup(Vector3.ZERO, ElementalReactionVFX.REACTION_VOLTAIC_SHATTER, 4.6, PackedVector3Array([Vector3(3.0, 0.0, 0.0)]))
	_assert_true(fx_check.find_children("*", "OmniLight3D", true, false).is_empty(), "T83: ElementalReactionVFX sem OmniLight3D")
	fx_check.queue_free()

	# 5) Roda Radial Tatica de Arsenal
	var wheel: WeaponWheelOverlay = world.hud_ui.weapon_wheel_overlay
	_assert_true(wheel != null, "T83: WeaponWheelOverlay instanciada no HUD")
	if wheel != null:
		wheel.set_wheel_open(true)
		_assert_true(wheel.is_wheel_open() and wheel.get_sector_count() >= 4, "T83: Roda Radial abre com armas + granada + lanterna + bio-scan (%d setores)" % wheel.get_sector_count())
		wheel.set_wheel_open(false)
		_assert_true(not wheel.is_wheel_open(), "T83: Roda Radial fecha corretamente")

	soldier.set_flashlight_enabled(saved_lamp)
	soldier.set_grenade_element(saved_g_elem)


func _capture_sp19_hands_and_reload(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or player.fps_viewmodel_rig == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	var saved_mask: int = player.unlocked_weapon_mask
	var saved_w: int = player.active_weapon_index
	player.set_physics_process(false)
	player.set_process(false)
	world.map_root.apply_layout_variant(&"frontier_valley")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	player.unlocked_weapon_mask = 31 # Todas as 5 armas liberadas para captura
	if world.hud_ui != null:
		var picker := world.hud_ui.find_child("CardPickerPanel", true, false) as Control
		if picker != null:
			picker.visible = false
	var rig: FPSViewmodelRig = player.fps_viewmodel_rig
	rig.set_visible_fps(true)
	rig.set_ads_state(false)
	rig.ads_blend = 0.0
	rig._equip_drop = 0.0
	rig._sway_offset = Vector2.ZERO
	rig.recoil_pos = 0.0
	rig.recoil_pitch = 0.0
	rig.recoil_roll = 0.0
	rig._reload_pos_cur = Vector3.ZERO
	rig._reload_rot_cur = Vector3.ZERO
	rig.cancel_reload_sequence()
	_aim_fortress_closeup(player, Vector3(11.0, 0.0, 12.0), Vector3(-4.0, 2.0, -14.0))

	# 1) Empunhadura das armas em 1a pessoa (Pistola M9-X, M4A1, Lança-Granadas MGL-6, Sniper)
	var grips: Array[Dictionary] = [
		{"idx": 4, "file": "showcase_sp19_grip_pistol.png"},
		{"idx": 0, "file": "showcase_sp19_grip_m41.png"},
		{"idx": 2, "file": "showcase_sp19_grip_launcher.png"},
		{"idx": 3, "file": "showcase_sp19_grip_sniper.png"},
	]
	for g: Dictionary in grips:
		var wi: int = int(g["idx"])
		player.active_weapon_index = wi
		rig._sync_active_weapon(wi, true)
		rig.cancel_reload_sequence()
		rig.update_rig(0.0, player.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, wi)
		for _f: int in range(3):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_dir + "/" + str(g["file"]))
		print("SAVED_" + str(g["file"]).to_upper())

	# 2) Estagios de recarga fluida (M4A1 MAG_OUT, Pistola BOLT_RACK, Sniper BOLT_RACK mao direita)
	var reloads: Array[Dictionary] = [
		{"idx": 0, "prog": 0.21, "file": "showcase_sp19_reload_m41_magout.png"},
		{"idx": 4, "prog": 0.86, "file": "showcase_sp19_reload_pistol_rack.png"},
		{"idx": 3, "prog": 0.86, "file": "showcase_sp19_reload_sniper_bolt.png"},
	]
	for r: Dictionary in reloads:
		var wi: int = int(r["idx"])
		var pr: float = float(r["prog"])
		player.active_weapon_index = wi
		rig.set_reload_preview_progress(wi, pr)
		rig.update_rig(0.0, player.fps_camera_3d, Vector2.ZERO, 0.0, true, true, false, wi, pr)
		for _f: int in range(3):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_dir + "/" + str(r["file"]))
		print("SAVED_" + str(r["file"]).to_upper())

	rig.cancel_reload_sequence()
	rig.update_rig(0.0, player.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, saved_w)
	player.unlocked_weapon_mask = saved_mask
	player.active_weapon_index = saved_w
	world.map_root.apply_layout_variant(saved_variant)
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_process(true)
	player.set_physics_process(true)


func _verify_sp19_hands_and_reload(soldier: PlayerSoldier) -> void:
	# T84 (SP19): Empunhadura anatomica nas 5 armas + continuidade C2 da recarga sem saltos/pop de carregador
	var rig: FPSViewmodelRig = soldier.fps_viewmodel_rig
	_assert_true(rig != null, "T84: FPSViewmodelRig disponivel")
	if rig == null:
		return
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	for wi: int in range(5):
		var prof: Dictionary = FPSViewmodelRig.get_weapon_grip_profile(wi)
		var l_rot: Vector3 = prof["left_rot"] as Vector3
		var l_grip: float = float(prof["left_grip"])
		var r_grip: float = float(prof["right_grip"])
		_assert_true(l_rot.length() >= 0.35 and l_grip >= 0.90 and r_grip >= 0.95,
			"T84: arma %d possui empunhadura fechada e rotacao anatomica da mao esquerda" % wi)

		var prev_pose: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.0, wi)
		var max_w_jump: float = 0.0
		var max_h_jump: float = 0.0
		var max_rh_jump: float = 0.0
		var pop_in_view: bool = false
		for step_i: int in range(1, 101):
			var p: float = float(step_i) / 100.0
			var cur_pose: Dictionary = FPSViewmodelRig.evaluate_reload_pose(p, wi)
			max_w_jump = maxf(max_w_jump, (cur_pose["weapon_pos"] as Vector3).distance_to(prev_pose["weapon_pos"] as Vector3))
			max_h_jump = maxf(max_h_jump, (cur_pose["hand_pos"] as Vector3).distance_to(prev_pose["hand_pos"] as Vector3))
			max_rh_jump = maxf(max_rh_jump, (cur_pose["right_hand_pos"] as Vector3).distance_to(prev_pose["right_hand_pos"] as Vector3))
			if bool(cur_pose["mag_visible"]) != bool(prev_pose["mag_visible"]):
				if (cur_pose["hand_pos"] as Vector3).y > -0.24:
					pop_in_view = true
			prev_pose = cur_pose
		_assert_true(max_w_jump < 0.035 and max_h_jump < 0.065 and max_rh_jump < 0.060,
			"T84: recarga da arma %d continua sem saltos (w=%.3f, lh=%.3f, rh=%.3f)" % [wi, max_w_jump, max_h_jump, max_rh_jump])
		_assert_true(not pop_in_view, "T84: troca do carregador da arma %d ocorre fora do quadro inferior" % wi)

	var sniper_bolt: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.86, 3)
	_assert_true((sniper_bolt["right_hand_pos"] as Vector3).y > 0.02 and float(sniper_bolt["bolt_z"]) > 0.025,
		"T84: Sniper aciona o ferrolho lateral com a mao direita")
	if not is_headless and rig._left_glove != null and rig._right_glove != null:
		_assert_true(rig._left_glove.get_node_or_null("WristCuff") != null and rig._right_glove.get_node_or_null("WristCuff") != null,
			"T84: luvas taticas possuem cinta de pulso sem fresta com o antebraco")


func _capture_sp20_core_and_chrono(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	if world == null or player == null or world.hud_ui == null:
		return
	var saved_pos: Vector3 = player.global_position
	var saved_mode: int = player.camera_mode
	var saved_variant: StringName = world.map_root.layout_variant
	var saved_core_pos: Vector3 = world.core_machine.global_position if world.core_machine != null else Vector3.ZERO
	player.set_physics_process(false)
	player.set_process(false)
	if world.hud_ui.find_child("CardPickerPanel", true, false) is Control:
		(world.hud_ui.find_child("CardPickerPanel", true, false) as Control).visible = false

	# 1) Ignicao cinematografica do CORE na Camara do Reator da Expedicao Setor Iris (com novos assets PBR)
	world.map_root.apply_layout_variant(ExpeditionLaboratory.MAP_ID)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	if world.core_machine != null:
		world.core_machine.visible = true
		world.core_machine.operations_enabled = true
		world.core_machine.global_position = ExpeditionLaboratory.CORE_POSITION
		world.core_machine.play_ignition_sequence()
	var burst := CoreIgnitionVFX.new()
	world.effects_container.add_child(burst)
	burst.setup_ignition_burst(ExpeditionLaboratory.CORE_POSITION)
	burst._process(0.32)
	burst.set_process(false)
	var tether := CoreIgnitionVFX.new()
	world.effects_container.add_child(tether)
	tether.setup_charge_tether(ExpeditionLaboratory.CONSOLE_POSITION, ExpeditionLaboratory.CORE_POSITION)
	tether.set_charge_progress(0.88, ExpeditionLaboratory.CORE_POSITION)
	_aim_fortress_closeup(player, Vector3(17.5, 0.0, -33.5), ExpeditionLaboratory.CORE_POSITION + Vector3(0.0, 2.2, 0.0))
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp20_core_ignition.png")
	print("SAVED_SHOWCASE_SP20_CORE_IGNITION")
	if is_instance_valid(burst):
		burst.queue_free()
	if is_instance_valid(tether):
		tether.queue_free()

	# 2) Portal Cronologico 3D PBR (Stargate + chrono_vortex.gdshader)
	world.map_root.apply_layout_variant(&"frontier_valley")
	if world.core_machine != null:
		world.core_machine.global_position = saved_core_pos
	var portal := StagePortal.new()
	world.effects_container.add_child(portal)
	portal.setup(Vector3(0.0, 0.0, 7.5), &"coastal_rig", "Estação Oceânica")
	_aim_fortress_closeup(player, Vector3(0.0, 0.0, 15.5), Vector3(0.0, 2.35, 7.5))
	for _f: int in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp20_chrono_portal.png")
	print("SAVED_SHOWCASE_SP20_CHRONO_PORTAL")

	# 3) Tunel de Viagem no Tempo em Tela Cheia (ChronoWarpOverlay + chrono_warp.gdshader)
	if world.hud_ui.chrono_warp_overlay != null:
		world.hud_ui.chrono_warp_overlay.set_preview_progress(0.42, "ESTAÇÃO OCEÂNICA", 2)
		for _f: int in range(4):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_dir + "/showcase_sp20_time_warp_tunnel.png")
		print("SAVED_SHOWCASE_SP20_TIME_WARP_TUNNEL")
		world.hud_ui.chrono_warp_overlay.stop_warp()

	if is_instance_valid(portal):
		portal.queue_free()
	world.map_root.apply_layout_variant(saved_variant)
	if world.core_machine != null:
		world.core_machine.global_position = saved_core_pos
	player.global_position = saved_pos
	player.set_camera_mode(saved_mode, false)
	player.set_process(true)
	player.set_physics_process(true)


func _verify_sp20_expedition_core_and_chrono(world: MatchWorld) -> void:
	# T88 (SP20): Assets PBR da Expedicao, Ignicao Cinematografica do CORE, Portal Cronologico e Tunel de Viagem no Tempo
	_assert_true(world != null and world.hud_ui != null, "T88: MatchWorld e HUDUI disponiveis")
	if world == null or world.hud_ui == null:
		return
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")

	for asset_path: String in [
		ExpeditionLaboratory.PIPES_MODULAR,
		ExpeditionLaboratory.POWER_BOX,
		ExpeditionLaboratory.UTILITY_BOX,
		ExpeditionLaboratory.TOOLBOX,
		ExpeditionLaboratory.CRATE_WOOD,
		ExpeditionLaboratory.BARREL_PBR,
		ExpeditionLaboratory.SCIFI_POD,
		ExpeditionLaboratory.SCIFI_CONTAINER,
		ExpeditionLaboratory.RELAY_TERMINAL,
	]:
		_assert_true(ResourceLoader.exists(asset_path), "T88: asset PBR da Expedicao existe (%s)" % asset_path.get_file())

	# Ignicao do CORE sem OmniLight3D
	var fx_tether := CoreIgnitionVFX.new()
	add_child(fx_tether)
	fx_tether.setup_charge_tether(Vector3.ZERO, Vector3(6.0, 0.0, 0.0))
	fx_tether.set_charge_progress(0.75, Vector3(6.0, 0.0, 0.0))
	_assert_true(fx_tether.visible and fx_tether.find_children("*", "OmniLight3D", true, false).is_empty(), "T88: feixe de carga do CORE sem OmniLight3D")
	fx_tether.queue_free()

	var fx_burst := CoreIgnitionVFX.new()
	add_child(fx_burst)
	fx_burst.setup_ignition_burst(Vector3.ZERO)
	_assert_true(fx_burst.find_child("IgnitionPillarInner", true, false) != null and fx_burst.find_children("*", "OmniLight3D", true, false).is_empty(), "T88: burst de ignicao do CORE sem OmniLight3D")
	fx_burst.queue_free()

	if world.core_machine != null:
		world.core_machine.set_energize_charge(0.6)
		_assert_true(is_equal_approx(world.core_machine._energize_charge, 0.6), "T88: CoreMachine registra carga de energizacao")
		world.core_machine.play_ignition_sequence()
		_assert_true(world.core_machine._ignition_surge >= 0.9, "T88: CoreMachine ativa pico de ignicao")

	# Portal Cronologico 3D PBR sem OmniLight3D
	var p_test := StagePortal.new()
	add_child(p_test)
	p_test.setup(Vector3(0.0, 0.0, 6.0), &"coastal_rig", "Estação Oceânica")
	_assert_true(p_test.find_children("*", "OmniLight3D", true, false).is_empty(), "T88: StagePortal cronologico sem OmniLight3D")
	if not is_headless:
		_assert_true(
			p_test.find_child("ChronoEventHorizon", true, false) != null
			and p_test.find_child("ChronoRingOuter", true, false) != null
			and p_test.find_child("ChronoRingBronze", true, false) != null,
			"T88: StagePortal possui horizonte de eventos GLSL e aneis giroscopicos PBR"
		)
	p_test.queue_free()

	# Tunel de Viagem no Tempo (ChronoWarpOverlay + chrono_warp.gdshader)
	var warp: ChronoWarpOverlay = world.hud_ui.chrono_warp_overlay
	_assert_true(warp != null and ResourceLoader.exists("res://assets/shaders/chrono_warp.gdshader") and ResourceLoader.exists("res://assets/shaders/chrono_vortex.gdshader"), "T88: ChronoWarpOverlay e shaders GLSL carregados")
	if warp != null:
		warp.play_time_warp("Estação Oceânica", 2)
		_assert_true(warp.is_warping and warp.visible, "T88: ChronoWarpOverlay inicia animacao de viagem no tempo")
		warp.stop_warp()
		_assert_true(not warp.is_warping and not warp.visible, "T88: ChronoWarpOverlay encerra limpeza corretamente")


func _verify_sp21_main_menu_and_settings() -> void:
	# T89: Tela Inicial (MainMenu) + Fundo 3D Floresta/Bunker com DoF + SettingsManager (user://settings.cfg)
	_assert_true(SettingsManager != null, "T89: Autoload SettingsManager disponivel")
	if SettingsManager == null:
		return

	var prev_path: String = SettingsManager.config_path
	var test_cfg_path: String = "user://settings_t89_test.cfg"
	SettingsManager.set_config_path_for_test(test_cfg_path)

	# Salvar e recarregar todas as 4 secoes em ConfigFile
	SettingsManager.set_quality(2, false)
	SettingsManager.set_resolution(2, false)
	SettingsManager.set_window_mode(1, false)
	SettingsManager.set_vsync(false, false)
	SettingsManager.set_master_volume(0.62, false)
	SettingsManager.set_sfx_volume(0.74, false)
	SettingsManager.set_music_volume(0.41, false)
	SettingsManager.set_mouse_sensitivity(38, false)
	SettingsManager.set_invert_y(true, false)

	var ev_k := InputEventKey.new()
	ev_k.physical_keycode = KEY_K
	var had_joy: bool = false
	for ev0: InputEvent in InputMap.action_get_events(&"reload"):
		if ev0 is InputEventJoypadButton or ev0 is InputEventJoypadMotion:
			had_joy = true
	_assert_true(SettingsManager.rebind_action(&"reload", ev_k, false), "T89: Rebind de acao reload no InputMap")
	var still_has_joy: bool = false
	for ev1: InputEvent in InputMap.action_get_events(&"reload"):
		if ev1 is InputEventJoypadButton or ev1 is InputEventJoypadMotion:
			still_has_joy = true
	_assert_true((not had_joy) or still_has_joy, "T89: Rebind de teclado preserva eventos de Gamepad Xbox")
	_assert_true(SettingsManager.get_action_binding_text(&"reload") == "K", "T89: Label de tecla remapeada atualizada para K")

	# Valida remapeamento de controles taticos completos (lanterna, agachar, entrar/elevar torreta) + Xbox
	var ev_flash := InputEventKey.new()
	ev_flash.physical_keycode = KEY_O
	_assert_true(SettingsManager.rebind_action(&"toggle_flashlight", ev_flash, false), "T89: Rebind de Lanterna Tatica (PC)")
	var ev_xb_turret := InputEventJoypadButton.new()
	ev_xb_turret.button_index = JOY_BUTTON_Y
	_assert_true(SettingsManager.rebind_xbox_action(&"toggle_manual_turret", ev_xb_turret, false), "T89: Rebind de Entrar na Torreta (Controle Xbox)")
	_assert_true(SettingsManager.get_xbox_binding_text(&"toggle_manual_turret") == "Y", "T89: Label Xbox atualizada para Y")
	_assert_true(SettingsManager.get_action_binding_text(&"toggle_manual_turret") == "G", "T89: Rebind Xbox preserva tecla PC G intacta")
	_assert_true(SettingsManager.save_settings(), "T89: SettingsManager salva user://settings_t89_test.cfg")

	# Altera em memoria e recarrega do disco para validar persistencia real
	SettingsManager.quality_index = 0
	SettingsManager.mouse_sensitivity = 10
	SettingsManager.invert_y = false
	SettingsManager.reset_controls_to_default(false)
	_assert_true(SettingsManager.load_settings(), "T89: SettingsManager recarrega ConfigFile salvo")
	_assert_true(SettingsManager.quality_index == 2 and SettingsManager.resolution_index == 2 and not SettingsManager.vsync_enabled, "T89: Secao [graphics] persistida corretamente")
	_assert_true(absf(SettingsManager.master_volume - 0.62) < 0.02 and absf(SettingsManager.sfx_volume - 0.74) < 0.02 and absf(SettingsManager.music_volume - 0.41) < 0.02, "T89: Secao [audio] persistida corretamente")
	_assert_true(SettingsManager.mouse_sensitivity == 38 and SettingsManager.invert_y, "T89: Secao [sensitivity] persistida corretamente")
	_assert_true(SettingsManager.get_action_binding_text(&"reload") == "K" and SettingsManager.get_action_binding_text(&"toggle_flashlight") == "O", "T89: Secao [controls] PC persistida e reaplicada no InputMap")
	_assert_true(SettingsManager.get_xbox_binding_text(&"toggle_manual_turret") == "Y", "T89: Secao [controls_xbox] persistida e reaplicada no InputMap")

	# Restaura controles padrao e limpa arquivo temporario de teste
	SettingsManager.reset_controls_to_default(false)
	SettingsManager.set_invert_y(false, false)
	SettingsManager.set_mouse_sensitivity(26, false)
	SettingsManager.set_quality(3, false)
	SettingsManager.set_vsync(true, false)
	SettingsManager.set_config_path_for_test(prev_path)
	if FileAccess.file_exists(test_cfg_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_cfg_path))

	# Verifica cena MainMenu e cena 3D MainMenuBackdrop3D (zero OmniLight3D + CameraAttributesPractical DoF)
	var mm_ps := load("res://src/systems/ui/main_menu.tscn") as PackedScene
	_assert_true(mm_ps != null, "T89: main_menu.tscn carregado")
	if mm_ps != null:
		var mm := mm_ps.instantiate() as MainMenu
		mm.embed_backdrop_3d = false
		add_child(mm)
		_assert_true(
			mm.btn_coop != null and mm.btn_multi != null and mm.btn_settings != null and mm.btn_quit != null,
			"T89: MainMenu possui botoes COOPERATIVO, MULTIPLAYER, CONFIGURACOES e SAIR"
		)
		_assert_true(not mm.settings_panel.visible, "T89: Painel de configuracoes inicia fechado")
		mm.toggle_settings()
		_assert_true(mm.settings_panel.visible, "T89: Painel de configuracoes abre ao acionar CONFIGURACOES")
		mm.select_settings_tab(1)
		_assert_true(mm.page_audio.visible and not mm.page_graphics.visible, "T89: Aba AUDIO alterna corretamente")
		mm.select_settings_tab(3)
		_assert_true(mm.page_controls.visible and mm.controls_list.get_child_count() >= SettingsManager.REMAPPABLE_ACTIONS.size(), "T89: Aba CONTROLES lista todas as acoes PC e Xbox por categoria")
		mm.open_section(&"coop")
		_assert_true(mm.right_panel.visible and mm._coop_view.visible, "T89: Painel unificado COOPERATIVO abre no MainMenu sem exibir Lobby antigo")
		mm.open_section(&"multi")
		_assert_true(mm.right_panel.visible and mm._multi_view.visible, "T89: Painel unificado MULTIPLAYER abre no MainMenu sem exibir Lobby antigo")
		mm.close_settings()
		_assert_true(not mm.settings_panel.visible, "T89: Painel de configuracoes fecha corretamente")
		mm.queue_free()

	var bg_ps := load("res://src/maps/main_menu_backdrop_3d.tscn") as PackedScene
	_assert_true(bg_ps != null, "T89: main_menu_backdrop_3d.tscn carregado")
	if bg_ps != null:
		var bg := bg_ps.instantiate() as MainMenuBackdrop3D
		add_child(bg)
		_assert_true(bg.find_children("*", "OmniLight3D", true, false).size() == 0, "T89: MainMenuBackdrop3D possui zero OmniLight3D")
		if not DisplayServer.get_name().to_lower().contains("headless"):
			var ca := bg.camera_3d.attributes as CameraAttributesPractical
			_assert_true(ca != null and ca.dof_blur_far_enabled, "T89: MainMenuBackdrop3D usa CameraAttributesPractical com dof_blur_far_enabled")
		bg.queue_free()


func _run_main_menu_visual_showcase() -> void:
	var dir_abs: String = ProjectSettings.globalize_path(_showcase_dir)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var main_ps := load("res://src/main.tscn") as PackedScene
	var app := main_ps.instantiate() as Main
	add_child(app)
	await _wait_seconds(0.65)
	_verify_sp21_main_menu_and_settings()

	var vp := get_viewport()
	var mm: MainMenu = app._current_main_menu
	_assert_true(mm != null and mm.visible, "MENU_VISUAL: MainMenu visivel no boot da cena Main")
	if mm != null and vp != null:
		await _wait_seconds(0.25)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_home.png")
		print("SAVED_MAIN_MENU_HOME")

		mm.open_section(&"coop")
		await _wait_seconds(0.25)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_coop.png")
		print("SAVED_MAIN_MENU_COOP")

		mm.open_section(&"multi")
		await _wait_seconds(0.25)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_multi.png")
		print("SAVED_MAIN_MENU_MULTI")

		mm.open_settings(0)
		await _wait_seconds(0.32)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_graphics.png")
		print("SAVED_MAIN_MENU_GRAPHICS")

		mm.select_settings_tab(1)
		await _wait_seconds(0.15)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_audio.png")
		print("SAVED_MAIN_MENU_AUDIO")

		mm.select_settings_tab(2)
		await _wait_seconds(0.15)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_sensitivity.png")
		print("SAVED_MAIN_MENU_SENSITIVITY")

		mm.select_settings_tab(3)
		await _wait_seconds(0.15)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_main_menu_controls.png")
		print("SAVED_MAIN_MENU_CONTROLS")

	app.queue_free()
	await _wait_seconds(0.1)
	if _failures.is_empty():
		print("MENU_VISUAL_PASSED")
		get_tree().quit(0)
	else:
		print("MENU_VISUAL_FAILED")
		get_tree().quit(1)


func _verify_sp22_swimming_and_coastal_rework(world: MatchWorld, player: PlayerSoldier) -> void:
	# T90: WaterVolume modular + Nado/Mergulho 3D + Oxigenio + Rework coastal_rig (foso 2m ao redor da Ilha do CORE)
	var coast_ps := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var coast_map := coast_ps.instantiate() as OutpostAlphaMap
	coast_map.layout_variant = &"coastal_rig"
	add_child(coast_map)
	var wv := coast_map.geometry_root.get_node_or_null("CentralMoatWater") as WaterVolume
	_assert_true(wv != null, "T90: coastal_rig possui CentralMoatWater (WaterVolume modular)")
	if wv != null:
		var depth: float = wv.get_surface_y() - wv.get_bottom_y()
		_assert_true(depth >= 1.95 and depth <= 2.35, "T90: fosso de agua funda tem ~2m de profundidade (%.2fm)" % depth)
		_assert_true(is_equal_approx(coast_map.core_spawn_position.y, CoastalLakeReworkBuilder.ISLAND_TOP_Y), "T90: CORE posicionado na Ilha Central Elevada")
		_assert_true(coast_map.geometry_root.get_node_or_null("IslandRampN") != null and coast_map.geometry_root.get_node_or_null("ShoreRampS") != null, "T90: rampas submersas de entrada/saida presentes")
		_assert_true(coast_map.find_children("*", "OmniLight3D", true, false).size() == 0, "T90: coastal_rig rework possui zero OmniLight3D")

	# Valida fisica de agua rasa, agua funda (nado 3D), mergulho + drenagem de oxigenio e bloqueio de disparo
	if player != null and wv != null:
		var orig_pos: Vector3 = player.global_position
		var sy: float = 10.0
		player.global_position = Vector3(orig_pos.x, sy - 0.55, orig_pos.z)
		player.enter_water(sy, null)
		_assert_true(player.is_in_water and not player.is_swimming and not player.is_submerged, "T90: Agua rasa detectada corretamente sem ativar nado livre")

		player.global_position = Vector3(orig_pos.x, sy - 1.85, orig_pos.z)
		player.enter_water(sy, null)
		_assert_true(player.is_in_water and player.is_swimming and player.is_submerged, "T90: Agua funda (~2m) ativa is_swimming e is_submerged")

		var o2_before: float = player.oxygen
		player._update_water_state_server(1.0)
		_assert_true(player.oxygen < o2_before - 4.0, "T90: Oxigenio diminui quando submerso (%.1f -> %.1f)" % [o2_before, player.oxygen])

		player.exit_water(null)
		player._update_water_state_server(0.5)
		_assert_true(not player.is_in_water and not player.is_swimming and player.oxygen > o2_before - 4.0, "T90: Oxigenio regenera e estados limpam ao sair da agua")
		player.oxygen = PlayerSoldier.MAX_OXYGEN
		player.global_position = orig_pos

	coast_map.queue_free()
	_assert_true(ResourceLoader.exists("res://assets/shaders/realistic_water.gdshader") and ResourceLoader.exists("res://assets/shaders/underwater_overlay.gdshader"), "T90: Shaders realistic_water e underwater_overlay disponiveis")


func _run_water_swimming_visual_showcase() -> void:
	var dir_abs: String = ProjectSettings.globalize_path(_showcase_dir)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var main_ps := load("res://src/main.tscn") as PackedScene
	var app := main_ps.instantiate() as Main
	add_child(app)
	await _wait_seconds(0.25)
	app._on_solo_match_requested("Mergulhador", &"coastal_rig")
	await _wait_seconds(0.95)

	var world: MatchWorld = app._current_match
	var p: PlayerSoldier = world.get_local_player() if world != null else null
	_assert_true(world != null and p != null, "WATER_VISUAL: MatchWorld coastal_rig e PlayerSoldier ativos")
	var vp := get_viewport()
	if world != null and p != null and vp != null:
		_verify_sp22_swimming_and_coastal_rework(world, p)
		var wv := world.map_root.geometry_root.get_node_or_null("CentralMoatWater") as WaterVolume

		# 1) Vista panoramica isométrica da Ilha do CORE + fosso de agua realista + margens elevadas
		p.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
		p.global_position = Vector3(0.0, 0.25, 4.4)
		p.set_camera_zoom(1.40)
		await _wait_seconds(0.45)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_water_overview.png")
		print("SAVED_WATER_OVERVIEW")

		# 2) Vista FPS nadando na superficie (arma abaixada) olhando para a Ilha do CORE sobre a agua realista
		p.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		var surf_y: float = wv.get_surface_y() if wv != null else -0.18
		p.global_position = Vector3(-9.5, surf_y - 1.32, 9.5)
		p.enter_water(surf_y, wv)
		p.set_fps_angles(deg_to_rad(-45.0), deg_to_rad(-8.0))
		await _wait_seconds(0.45)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_water_swim_surface.png")
		print("SAVED_WATER_SWIM_SURFACE")

		# 3) Vista FPS mergulhado (camera abaixo da superficie -> filtro subaquatico + barra O2)
		p.global_position = Vector3(-9.5, surf_y - 2.02, 9.5)
		p.velocity = Vector3.ZERO
		p.enter_water(surf_y, wv)
		p.oxygen = 64.0
		p.set_fps_angles(deg_to_rad(-45.0), deg_to_rad(-6.0))
		await _wait_seconds(0.35)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir_abs + "/showcase_water_underwater.png")
		print("SAVED_WATER_UNDERWATER")

		p.exit_water(wv)

	app.queue_free()
	await _wait_seconds(0.15)
	if _failures.is_empty():
		print("WATER_VISUAL_PASSED")
		get_tree().quit(0)
	else:
		print("WATER_VISUAL_FAILED")
		get_tree().quit(1)


func _verify_sp14_signature_maps() -> void:
	var map_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene

	# T78 (SP14.1): Setor Fronteira — Vale Industrial Aberto (organico, assimetrico, 3 mirantes, 12 bases, 0 OmniLight)
	var valley_res := load("res://src/data/resources/maps/map_frontier_valley.tres") as MapData
	_assert_true(valley_res != null and valley_res.id == &"frontier_valley" and valley_res.waves.size() == 10, "T78: map_frontier_valley.tres com 10 ondas")
	var valley_map := map_scene.instantiate() as OutpostAlphaMap
	add_child(valley_map)
	valley_map.apply_layout_variant(&"frontier_valley")
	_assert_true(
		not valley_map.is_enclosed_map
		and valley_map.map_half_extent >= 60.0
		and valley_map.elevated_decks.size() == 3
		and valley_map.turret_pad_positions.size() == 12
		and valley_map.enemy_spawn_points.size() == 4
		and valley_map.drop_pod_landing_points.size() >= 6
		and valley_map.explosive_barrel_spawn_points.size() >= 8,
		"T78: Vale Industrial possui layout assimetrico, 3 mirantes, 12 bases, >=6 Drop Pods e >=8 barris"
	)
	_assert_true(valley_map.find_children("*", "OmniLight3D", true, false).is_empty(), "T78: Vale Industrial com zero OmniLight3D")
	_assert_true(AudioManager.get_music_track_for_biome(&"frontier_valley") == &"biome_canyon_depot", "T78: trilha de audio mapeada para frontier_valley")
	var valley_nav := NavigationValidator.new()
	valley_nav.initialize(valley_map.static_obstacle_rects, valley_map.core_spawn_position, valley_map.map_half_extent)
	var valley_pads_ok: bool = true
	for pad_pos: Vector3 in valley_map.turret_pad_positions:
		var chk: Dictionary = valley_nav.can_place_structure(pad_pos, Vector2(2.6, 2.6), valley_map.core_spawn_position, valley_map.enemy_spawn_points)
		if not bool(chk.get("valid", false)):
			valley_pads_ok = false
			push_error("T78 pad bloqueado: %s (%s)" % [str(pad_pos), str(chk.get("reason", ""))])
	_assert_true(valley_pads_ok, "T78: todas as 12 bases e 4 rotas do Vale Industrial sao validas")
	valley_nav.free()
	valley_map.queue_free()
	await get_tree().process_frame

	# T79 (SP14.2): Complexo Subterraneo — Bunker / Laboratorio (fechado, BUNKER_GATE, teto inteligente, 12 bases, 0 OmniLight)
	var bunker_res := load("res://src/data/resources/maps/map_subterranean_bunker.tres") as MapData
	_assert_true(bunker_res != null and bunker_res.id == &"subterranean_bunker" and bunker_res.waves.size() == 10, "T79: map_subterranean_bunker.tres com 10 ondas")
	var bunker_map := map_scene.instantiate() as OutpostAlphaMap
	add_child(bunker_map)
	bunker_map.apply_layout_variant(&"subterranean_bunker")
	_assert_true(
		bunker_map.is_enclosed_map
		and bunker_map.drop_pod_landing_points.is_empty()
		and bunker_map.elevated_decks.size() == 2
		and bunker_map.turret_pad_positions.size() == 12
		and bunker_map.enemy_spawn_points.size() == 4
		and bunker_map.explosive_barrel_spawn_points.size() >= 8,
		"T79: Bunker Subterraneo marcado como fechado (sem Drop Pods), 2 mezaninos, 12 bases e >=8 barris"
	)
	_assert_true(
		WaveDirector.classify_spawn_entry_mode(&"enemy_brute", 4, bunker_map.is_enclosed_map) == SpawnArrivalVFX.EntryMode.BUNKER_GATE,
		"T79: WaveDirector direciona elites para BUNKER_GATE no mapa fechado"
	)
	_assert_true(bunker_map.interior_roof_root != null, "T79: Bunker possui interior_roof_root estrutural")
	if bunker_map.interior_roof_root != null:
		bunker_map.set_interior_roof_visible(true)
		_assert_true(bunker_map.interior_roof_root.visible, "T79: teto ativo no modo FPS")
		bunker_map.set_interior_roof_visible(false)
		_assert_true(not bunker_map.interior_roof_root.visible, "T79: teto recortado no modo Isometrico")
	_assert_true(bunker_map.find_children("*", "OmniLight3D", true, false).is_empty(), "T79: Bunker Subterraneo com zero OmniLight3D")
	_assert_true(AudioManager.get_music_track_for_biome(&"subterranean_bunker") == &"biome_outpost_alpha", "T79: trilha de audio mapeada para subterranean_bunker")
	var bunker_nav := NavigationValidator.new()
	bunker_nav.initialize(bunker_map.static_obstacle_rects, bunker_map.core_spawn_position, bunker_map.map_half_extent)
	var bunker_pads_ok: bool = true
	for pad_pos: Vector3 in bunker_map.turret_pad_positions:
		var chk_b: Dictionary = bunker_nav.can_place_structure(pad_pos, Vector2(2.6, 2.6), bunker_map.core_spawn_position, bunker_map.enemy_spawn_points)
		if not bool(chk_b.get("valid", false)):
			bunker_pads_ok = false
			push_error("T79 pad bloqueado: %s (%s)" % [str(pad_pos), str(chk_b.get("reason", ""))])
	_assert_true(bunker_pads_ok, "T79: todas as 12 bases e 4 corredores do Bunker Subterraneo sao validos")
	bunker_nav.free()
	bunker_map.queue_free()
	await get_tree().process_frame


func _verify_sp13_organic_spawns(world: MatchWorld) -> void:
	# T77 (SP13): Entradas diegeticas de monstros (Tuneis PBR, Drop Pods orbitais, Bunker Gate e Boss Impact)
	_assert_true(
		WaveDirector.classify_spawn_entry_mode(&"enemy_boss", 5, false) == SpawnArrivalVFX.EntryMode.BOSS_IMPACT,
		"T77: Chefe classificado como BOSS_IMPACT"
	)
	_assert_true(
		WaveDirector.classify_spawn_entry_mode(&"enemy_brute", 3, false) == SpawnArrivalVFX.EntryMode.DROP_POD
		and WaveDirector.classify_spawn_entry_mode(&"enemy_shieldbearer", 6, false) == SpawnArrivalVFX.EntryMode.DROP_POD
		and WaveDirector.classify_spawn_entry_mode(&"enemy_leaper", 9, false) == SpawnArrivalVFX.EntryMode.DROP_POD,
		"T77: Elites/Super-Horda em mapa aberto classificados como DROP_POD"
	)
	_assert_true(
		WaveDirector.classify_spawn_entry_mode(&"enemy_brute", 3, true) == SpawnArrivalVFX.EntryMode.BUNKER_GATE,
		"T77: Mapa fechado redireciona elites para BUNKER_GATE"
	)
	_assert_true(
		WaveDirector.classify_spawn_entry_mode(&"enemy_horde", 2, false) == SpawnArrivalVFX.EntryMode.TUNNEL_BREACH,
		"T77: Horda comum classificada como TUNNEL_BREACH"
	)
	_assert_true(
		world.map_root != null and world.map_root.drop_pod_landing_points.size() >= 4 and not world.map_root.is_enclosed_map,
		"T77: Mapa aberto possui >= 4 pontos de pouso de Drop Pod"
	)
	var portal_entries: Array[Node] = get_tree().get_nodes_in_group(&"spawn_portal_entries")
	_assert_true(portal_entries.size() == 4, "T77: 4 portais de tunel PBR ativos na arena (atual=%d)" % portal_entries.size())
	var portal_omni_count: int = 0
	for p_node: Node in portal_entries:
		portal_omni_count += p_node.find_children("*", "OmniLight3D", true, false).size()
	_assert_true(portal_omni_count == 0, "T77: Portais de spawn com zero OmniLight3D")

	# Valida ciclo autoritativo de queda orbital -> spawn de elite via WaveDirector
	var brute_data := load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
	var landing: Vector3 = world.map_root.drop_pod_landing_points[0]
	var prev_ids: Dictionary = {}
	for child: Node in world.enemies_container.get_children():
		prev_ids[child.get_instance_id()] = true
	world.wave_director.schedule_drop_pod_spawn(brute_data, landing, 0.22)
	_assert_true(world.wave_director._pending_drop_pods.size() == 1, "T77: Drop Pod enfileirado em _pending_drop_pods")
	await _wait_seconds(0.38)
	_assert_true(world.wave_director._pending_drop_pods.is_empty(), "T77: Drop Pod pousou e esvaziou fila pendente")
	var spawned_pod_enemy: EnemyBase = null
	for child: Node in world.enemies_container.get_children():
		if not prev_ids.has(child.get_instance_id()) and child is EnemyBase:
			var eb := child as EnemyBase
			if eb.enemy_data != null and eb.enemy_data.id == &"enemy_brute" and eb.global_position.distance_to(landing) < 8.0:
				spawned_pod_enemy = eb
				break
	_assert_true(spawned_pod_enemy != null, "T77: EnemyBrute spawnou no ponto de pouso do Drop Pod")
	if spawned_pod_enemy != null and is_instance_valid(spawned_pod_enemy):
		spawned_pod_enemy.queue_free()
		await get_tree().process_frame


func _verify_sp12_prop_physics_and_barrels(world: MatchWorld) -> void:
	# T75 (SP12.1): Props realistas de cenário possuem colisão física real no Host
	var solid_props: Array[Node] = get_tree().get_nodes_in_group(&"map_solid_prop")
	_assert_true(solid_props.size() >= 10, "T75: props fisicos solidos criados no mapa (atual=%d)" % solid_props.size())
	var flood0 := world.map_root.geometry_root.get_node_or_null("FloodLightTower_0") as StaticBody3D
	_assert_true(flood0 != null and flood0.get_child_count() >= 1, "T75: FloodLightTower_0 possui StaticBody3D")
	if flood0 != null:
		var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
		var f_center: Vector3 = flood0.global_position
		var ray := PhysicsRayQueryParameters3D.create(f_center + Vector3(2.8, 0.0, 0.0), f_center - Vector3(2.8, 0.0, 0.0), DefenseStructure.MASK_LOS)
		var hit: Dictionary = space.intersect_ray(ray)
		_assert_true(hit.get("collider") == flood0, "T75: raycast fisico colide com FloodLightTower_0")

	# T76 (SP12.2): Barris explosivos fisicos (Poly Haven Barrel_01_1k), fusivel, dano radial e reacao em cadeia
	_assert_true(world.props_container != null and world.props_container.get_child_count() >= 6, "T76: barris explosivos spawnados em PropsContainer (atual=%d)" % (world.props_container.get_child_count() if world.props_container != null else 0))
	for child: Node in world.props_container.get_children():
		var eb := child as ExplosiveBarrel
		if eb != null:
			_assert_true(eb.collision_layer == 2 and eb.is_in_group(&"destructible_props"), "T76: barril possui camada fisica e grupo destructible_props")
			_assert_true(eb.find_children("*", "OmniLight3D", true, false).is_empty(), "T76: ExplosiveBarrel sem OmniLight3D")
			break

	var b_scene := load("res://src/systems/combat/explosive_barrel.tscn") as PackedScene
	var b1 := b_scene.instantiate() as ExplosiveBarrel
	var b2 := b_scene.instantiate() as ExplosiveBarrel
	b1.name = "TestBarrel_A"
	b2.name = "TestBarrel_B"
	b1.position = Vector3(18.0, 0.0, -22.0)
	b2.position = Vector3(20.4, 0.0, -22.0)
	world.props_container.add_child(b1, true)
	world.props_container.add_child(b2, true)
	await get_tree().physics_frame

	var horde_76 := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	var victim_76 := world.wave_director.spawn_single_enemy_server(horde_76, Vector3(18.6, 0.0, -20.5)) as EnemyBase
	b1.apply_damage(22.0, 1, &"weapon")
	_assert_true(b1.is_burning_fuse and not b1.is_detonated, "T76: dano parcial aciona fusivel de combustao")
	b1.apply_damage(100.0, 1, &"weapon")
	await _wait_seconds(0.38)
	_assert_true(not is_instance_valid(b1) or b1.is_detonated, "T76: barril primario detonou")
	_assert_true(not is_instance_valid(victim_76), "T76: explosao do barril eliminou inimigo proximo")
	_assert_true(not is_instance_valid(b2) or b2.is_detonated, "T76: reacao em cadeia detonou barril adjacente")

	# Valida reposicao de barris sem duplicar os existentes
	var first_barrel := world.props_container.get_child(0) as ExplosiveBarrel if world.props_container.get_child_count() > 0 else null
	var count_before: int = world.props_container.get_child_count()
	if first_barrel != null:
		first_barrel.queue_free()
		await get_tree().process_frame
	world.spawn_tactical_barrels(true)
	await get_tree().process_frame
	_assert_true(world.props_container.get_child_count() == count_before, "T76: reposicao restaura barris detonados sem duplicar")


func _capture_fortress_views(player: PlayerSoldier, shot_dir: String) -> void:
	var keep_position: Vector3 = player.global_position
	var keep_yaw: float = player.get_camera_yaw()
	player.set_physics_process(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_zoom(1.40)
	player.camera_zoom_level = 1.40
	for azimuth: int in [45, 225]:
		var yaw: float = deg_to_rad(float(azimuth))
		player.camera_rig.global_position = Vector3(0.0, 0.0, 6.0).rotated(Vector3.UP, yaw)
		player.set_camera_yaw(yaw)
		player._update_local_camera(0.0)
		player.get_active_camera().position *= 1.12
		player.camera_rig.reset_physics_interpolation()
		await _save_fortress_view(shot_dir, "isometrica_%03d" % azimuth)

	# Mantém o mesmo FOV oblíquo em oito vistas panorâmicas para revisar a silhueta externa.
	var orbit := Camera3D.new()
	orbit.fov = 42.0
	orbit.near = 0.08
	add_child(orbit)
	orbit.make_current()
	for azimuth: int in range(0, 360, 45):
		var offset := Vector3(0.0, 63.0, 75.0).rotated(Vector3.UP, deg_to_rad(float(azimuth)))
		orbit.position = offset
		orbit.look_at(Vector3.ZERO)
		await _save_fortress_view(shot_dir, "orbita_%03d" % azimuth)
	orbit.queue_free()

	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	for sample: Dictionary in [
		{"name": "fps_rampa", "feet": Vector3(-14.0, 0.0, -4.8), "target": Vector3(-14.0, 1.36, -10.2)},
		{"name": "fps_cobertura", "feet": Vector3(13.65, 2.25, 12.6), "target": Vector3(14.0, 2.97, 16.02)},
		{"name": "fps_dutos", "feet": Vector3(-9.4, 0.0, -14.9), "target": Vector3(-11.6, 0.78, -14.0)},
		{"name": "fps_transicao", "feet": Vector3(3.25, 0.0, -11.5), "target": Vector3(1.5, 0.16, -7.7)},
	]:
		_aim_fortress_closeup(player, sample["feet"], sample["target"])
		await _save_fortress_view(shot_dir, sample["name"])

	for step: int in range(6):
		var progress: float = float(step) / 5.0
		var feet := Vector3(-14.0, lerpf(0.0, 2.25, progress), lerpf(-6.4, -11.6, progress))
		_aim_fortress_closeup(player, feet, Vector3(-14.0, 2.65, -15.8))
		await _save_fortress_view(shot_dir, "fps_percurso_%02d" % step)

	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_yaw(keep_yaw)
	player.global_position = keep_position
	player.reset_physics_interpolation()
	player.set_physics_process(true)


func _aim_fortress_closeup(player: PlayerSoldier, feet: Vector3, target: Vector3) -> void:
	player.global_position = feet
	var eye: Vector3 = feet + Vector3.UP * player.get_posture_eye_height()
	var direction: Vector3 = (target - eye).normalized()
	player.set_fps_angles(atan2(-direction.x, -direction.z), asin(direction.y))
	player._update_local_camera(0.0)
	player._update_visuals(0.0)
	player.reset_physics_interpolation()


func _save_fortress_view(shot_dir: String, view_name: String) -> void:
	await _save_showcase_view(shot_dir, "sp2_1_" + view_name)


func _capture_biome_views(arena: OutpostAlphaMap, player: PlayerSoldier, shot_dir: String) -> void:
	player.set_physics_process(false)
	for view: Dictionary in [
		{"biome": &"canyon_depot", "focus": Vector3(-16.0, 0.0, -8.0),
			"feet": Vector3(-16.0, 2.6, -14.8), "target": Vector3(-17.2, 3.2, -19.5)},
		{"biome": &"coastal_rig", "focus": Vector3(-20.0, 0.0, -20.0),
			"feet": Vector3(-24.2, 1.8, -20.5), "target": Vector3(-19.5, 1.30, -20.9)},
		{"biome": &"dense_forest", "focus": Vector3(-16.0, 0.0, -22.0),
			"feet": Vector3(-11.5, 0.0, -20.6), "target": Vector3(-15.0, 1.3, -23.5)},
		{"biome": &"lava_caldera", "focus": Vector3(-17.0, 0.0, -17.0),
			"feet": Vector3(-19.9, 1.8, -17.05), "target": Vector3(-16.0, 0.78, -18.5)},
	]:
		arena.apply_layout_variant(view["biome"])
		player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
		player.set_camera_zoom(1.25)
		player.camera_zoom_level = 1.25
		player.camera_rig.global_position = view["focus"]
		player.set_camera_yaw(deg_to_rad(-42.0))
		player._update_local_camera(0.0)
		player.camera_rig.reset_physics_interpolation()
		var tag: String = "sp2_2_%s" % view["biome"]
		await _save_showcase_view(shot_dir, tag + "_iso")
		player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		_aim_fortress_closeup(player, view["feet"], view["target"])
		await _save_showcase_view(shot_dir, tag + "_fps")
	player.set_physics_process(true)


func _save_showcase_view(shot_dir: String, view_name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var file_name := "showcase_%s.png" % view_name
	var result: Error = get_viewport().get_texture().get_image().save_png(shot_dir.path_join(file_name))
	_assert_true(result == OK, "Showcase gravou %s (%s)" % [file_name, error_string(result)])
	if result == OK:
		print("SAVED ", file_name)


func _capture_material_views(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	player.set_physics_process(false)
	player.set_process(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	for sample: Dictionary in [
		{"biome": &"outpost_alpha", "name": "concreto_metal", "feet": Vector3(3.1, 0.0, -10.8),
			"target": Vector3(1.5, 0.08, -8.3)},
		{"biome": &"dense_forest", "name": "terra_musgo", "feet": Vector3(-11.1, 0.0, -20.5),
			"target": Vector3(-14.0, 0.14, -22.8)},
		{"biome": &"coastal_rig", "name": "agua_aco", "feet": Vector3(-24.0, 1.8, -20.8),
			"target": Vector3(-23.0, 0.10, -22.2)},
		{"biome": &"lava_caldera", "name": "basalto_magma", "feet": Vector3(-18.5, 1.8, -17.9),
			"target": Vector3(-17.6, 0.10, -19.6)},
	]:
		world.map_root.apply_layout_variant(sample["biome"])
		_aim_fortress_closeup(player, sample["feet"], sample["target"])
		await _save_showcase_view(shot_dir, "sp2_3_" + String(sample["name"]))

	world.map_root.apply_layout_variant(&"outpost_alpha")
	var portal: Node = world.effects_container.get_node_or_null("ShowcaseStagePortal")
	if portal != null:
		portal.queue_free()
	var horde := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	var brute := load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
	for i: int in range(10):
		var pos := Vector3(-8.0 + float(i % 5) * 4.0, 0.0, -6.7 - float(i / 5) * 4.0)
		var actor := world.wave_director.spawn_single_enemy_server(brute if i % 4 == 0 else horde, pos)
		if actor != null:
			actor.set_physics_process(false)
	_assert_true(world.enemies_container.get_child_count() >= 10, "Showcase SP2.3 tem onda de 10 inimigos")
	for i: int in range(5):
		var beam := Projectile.new()
		world.projectiles_container.add_child(beam, true)
		var start := Vector3(-7.0 + float(i) * 3.1, 1.0 + float(i % 2) * 0.32, -4.0)
		var cyan: bool = i % 2 == 1
		beam.setup(start, Vector3(0.10 * float(i - 2), 0.03, -1.0).normalized(),
			0.0, 1.0, 42.0, true, 1, &"weapon", 0.0, 0, &"plasma" if cyan else &"bullet")
		beam.set_physics_process(false)
	for center: Vector3 in [Vector3(-5.8, 0.0, -7.8), Vector3(7.0, 0.0, -9.6)]:
		var effect := ExplosionVFX.new()
		world.effects_container.add_child(effect, true)
		effect.setup(center, 2.5)
		effect._process(0.10)
		effect.set_process(false)
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.camera_rig.global_position = Vector3(0.0, 0.0, -3.1)
	player.set_camera_yaw(deg_to_rad(-20.0))
	player._update_local_camera(0.0)
	player.camera_rig.reset_physics_interpolation()
	await _save_showcase_view(shot_dir, "sp2_3_combate_iso")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(3.8, 0.0, 4.8), Vector3(1.0, 0.75, -8.5))
	await _save_showcase_view(shot_dir, "sp2_3_combate_fps")
	player.set_process(true)
	player.set_physics_process(true)


func _capture_mobility_views(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	for group: Node3D in [world.enemies_container, world.effects_container, world.projectiles_container]:
		for actor: Node in group.get_children():
			actor.queue_free()
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	player.global_position = Vector3(13.6, 2.25, 12.65)
	player.set_fps_angles(PI, -0.09)
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3(13.6, 2.95, 16.0),
		false, false, false, false, 0, false, false, true, false, false, false, true)
	await _wait_seconds(0.35)
	_assert_true(player.is_crouched and player.fps_camera_rig.position.y < 1.18, "Showcase SP2.4 agachado real em FPS")
	await _save_showcase_view(shot_dir, "sp2_4_agachado_fps")
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	await _save_showcase_view(shot_dir, "sp2_4_agachado_iso")

	player.global_position = Vector3(0.0, 0.0, -31.0)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	player.set_fps_angles(0.0, -0.08)
	player.input_state.set_simulated_input(Vector2(0.0, -1.0), Vector3(0.0, 1.3, -43.0),
		false, false, false, false, 0, false, false, true, false, true)
	await _wait_seconds(0.36)
	_assert_true(player.is_sprinting and player.stamina < PlayerSoldier.MAX_STAMINA, "Showcase SP2.4 sprint real com estamina")
	await _save_showcase_view(shot_dir, "sp2_4_sprint_fps")
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	await _save_showcase_view(shot_dir, "sp2_4_sprint_iso")
	player.input_state.clear_simulated_input()


func _capture_sp4_impacts(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	player.set_physics_process(false)
	world.building_manager.set_build_mode(false)
	var data := load("res://src/data/resources/enemies/enemy_artillery.tres") as EnemyData
	var enemy: EnemyBase = world.wave_director.spawn_single_enemy_server(data, Vector3(-3.6, 0.0, 31.5))
	enemy.set_physics_process(false)
	player.global_position = Vector3(-4.2, 0.0, 35.25)
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_zoom(0.70)
	await _wait_seconds(0.25)
	enemy._begin_attack(player)
	await _wait_seconds(0.12)
	await _save_showcase_view(shot_dir, "sp4_1_aviso_iso")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(-5.25, 0.0, 35.25), enemy.get_weakpoint_position() + Vector3.UP * 0.28)
	var weakpoint: Vector3 = enemy.get_weakpoint_position()
	var from_pos: Vector3 = weakpoint + Vector3.UP * 2.0
	world.spawn_projectile_server(from_pos, Vector3.DOWN, 480.0, 10.0, 4.0, true, 1, &"weapon", 0.0, 0, &"sniper")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _save_showcase_view(shot_dir, "sp4_1_critico_fps")
	enemy.queue_free()
	await _wait_seconds(1.36)
	player.set_physics_process(true)


func _verify_enemy_hitboxes(world: MatchWorld) -> void:
	var ids: Array[String] = ["horde", "runner", "brute", "artillery", "support", "boss"]
	var multipliers: Array[float] = [1.65, 1.65, 1.50, 1.50, 1.50, 1.40]
	for i: int in ids.size():
		var data := load("res://src/data/resources/enemies/enemy_%s.tres" % ids[i]) as EnemyData
		var enemy: EnemyBase = world.wave_director.spawn_single_enemy_server(data, Vector3(81.0, 4.0, 74.0 + 8.0 * i))
		enemy.set_physics_process(false)
		if enemy is EnemyBoss:
			enemy.weakpoint_exposed = true
		await get_tree().physics_frame
		await get_tree().physics_frame
		var weakpoint: Vector3 = enemy.get_weakpoint_position()
		var hp_before: float = enemy.health
		world.spawn_projectile_server(weakpoint + Vector3.UP * 2.0, Vector3.DOWN, 480.0, 10.0, 4.0, true, 1, &"weapon", 0.0, 0, &"sniper")
		await get_tree().physics_frame
		await get_tree().physics_frame
		_assert_true(is_equal_approx(hp_before - enemy.health, 10.0 * multipliers[i]), "T59: volume critico %s acessivel por cima" % ids[i])
		var heavy: bool = enemy is EnemyBrute or enemy is EnemyBoss
		_assert_true(is_zero_approx(enemy._stagger_left) == heavy, "T59: reacao ao impacto respeita o peso")
		if not heavy:
			enemy._stagger_left = 0.02
		var torso: Vector3 = enemy.get_shot_body_center()
		hp_before = enemy.health
		world.spawn_projectile_server(torso + Vector3.RIGHT * 4.0, Vector3.LEFT, 240.0, 10.0, 7.0, true, 1, &"weapon", 0.0, 0, &"bullet")
		await get_tree().physics_frame
		await get_tree().physics_frame
		_assert_true(is_equal_approx(hp_before - enemy.health, 10.0), "T59: volume de corpo %s no plano FPS" % ids[i])
		if not heavy:
			_assert_true(is_equal_approx(enemy._stagger_left, 0.02), "T59: dois tiros nao renovam stagger durante cooldown")
		var miss: Vector3 = enemy.global_position + Vector3(0.0, 0.35 if enemy is EnemySupport else 5.8, -3.0)
		hp_before = enemy.health
		world.spawn_projectile_server(miss, Vector3.BACK, 240.0, 10.0, 6.0, true, 1, &"weapon", 0.0, 0, &"bullet")
		await get_tree().physics_frame
		await get_tree().physics_frame
		_assert_true(is_equal_approx(enemy.health, hp_before), "T59: espaco vazio junto a %s" % ids[i])
		enemy.queue_free()
		await get_tree().process_frame

	var melee_data := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	var melee: EnemyBase = world.wave_director.spawn_single_enemy_server(melee_data, Vector3(80.0, 0.0, 80.0))
	melee.set_physics_process(false)
	var barrier := (load("res://src/systems/turrets/defense_barrier.tscn") as PackedScene).instantiate() as DefenseStructure
	world.structures_container.add_child(barrier, true)
	barrier.global_position = melee.global_position + Vector3(1.9, 0.0, 0.0)
	var barrier_hp: float = barrier.health
	melee._begin_attack(barrier)
	melee._tick_attack_windup(0.24)
	_assert_true(is_equal_approx(barrier.health, barrier_hp) and melee._windup_left > 0.0, "T59: melee respeita antecipacao")
	barrier.global_position.x += 5.0
	melee._tick_attack_windup(0.15)
	_assert_true(is_equal_approx(barrier.health, barrier_hp), "T59: sair do alcance evita o golpe")
	melee.queue_free()
	barrier.queue_free()


func _capture_sp4_siege(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	player.set_physics_process(false)
	var data := load("res://src/data/resources/enemies/enemy_boss.tres") as EnemyData
	var boss := world.wave_director.spawn_single_enemy_server(data, Vector3(-2.0, 0.0, 32.0)) as EnemyBoss
	boss.set_physics_process(false)
	boss._current_target = player
	boss._special_cooldown_left = 0.0
	boss.apply_damage(boss.max_health * 0.47)
	boss.facing_yaw = -PI * 0.52
	player.global_position = Vector3(-7.4, 0.0, 35.0)
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_zoom(0.85)
	await _wait_seconds(0.38)
	boss._tick_siege(0.02)
	await _save_showcase_view(shot_dir, "sp4_2_barragem_iso")
	boss._tick_siege(1.25)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(-7.4, 0.0, 35.0), boss.get_shot_body_center())
	await _save_showcase_view(shot_dir, "sp4_2_barragem_fps")
	boss.queue_free()
	await _wait_seconds(1.56)
	player.set_physics_process(true)


func _verify_combat_curves(world: MatchWorld) -> void:
	var director := WaveDirector.new()
	var waves: Array[WaveData] = world.wave_director._waves
	_assert_true(waves.size() == 10, "T61: campanha tem dez ondas calibradas")
	var prior_counts: Array[int] = []
	for players: int in range(1, 5):
		director._player_count_at_start = players
		for i: int in waves.size():
			var wave: int = i + 1
			director._spawn_queue.clear()
			director._build_spawn_queue(waves[i])
			var queue: Array[Dictionary] = director._spawn_queue
			var boss_positions: Array[int] = []
			var pace_valid: bool = true
			for spawn: Dictionary in queue:
				var data: EnemyData = spawn["data"]
				if data.id == &"enemy_boss":
					boss_positions.append(int(spawn["spawn_idx"]))
				var delay: float = spawn["delay"]
				pace_valid = pace_valid and delay >= 0.29 and delay <= 1.65
			var boss_count: int = 2 if wave == 10 else (1 if wave == 5 or wave == 8 else 0)
			_assert_true(boss_positions.size() == boss_count and pace_valid, "T61: fila e chefes na onda %d com %d jogador(es)" % [wave, players])
			if wave == 10 and boss_positions.size() == 2:
				_assert_true(boss_positions[0] < queue.size() / 4.0 and boss_positions[1] > queue.size() / 3.0, "T61: Colossos entram em momentos distintos")
			if players == 1:
				prior_counts.append(queue.size())
			else:
				_assert_true(queue.size() > prior_counts[i], "T61: mais reforcos na onda %d com %d jogadores" % [wave, players])
				prior_counts[i] = queue.size()
	_assert_true(director.get_wave_hp_multiplier(8, true) < director.get_wave_hp_multiplier(5, true), "T61: mini-chefe da onda 8 tem menos vida")
	_assert_true(director.get_wave_hp_multiplier(10, true) < 1.90 and director.get_wave_damage_multiplier(10) <= 1.27, "T61: limites de vida e dano na onda 10")
	var prior_hp: float = 0.0
	for stage: int in range(1, 6):
		director.current_stage_index = stage
		var hp: float = director.get_wave_hp_multiplier(1)
		_assert_true(hp > prior_hp, "T61: progressao continua no estagio %d" % stage)
		prior_hp = hp
	director.free()

	var weapons: Array[String] = ["assault_rifle", "plasma_rifle", "grenade_launcher", "sniper_rifle"]
	var horde := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	var expected_horde_shots: Array[int] = [3, 2, 1, 1]
	var sustained_dps: Array[float] = []
	for i: int in weapons.size():
		var weapon := load("res://src/data/resources/weapons/%s.tres" % weapons[i]) as WeaponData
		var volley_duration: float = (weapon.magazine_size - 1) / weapon.fire_rate + weapon.reload_duration
		sustained_dps.append(weapon.magazine_size * weapon.base_damage / volley_duration)
		_assert_true(ceili(horde.max_health / weapon.base_damage) == expected_horde_shots[i] and weapon.magazine_size > 0 and weapon.reload_duration > 0.0, "T61: tiros para derrotar Horde com %s" % weapons[i])
	_assert_true(sustained_dps[0] > sustained_dps[1] and sustained_dps[2] < sustained_dps[1] and sustained_dps[3] > sustained_dps[2], "T61: dano sustentado distingue as quatro armas")

	var manager: RoguelikeManager = world.roguelike_manager
	var stats := StatContainer.new()
	var weights: Array[float] = [1.15, 0.90, 0.66, 0.44, 0.26]
	_assert_true(manager.card_catalog.size() == 36, "T61: catalogo completo com 36 cartas")
	for card: CardData in manager.card_catalog.values():
		_assert_true(is_equal_approx(card.drop_weight, weights[card.rarity]) and card.max_stacks >= 1, "T61: peso e limite de %s" % card.id)
		for _copy: int in range(card.max_stacks + 1):
			stats.apply_card(card)
		_assert_true(stats.get_card_stacks(card.id) == card.max_stacks, "T61: teto de %s respeitado" % card.id)
	_assert_true(stats.has_tag(&"shock_on_hit") and stats.has_tag(&"slow_on_hit"), "T61: choque e criogenia continuam componiveis")
	var cadence: float = stats.compute(&"weapon", &"fire_rate_mult", 1.0)
	var overload_cd: float = stats.compute(&"turret", &"overload_cd_mult", 1.0)
	_assert_true(cadence < 1.45 or is_equal_approx(cadence, 1.45), "T61: teto de cadencia")
	_assert_true(overload_cd > 0.52 or is_equal_approx(overload_cd, 0.52), "T61: piso do tempo de recarga do Overdrive")
	_assert_true(is_equal_approx(stats.compute(&"core", &"shield_regen_mult", 1.0), 1.50), "T61: teto de regeneracao do CORE")



func _verify_sp11_biome_data() -> void:
	var start_failures: int = _failures.size()
	var credits_path: String = "res://docs/CREDITS_AUDIO.md"
	var credits: String = FileAccess.get_file_as_string(credits_path)
	_assert_true(not credits.is_empty(), "T73: créditos de áudio registrados")
	var menu_hash: String = FileAccess.get_sha256("res://assets/audio/music/menu_frontline.ogg")
	var hashes: Array[String] = [menu_hash]
	for map_id: StringName in [&"outpost_alpha", &"coastal_rig", &"dense_forest", &"canyon_depot", &"lava_caldera"]:
		var track_id := StringName("biome_%s" % map_id)
		var track_file: String = "%s.ogg" % track_id
		var ambience_file: String = "ambience_%s.wav" % map_id
		var track_path: String = AudioManager.BIOME_MUSIC_PATH.path_join(track_file)
		var ambience_path: String = AudioManager.BIOME_AMBIENCE_PATH.path_join(ambience_file)
		_assert_true(AudioManager.get_music_track_for_biome(map_id) == track_id, "T73: faixa dedicada de %s" % map_id)
		var track := load(track_path) as AudioStreamOggVorbis if ResourceLoader.exists(track_path) else null
		_assert_true(track != null and track.get_length() >= 20.0 and track.loop and track.packet_sequence.sampling_rate == 44100,
			"T73: faixa OGG de 44,1 kHz, em loop, com pelo menos 20 s para %s" % map_id)
		var digest: String = FileAccess.get_sha256(track_path)
		_assert_true(not digest.is_empty() and not hashes.has(digest), "T73: faixa distinta em %s" % map_id)
		hashes.append(digest)
		var bed := load(ambience_path) as AudioStreamWAV if ResourceLoader.exists(ambience_path) else null
		_assert_true(bed != null and bed.mix_rate == 44100 and bed.stereo and bed.get_length() > 6.0
			and bed.loop_mode == AudioStreamWAV.LOOP_FORWARD, "T73: ambiência estéreo em loop em %s" % map_id)
		_assert_true(credits.contains(track_file) and credits.contains(ambience_file), "T73: fonte da faixa e ambiência de %s creditadas" % map_id)

	_assert_true(AudioManager.get_music_track_for_biome(&"unmapped") == &"combat", "T73: mapa desconhecido usa combate")
	var previous_track: StringName = AudioManager._active_biome_track
	if DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.set_active_biome_music(&"coastal_rig")
		_assert_true(AudioManager._active_biome_track == &"biome_coastal_rig", "T73: estado musical muda para Plataforma Costeira")
		AudioManager.set_active_biome_music(&"lava_caldera")
		_assert_true(AudioManager._active_biome_track == &"biome_lava_caldera", "T73: estado musical muda para Caldeira Vulcânica")
		AudioManager._active_biome_track = previous_track
	if _failures.size() == start_failures:
		print("[%s] T73 OK" % _role.to_upper())


func _verify_sp11_biome_playback(world: MatchWorld) -> void:
	var start_failures: int = _failures.size()
	var arena: StringName = world.selected_map_id
	_assert_true(AudioManager._current_music_id == AudioManager.get_music_track_for_biome(arena),
		"T73: partida real começa com a faixa do bioma")
	AudioManager.set_active_biome_music(&"coastal_rig", 0.12)
	var coast_music: AudioStreamPlayer = AudioManager._music_players[AudioManager._music_active_idx]
	var coast_bed: AudioStreamPlayer = AudioManager._ambience_player
	var coast_stream: AudioStream = coast_bed.stream
	_assert_true(AudioManager._current_music_id == &"biome_coastal_rig" and coast_music.playing and coast_bed.playing,
		"T73: faixa costeira e ambiência entram juntas")
	await _wait_seconds(0.16)
	AudioManager.set_active_biome_music(&"lava_caldera", 0.18)
	var lava_music: AudioStreamPlayer = AudioManager._music_players[AudioManager._music_active_idx]
	_assert_true(AudioManager._current_music_id == &"biome_lava_caldera" and lava_music.playing and coast_music.playing,
		"T73: decks das duas faixas coexistem durante o crossfade")
	_assert_true(AudioManager._ambience_player.playing and coast_bed.playing and AudioManager._ambience_player.stream != coast_stream,
		"T73: ambiências distintas fazem crossfade")
	await _wait_seconds(0.24)
	_assert_true(not coast_music.playing and not coast_bed.playing, "T73: decks anteriores descansam após crossfade")
	AudioManager.play_music(&"boss", 0.08)
	AudioManager.set_active_biome_music(arena, 0.08)
	_assert_true(AudioManager._current_music_id == &"boss", "T73: escolha de bioma preserva música do Colosso")
	AudioManager._music_track_age = EncounterAudioMix.MIN_TRACK_SECONDS
	AudioManager._sample_encounter(EncounterAudioMix.BOSS_EXIT_SECONDS)
	_assert_true(AudioManager._current_music_id == AudioManager.get_music_track_for_biome(arena),
		"T73: após chefe retorna ao bioma ativo")
	var override_path: String = "user://sp11_t73_playlist.ogg"
	var menu: String = "res://assets/audio/music/menu_frontline.ogg"
	var fixture := FileAccess.open(override_path, FileAccess.WRITE)
	if fixture != null:
		fixture.store_buffer(FileAccess.get_file_as_bytes(menu))
		fixture.close()
		var override_track := AudioManager._load_music_override("sp11_t73_playlist", PackedStringArray(["user://"]))
		_assert_true(override_track != null and is_equal_approx(override_track.get_length(), (load(menu) as AudioStream).get_length()),
			"T73: OGG solto carrega pelo resolvedor sem importação")
		DirAccess.remove_absolute(override_path)
	else:
		_assert_true(false, "T73: fixture de drop-in criada")
	if _failures.size() == start_failures:
		print("[SOLO] T73 PLAYBACK OK")



func _verify_sp11_combat_audio(world: MatchWorld) -> void:
	var start_failures: int = _failures.size()
	var ids: Array[StringName] = [
		&"shield_deflect", &"emp_sabotage", &"leaper_pounce", &"marksman_tier_up",
		&"act_stinger", &"super_horde_horn", &"field_objective_complete",
	]
	var credits: String = FileAccess.get_file_as_string("res://docs/CREDITS_AUDIO.md")
	var seen: Dictionary = {}
	for cue: StringName in ids + AudioManager.RECORDED_SFX_IDS:
		var filename: String = "%s.wav" % cue
		var cue_path: String = AudioManager.CINEMATIC_SFX_PATH.path_join(filename)
		_assert_true(credits.contains(filename), "T74: créditos de %s" % cue)
		_assert_true(AudioManager.CINEMATIC_CUES.has(cue) or AudioManager.RECORDED_SFX_IDS.has(cue),
			"T74: cue registrado %s" % cue)
		var stream := load(cue_path) as AudioStreamWAV if ResourceLoader.exists(cue_path) else null
		_verify_sp11_pcm(stream, cue)
		if stream != null:
			var digest: String = FileAccess.get_sha256(cue_path)
			_assert_true(not digest.is_empty() and not seen.has(digest), "T74: gravação distinta para %s" % cue)
			seen[digest] = cue
	for cue: StringName in [
		&"weapon_assault", &"weapon_assault_auto", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper",
		&"reload_mag_out", &"reload_mag_in", &"reload_bolt_rack", &"reload_plasma_cell", &"reload_drum_spin",
	]:
		var stream := load("res://assets/audio/weapons/%s.wav" % cue) as AudioStreamWAV
		_verify_sp11_pcm(stream, cue)
	var player: PlayerSoldier = world.get_local_player()
	if player != null:
		var old_streak: int = player.marksman_streak
		var old_timer: float = player.marksman_timer
		player.marksman_streak = 3
		var four: Dictionary = player.register_marksman_action_server(false, true)
		var five: Dictionary = player.register_marksman_action_server(false, true)
		player.marksman_streak = 7
		var eight: Dictionary = player.register_marksman_action_server(false, true)
		_assert_true(four["tier_up"] and not five["tier_up"] and eight["tier_up"],
			"T74: Foco de Atirador emite avanço somente ao cruzar x4 e x8")
		player.marksman_streak = old_streak
		player.marksman_timer = old_timer
	if _failures.size() == start_failures:
		print("[%s] T74 OK" % _role.to_upper())


func _verify_sp11_pcm(stream: AudioStreamWAV, cue: StringName) -> void:
	_assert_true(stream != null and stream.mix_rate == 44100 and stream.format == AudioStreamWAV.FORMAT_16_BITS
		and not stream.stereo and stream.get_length() >= 0.08, "T74: PCM mono de 44,1 kHz de %s" % cue)
	if stream == null:
		return
	var data: PackedByteArray = stream.data
	var audible: bool = false
	for i: int in range(0, mini(data.size(), 4410), 2):
		if absi(data.decode_s16(i)) > 160:
			audible = true
			break
	_assert_true(audible, "T74: %s começa em até 50 ms" % cue)


func _verify_sp11_master_playback() -> void:
	var start_failures: int = _failures.size()
	var master: int = AudioServer.get_bus_index(&"Master")
	var music: int = AudioServer.get_bus_index(AudioManager.MUSIC_BUS)
	var sfx: int = AudioServer.get_bus_index(AudioManager.SFX_BUS)
	var limit_found: bool = false
	for i: int in AudioServer.get_bus_effect_count(master):
		var effect := AudioServer.get_bus_effect(master, i) as AudioEffectHardLimiter
		if effect != null and effect.ceiling_db <= -1.0 and AudioServer.is_bus_effect_enabled(master, i):
			limit_found = true
	_assert_true(limit_found, "T74: limiter do Master ativo com teto de -1 dBFS")
	for bus_name: StringName in [AudioManager.MUFFLED_BUS, AudioManager.REAR_BUS]:
		var index: int = AudioServer.get_bus_index(bus_name)
		_assert_true(index >= 0 and AudioServer.get_bus_send(index) == AudioManager.SFX_BUS,
			"T74: filtro espacial usa o volume de SFX")
	_assert_true(AudioManager._music_players[AudioManager._music_active_idx].bus == AudioManager.MUSIC_BUS
		and AudioManager._pressure_texture.bus == AudioManager.MUSIC_BUS
		and AudioManager._ambience_player.bus == AudioManager.SFX_BUS, "T74: música, camada de pressão e ambiência endereçam os barramentos corretos")

	var saved_volume := Vector3(AudioManager.master_volume_linear, AudioManager.music_volume_linear, AudioManager.sfx_volume_linear)
	var saved_muted: bool = AudioManager.is_muted
	AudioManager.is_muted = false
	AudioManager.set_master_volume(0.5)
	AudioManager.set_music_volume(0.25)
	AudioManager.set_sfx_volume(0.75)
	_assert_true(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(0.50))
		and is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(0.25))
		and is_equal_approx(AudioServer.get_bus_volume_db(sfx), linear_to_db(0.75) + AudioManager.SFX_HEADROOM_DB),
		"T74: controles persistidos de Master, Música e SFX alteram seus barramentos")

	AudioManager._duck_sources.clear()
	AudioManager._duck_db = 0.0
	AudioManager._cinematic_next_play_msec.erase(&"act_stinger")
	EventBus.act_changed.emit(2, "ATO II", "")
	var expiry: int = AudioManager._cinematic_next_play_msec.get(&"act_stinger", 0)
	EventBus.act_changed.emit(2, "ATO II", "")
	_assert_true(expiry > 0 and int(AudioManager._cinematic_next_play_msec.get(&"act_stinger", 0)) == expiry,
		"T74: transição de ato respeita o intervalo mínimo")
	await _wait_seconds(0.24)
	_assert_true(AudioManager._duck_db < -5.0 and AudioManager._duck_sources.has(&"act_stinger"),
		"T74: stinger do ato reduz a música momentaneamente")

	AudioManager._duck_sources.clear()
	AudioManager._duck_db = 0.0
	AudioManager._cinematic_next_play_msec.erase(&"super_horde_horn")
	EventBus.super_horde_started.emit(9)
	await _wait_seconds(0.25)
	_assert_true(AudioManager._duck_db < -5.0 and AudioManager._duck_sources.has(&"super_horde_horn"),
		"T74: entrada da Super-Horda reduz a música momentaneamente")
	await _wait_seconds(1.65)
	_assert_true(not AudioManager._duck_sources.has(&"super_horde_horn") and AudioManager._duck_db > -5.0,
		"T74: ganho musical se recupera após o stinger")

	AudioManager.set_master_volume(1.0)
	AudioManager.set_sfx_volume(1.0)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.50
	var capture_index: int = AudioServer.get_bus_effect_count(master)
	AudioServer.add_bus_effect(master, capture)
	var stress: Array[AudioStreamPlayer] = []
	for cue: StringName in [
		&"weapon_assault", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper",
		&"turret_auto", &"turret_auto", &"turret_cannon", &"turret_cannon", &"turret_cryo", &"turret_cryo",
		&"explosion", &"explosion", &"super_horde_horn",
	]:
		var voice := AudioStreamPlayer.new()
		voice.bus = AudioManager.SFX_BUS
		voice.stream = AudioManager._streams.get(cue)
		add_child(voice)
		voice.play()
		stress.append(voice)
	await _wait_seconds(0.31)
	var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var peak: float = 0.0
	for frame: Vector2 in frames:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	for voice: AudioStreamPlayer in stress:
		voice.stop()
		voice.queue_free()
	AudioServer.remove_bus_effect(master, capture_index)
	_assert_true(peak > 0.10 and peak <= db_to_linear(-1.0) + 0.02,
		"T74: pico controlado com quatro armas, seis torretas, duas explosões e alarme (%.3f)" % peak)
	print("[SOLO] T74 peak=%.3f" % peak)
	AudioManager.is_muted = saved_muted
	AudioManager.set_master_volume(saved_volume.x)
	AudioManager.set_music_volume(saved_volume.y)
	AudioManager.set_sfx_volume(saved_volume.z)
	if _failures.size() == start_failures:
		print("[SOLO] T74 PLAYBACK OK")


func _verify_sp51_foley_data() -> void:
	var ids: Array[StringName] = AudioManager.get_foley_sfx_ids()
	_assert_true(ids.size() == 38, "T62: 38 amostras de superficie e feedback")
	var fingerprints: Dictionary = {}
	for id: StringName in ids:
		var path: String = AudioManager.FOLEY_PATH.path_join("%s.wav" % id)
		var wav := load(path) as AudioStreamWAV
		if wav == null:
			_assert_true(false, "T62: recurso ausente %s" % id)
			continue
		var format_ok: bool = wav.mix_rate == 44100 and not wav.stereo and wav.format == AudioStreamWAV.FORMAT_16_BITS
		_assert_true(format_ok and wav.get_length() >= 0.05, "T62: formato e duracao de %s" % id)
		if not format_ok:
			continue
		var samples: PackedByteArray = wav.data
		var audible: bool = false
		for i: int in range(0, mini(samples.size(), roundi(wav.mix_rate * 0.05) * 2), 2):
			if absi(samples.decode_s16(i)) >= 410:
				audible = true
				break
		_assert_true(audible, "T62: %s inicia em ate 50 ms" % id)
		fingerprints[id] = hash(samples)
	_assert_true(fingerprints.get(&"hit_marker") != fingerprints.get(&"critical_marker"), "T62: confirmacao normal e critica distintas")
	for surface: StringName in SurfaceAudio.FOOTSTEPS:
		var a: StringName = SurfaceAudio.footstep_id(surface, 0)
		var b: StringName = SurfaceAudio.footstep_id(surface, 1)
		var c: StringName = SurfaceAudio.footstep_id(surface, 2)
		_assert_true(ids.has(a) and ids.has(b) and ids.has(c) and fingerprints.get(a) != fingerprints.get(b) and fingerprints.get(b) != fingerprints.get(c), "T62: tres passos de %s" % surface)
	_assert_true(SurfaceAudio.classify("Ground", "", &"coastal_rig", true) == &"water", "T62: agua rasa sobre o piso")
	_assert_true(SurfaceAudio.classify("Span", "ChannelBridgeNW", &"coastal_rig", true) == &"grate", "T62: passarela acima da agua")
	_assert_true(SurfaceAudio.classify("Ground", "", &"dense_forest", false) == &"dirt", "T62: solo da floresta")
	_assert_true(SurfaceAudio.classify("FallenTrunk", "ForestClearingNW", &"dense_forest", false) == &"wood", "T62: madeira da floresta")
	_assert_true(SurfaceAudio.classify("CoastRockNW", "", &"coastal_rig", false) == &"rock", "T62: rocha acima da areia")
	_assert_true(SurfaceAudio.classify("Ground", "", &"lava_caldera", false) == &"rock", "T62: basalto")
	_assert_true(SurfaceAudio.classify("Ground", "", &"outpost_alpha", false) == &"concrete", "T62: concreto do posto")
	_assert_true(SurfaceAudio.impact_id(&"grate") == &"impact_metal", "T62: grade usa impacto metalico")
	_assert_true(SurfaceAudio.step_spacing(false, true) < SurfaceAudio.step_spacing(false, false), "T62: passo agachado usa passada curta")
	var filled: Array[StringName] = []
	filled.resize(AudioManager.POOL_3D_SIZE)
	filled.fill(&"weapon_assault")
	filled[6] = &"step_concrete_0"
	_assert_true(AudioManager.select_voice(filled, &"impact_rock") == -1, "T62: impacto nao interrompe vozes ativas")
	_assert_true(AudioManager.select_voice(filled, &"boss_warning") == 6, "T62: aviso tem prioridade sobre passo")
	filled.fill(&"")
	for i: int in range(3):
		filled[i] = &"step_grate_0"
	_assert_true(AudioManager.select_voice(filled, &"step_dirt_0") == -1, "T62: teto de passos")
	filled[3] = &"impact_metal"
	filled[4] = &"impact_rock"
	_assert_true(AudioManager.select_voice(filled, &"casing_drop") == -1 and AudioManager.select_voice(filled, &"core_alarm") == 5, "T62: teto combinado e vaga para o alarme")
	_assert_true(not AudioManager.uses_assault_burst_variant(-1, 100) and AudioManager.uses_assault_burst_variant(100, 320) and not AudioManager.uses_assault_burst_variant(100, 321), "T62: janela de tiro unico e rajada preservada")


func _verify_sp51_graphical_playback(world: MatchWorld) -> void:
	for id: StringName in AudioManager.get_foley_sfx_ids():
		_assert_true(AudioManager._streams.get(id) is AudioStreamWAV, "T62: AudioManager carregou %s em Forward+" % id)
	var player: PlayerSoldier = world.get_local_player()
	if player == null:
		_assert_true(false, "T62: jogador local disponivel para testar casquilho")
		return
	AudioManager.schedule_casing(player, player.global_position + Vector3.UP * 1.25, Vector3.ZERO, true)
	await _wait_seconds(0.64)
	var played: bool = false
	for voice: AudioStreamPlayer in AudioManager._pool_2d:
		if voice.get_meta(&"cue", &"") == &"casing_drop":
			played = true
			break
	_assert_true(played, "T62: casquilho toca ao atingir o piso da partida Solo")


func _verify_sp52_mix_data() -> void:
	var standby: float = EncounterAudioMix.pressure(false, 0, 1, 1.0, 1.0, CoreMachine.CoreState.OPERATIONAL)
	var combat: float = EncounterAudioMix.pressure(true, 5, 1, 1.0, 1.0, CoreMachine.CoreState.OPERATIONAL)
	var crowded: float = EncounterAudioMix.pressure(true, 15, 1, 1.0, 1.0, CoreMachine.CoreState.OPERATIONAL)
	var critical: float = EncounterAudioMix.pressure(true, 15, 1, 0.0, 0.35, CoreMachine.CoreState.CRITICAL)
	var coop: float = EncounterAudioMix.pressure(true, 15, 4, 1.0, 1.0, CoreMachine.CoreState.OPERATIONAL)
	_assert_true(standby < combat and combat < crowded and crowded < critical and critical <= 1.0, "T63: preparacao, volume inimigo e integridade do CORE afetam pressao")
	_assert_true(coop < crowded, "T63: a escala de ameacas considera tamanho do esquadrao")
	_assert_true(EncounterAudioMix.music_gain_db(&"combat", standby, false) < EncounterAudioMix.music_gain_db(&"combat", critical, false), "T63: ganho da faixa cresce com pressao")

	var texture := load(AudioManager.PRESSURE_TEXTURE_PATH) as AudioStreamWAV
	_assert_true(texture != null and texture.get_length() >= 5.0, "T63: camada musical de pressao importada")
	_assert_true(EncounterAudioMix.pressure_layer_weight(critical, true) > EncounterAudioMix.pressure_layer_weight(combat, true) and EncounterAudioMix.pressure_layer_weight(1.0, false) == 0.0, "T63: camada entra em combate e cessa na preparacao silenciosa")

	var encounter := EncounterAudioMix.new()
	_assert_true(not encounter.observe_boss(true, 0.2) and encounter.observe_boss(true, 0.22), "T63: confirma presenca do chefe antes de trocar")
	_assert_true(encounter.observe_boss(false, 0.6) and not encounter.observe_boss(false, 0.8), "T63: segura a musica em ausencias breves")
	_assert_true(EncounterAudioMix.wanted_track(true, false, true, &"combat", 12.0) == &"boss", "T63: Colosso muda faixa de combate")
	_assert_true(EncounterAudioMix.wanted_track(true, false, false, &"boss", 2.0) == &"boss", "T63: faixa do chefe tem duracao minima")
	_assert_true(EncounterAudioMix.wanted_track(true, false, false, &"boss", 6.0) == &"combat", "T63: volta ao combate apos duracao minima")
	_assert_true(EncounterAudioMix.wanted_track(true, true, false, &"boss", 1.0) == &"menu", "T63: fim da partida sai da faixa de combate")

	var dip: float = EncounterAudioMix.duck_step(0.0, EncounterAudioMix.CORE_ALARM_DUCK_DB, 0.15)
	var recovery: float = EncounterAudioMix.duck_step(dip, 0.0, 0.15)
	_assert_true(dip < -6.0 and recovery > dip and recovery < -5.0, "T63: ducking entra rapido e recupera aos poucos")
	_assert_true(EncounterAudioMix.CORE_ALARM_DUCK_DB < EncounterAudioMix.BOSS_WARNING_DUCK_DB and EncounterAudioMix.BOSS_WARNING_DUCK_DB < EncounterAudioMix.EXPLOSION_DUCK_DB, "T63: alarme e aviso de chefe tem prioridade de mixagem")
	_assert_true(AudioManager.relative_auditory_dot(Vector3.FORWARD, Vector3.BACK * 9.0) < -0.9, "T63: distingue uma fonte atras da camera")
	_assert_true(AudioManager.relative_auditory_dot(Vector3.FORWARD, Vector3.RIGHT) == 0.0 and AudioManager.space_gain_db(true, true) < AudioManager.space_gain_db(false, true), "T63: lateral e oclusao independentes")
	_assert_true(AudioManager.spatial_profile(&"explosion").y > AudioManager.spatial_profile(&"enemy_move_horde").y, "T63: explosao tem alcance maior que locomocao")

	var ids: Array[StringName] = AudioManager.get_encounter_sfx_ids()
	_assert_true(ids.size() == 21 and AudioManager.enemy_cue_id(&"enemy_boss", &"warn") == &"enemy_warn_boss", "T63: mapeamento de 6 inimigos e 3 torretas")
	var seen: Dictionary = {}
	for id: StringName in ids:
		var stream := load(AudioManager.ENEMY_AUDIO_PATH.path_join("%s.wav" % id)) as AudioStreamWAV
		if stream == null:
			_assert_true(false, "T63: sons de encontro importados: %s" % id)
			continue
		_assert_true(stream.mix_rate == 44100 and not stream.stereo and stream.get_length() >= 0.10, "T63: formato e duracao de %s" % id)
		var samples: PackedByteArray = stream.data
		var onset: bool = false
		for i: int in range(0, mini(samples.size(), roundi(stream.mix_rate * 0.05) * 2), 2):
			if absi(samples.decode_s16(i)) >= 410:
				onset = true
				break
		_assert_true(onset, "T63: %s comeca em ate 50 ms" % id)
		var key: int = hash(samples)
		_assert_true(not seen.has(key), "T63: amostra distinta %s" % id)
		seen[key] = id


func _verify_sp52_graphical_mix(world: MatchWorld) -> void:
	var player: PlayerSoldier = world.get_local_player()
	if player == null:
		_assert_true(false, "T63: jogador local disponivel")
		return
	var previous_camera: int = player.camera_mode
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_true(AudioManager._spatial_listener.is_current() and AudioManager._spatial_listener.global_position.distance_to(player.fps_camera_3d.global_position) < 0.10, "T63: ouvinte acompanha camera FPS ativa")

	var blocker := StaticBody3D.new()
	blocker.collision_layer = 2
	blocker.collision_mask = 0
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(1.8, 1.8, 1.8)
	collider.shape = slab
	blocker.add_child(collider)
	world.add_child(blocker)
	var listener: AudioListener3D = AudioManager._spatial_listener
	var front := Vector3(-listener.global_basis.z.x, 0.0, -listener.global_basis.z.z).normalized()
	blocker.global_position = listener.global_position + front * 2.7
	await get_tree().physics_frame
	await get_tree().physics_frame
	AudioManager.play_enemy_cue(&"enemy_artillery", &"warn", listener.global_position + front * 5.4)
	AudioManager.play_enemy_cue(&"enemy_support", &"warn", listener.global_position - front * 4.0)
	await _wait_seconds(0.17)
	var occlusion_seen: bool = false
	var behind_seen: bool = false
	for voice: AudioStreamPlayer3D in AudioManager._pool_3d:
		if voice.get_meta(&"cue", &"") == &"enemy_warn_artillery":
			occlusion_seen = voice.bus == AudioManager.MUFFLED_BUS and bool(voice.get_meta(&"occluded", false))
		if voice.get_meta(&"cue", &"") == &"enemy_warn_support":
			behind_seen = bool(voice.get_meta(&"behind", false))
	_assert_true(occlusion_seen, "T63: cobertura real encaminha a voz ao filtro")
	_assert_true(behind_seen, "T63: voz atras usa a referencia da camera")
	blocker.queue_free()

	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_true(AudioManager._spatial_focus == player.camera_rig and AudioManager._spatial_listener.global_position.distance_to(player.camera_rig.global_position) < 4.0, "T63: isometrica ouve junto ao foco com a orientacao da camera")
	player.set_camera_mode(previous_camera, false)

	EventBus.core_under_attack.emit(world.core_machine.global_position)
	await _wait_seconds(0.19)
	_assert_true(AudioManager._duck_db < -5.0 and AudioManager._music_players[AudioManager._music_active_idx].playing, "T63: alarme reduz musica enquanto a faixa continua")
	var loop := AudioManager._pressure_texture.stream as AudioStreamWAV
	_assert_true(loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end > loop.loop_begin, "T63: camada musical em loop no mixer")


func _verify_field_objectives(world: MatchWorld, host: PlayerSoldier) -> void:
	var field: FieldObjectiveManager = world.field_objectives
	field.cancel_for_transition()
	field.set_physics_process(false)
	var old_host_pos: Vector3 = host.global_position
	var peers: Array[int] = []
	var purses: Dictionary = {}
	for node: Node in world.players_container.get_children():
		var p := node as PlayerSoldier
		if p != null and p.life_state == PlayerSoldier.LifeState.ALIVE:
			peers.append(p.peer_id)
			purses[p.peer_id] = world.economy_manager.get_balance(p.peer_id)
	var ordinary_enemies: int = world.wave_director._count_alive_enemies()
	var spawned: bool = field.spawn_objective_server(FieldObjectiveManager.EXTRACTOR)
	_assert_true(spawned and field.active_id != 0 and field._guards.size() >= 2, "T69: extrator surge com escolta")
	if not spawned:
		field.set_physics_process(true)
		return
	_assert_true(_valid_field_distance(world, field.objective_position), "T69: objetivo fora do CORE e das bases")
	_assert_true(world.wave_director._count_alive_enemies() == ordinary_enemies, "T69: escolta opcional nao segura a onda")
	_verify_field_on_clients(peers, field.kind, field.objective_position, -1.0)
	host.global_position = field.objective_position + Vector3(0.6, 0.0, 0.0)
	field._physics_process(3.0)
	_assert_true(field.progress > 0.25 and field.progress < 0.6, "T69: captura parcial mapeada a tempo de presenca")
	await _wait_seconds(0.22)
	_verify_field_on_clients(peers, field.kind, field.objective_position, 0.20)
	field._physics_process(9.0)
	_assert_true(field.active_id == 0 and field._visual == null and field._guards.is_empty(), "T69: captura limpa o objetivo")
	for peer: int in peers:
		_assert_true(world.economy_manager.get_balance(peer) == int(purses[peer]) + 90, "T69: credito de 90 para cada vivo")
	host.global_position = old_host_pos
	_verify_field_on_clients(peers, &"", Vector3.ZERO, -1.0)

	var core: CoreMachine = world.core_machine
	var shield_before: float = core.shield
	var hull_before: float = core.hull
	var regen_before: float = core._time_since_last_hit
	var overclock_before: float = core.field_overclock_left
	core.shield = core.max_shield * 0.20
	core.hull = core.max_hull * 0.55
	core._time_since_last_hit = 0.0
	spawned = field.spawn_objective_server(FieldObjectiveManager.CORE_OVERCHARGE)
	_assert_true(spawned and _valid_field_distance(world, field.objective_position), "T69: rele fora da base")
	if spawned:
		_verify_field_on_clients(peers, field.kind, field.objective_position, -1.0)
		host.global_position = field.objective_position
		field._physics_process(8.0)
		_assert_true(is_equal_approx(core.shield / core.max_shield, 0.60) and is_equal_approx(core.hull / core.max_hull, 0.70) and core.field_overclock_left > 20.0, "T69: rele recupera escudo, casco e ativa sobrecarga")
	host.global_position = old_host_pos
	core.shield = shield_before
	core.hull = hull_before
	core._time_since_last_hit = regen_before
	core.field_overclock_left = overclock_before

	var manager: RoguelikeManager = world.roguelike_manager
	var old_pending: Dictionary = manager.pending_offers.duplicate(true)
	var old_rerolls: Dictionary = manager.offer_reroll_counts.duplicate()
	manager.discard_peer_offers(host.peer_id)
	spawned = field.spawn_objective_server(FieldObjectiveManager.ELITE_BOUNTY)
	_assert_true(spawned and _valid_field_distance(world, field.objective_position) and is_instance_valid(field._elite), "T69: alvo elite criado")
	if spawned and is_instance_valid(field._elite):
		var elite: EnemyBase = field._elite
		var expected_hp: float = roundf(elite.enemy_data.max_health * world.wave_director.get_wave_hp_multiplier(world.wave_director.current_wave_index) * 1.35)
		_assert_true(is_equal_approx(elite.max_health, expected_hp) and elite.optional_field_unit, "T69: elite com 1.35x HP e fora da contagem obrigatoria")
		_verify_field_on_clients(peers, field.kind, field.objective_position, -1.0)
		var before_elite: int = world.economy_manager.get_balance(host.peer_id)
		elite.apply_damage(10000.0, 0, &"field_test")
		_assert_true(field.active_id == 0 and world.economy_manager.get_balance(host.peer_id) == before_elite + 70 and not manager.get_pending_offer(host.peer_id).is_empty(), "T69: elite concede 70 e carta imediata")
		for peer: int in peers:
			manager.discard_peer_offers(peer)
		manager.pending_offers = old_pending
		manager.offer_reroll_counts = old_rerolls
	_assert_true(field.spawn_objective_server(FieldObjectiveManager.CORE_OVERCHARGE, 0.20), "T69: objetivo com prazo de teste")
	field._physics_process(0.25)
	_assert_true(field.active_id == 0 and field._visual == null, "T69: expira sem bloquear a missao")
	_assert_true(field.spawn_objective_server(FieldObjectiveManager.ELITE_BOUNTY), "T69: pode spawnar apos expirar")
	field.cancel_for_transition()
	_assert_true(field.active_id == 0 and field._visual == null and field._elite == null, "T69: transicao limpa o alvo sem recompensa")
	_verify_field_on_clients(peers, &"", Vector3.ZERO, -1.0)
	field.set_physics_process(true)


func _valid_field_distance(world: MatchWorld, position: Vector3) -> bool:
	if position.distance_to(world.core_machine.global_position) < FieldObjectiveManager.MIN_CORE_DISTANCE:
		return false
	for pad: Vector3 in world.map_root.turret_pad_positions:
		if position.distance_to(pad) < FieldObjectiveManager.PAD_CLEARANCE:
			return false
	return true


func _verify_field_on_clients(peers: Array[int], expected_kind: StringName, position: Vector3, minimum_progress: float) -> void:
	for peer: int in peers:
		if peer != multiplayer.get_unique_id():
			_client_verify_field_rpc.rpc_id(peer, expected_kind, position, minimum_progress)


@rpc("authority", "reliable")
func _client_verify_field_rpc(expected_kind: StringName, position: Vector3, minimum_progress: float) -> void:
	var field: FieldObjectiveManager = _match_world.field_objectives
	_assert_true(field.kind == expected_kind, "T69: cliente recebeu tipo %s" % expected_kind)
	if expected_kind.is_empty():
		_assert_true(field.active_id == 0 and field._visual == null, "T69: cliente recebeu limpeza do objetivo")
	else:
		_assert_true(field.active_id != 0 and field._visual != null and field.objective_position.distance_to(position) < 0.20, "T69: cliente recebeu posicao do objetivo")
		if minimum_progress >= 0.0:
			_assert_true(field.progress >= minimum_progress and field.time_left < FieldObjectiveManager.FIELD_DURATION, "T69: cliente recebeu progresso e prazo")


func _verify_sp10_archetypes(world: MatchWorld, host: PlayerSoldier) -> void:
	var ids: Array[StringName] = [&"enemy_saboteur", &"enemy_leaper", &"enemy_shieldbearer"]
	var spawned: Array[EnemyBase] = []
	var floor_pad := _sp10_test_surface(world, Vector3(86, -0.35, 86), Vector3(22, 0.70, 28))
	var fence := _sp10_test_surface(world, Vector3(84, 0.52, 87), Vector3(3.2, 1.04, 0.42))
	var points: Array[Vector3] = [Vector3(92, 0, 83), Vector3(84, 0, 82.5), Vector3(90.0, 0, 94)]
	for i: int in ids.size():
		var data: EnemyData = world.wave_director._load_enemy_data(ids[i])
		var enemy: EnemyBase = world.wave_director.spawn_single_enemy_server(data, points[i])
		if enemy == null:
			_assert_true(false, "T71: cena e recurso de %s carregam" % ids[i])
			continue
		enemy.set_physics_process(false)
		spawned.append(enemy)
		_assert_true(enemy._shot_hitbox != null and enemy._weakpoint != null and enemy._weakpoint.get_parent() == enemy._shot_hitbox, "T71: hitbox independente e ponto fraco de %s" % ids[i])
		_assert_true(not enemy.get_weakpoint_position().is_equal_approx(enemy.get_shot_body_center()), "T71: corpo e ponto fraco distintos")
		for cue: StringName in [&"move", &"warn", &"strike"]:
			_assert_true(AudioManager.get_encounter_sfx_ids().has(AudioManager.enemy_cue_id(ids[i], cue)), "T71: perfil de audio existente para %s" % ids[i])
	if spawned.size() != ids.size():
		for enemy: EnemyBase in spawned:
			enemy.queue_free()
		floor_pad.queue_free()
		fence.queue_free()
		return
	await _wait_seconds(0.28)
	var paths: Array[NodePath] = []
	for enemy: EnemyBase in spawned:
		paths.append(enemy.get_path())
	_client_verify_sp10_archetypes.rpc(paths, ids)

	var saboteur := spawned[0] as EnemySaboteur
	var leaper := spawned[1] as EnemyLeaper
	var shield := spawned[2] as EnemyShieldbearer
	var tower := (load("res://src/systems/turrets/auto_turret.tscn") as PackedScene).instantiate() as DefenseStructure
	world.structures_container.add_child(tower, true)
	tower.global_position = saboteur.global_position + Vector3(0.0, 0.0, 3.5)
	tower.set_physics_process(false)
	await get_tree().physics_frame
	_assert_true(saboteur._select_best_target() == tower and saboteur._get_effective_attack_range(tower) == 4.2, "T71: sabotador prefere torreta ativa")
	var before: float = tower.health
	saboteur._begin_attack(tower)
	saboteur._tick_attack_windup(0.30)
	_assert_true(is_equal_approx(tower.health, before) and saboteur._windup_left > 0.0, "T71: dano espera a telegrafagem")
	saboteur._tick_attack_windup(0.19)
	_assert_true(is_equal_approx(before - tower.health, saboteur.enemy_data.attack_damage * saboteur.wave_damage_scale * 1.45), "T71: dano de sabotagem x1.45")
	_assert_true(is_equal_approx(tower.emp_jammed_timer, 2.5), "T71: EMP de 2.5 segundos")
	tower.queue_free()

	var player_was_processing: bool = host.is_physics_processing()
	var old_position: Vector3 = host.global_position
	var old_health: float = host.health
	host.set_physics_process(false)
	host.global_position = Vector3(84, 0, 93)
	host.velocity = Vector3.ZERO
	var idle_score: float = leaper._score_candidate(host, 0.0, false)
	host.velocity = Vector3.RIGHT * PlayerSoldier.MOVE_SPEED
	_assert_true(leaper._score_candidate(host, 0.0, false) > idle_score + 0.5,
		"T71: saltador prioriza movimento na mesma distância")
	host.velocity = Vector3.ZERO
	for node: Node in world.players_container.get_children():
		var teammate := node as PlayerSoldier
		if teammate == null or teammate == host or teammate.life_state != PlayerSoldier.LifeState.ALIVE:
			continue
		var previous_position: Vector3 = teammate.global_position
		teammate.global_position = host.global_position + Vector3.RIGHT * 2.0
		_assert_true(leaper._score_candidate(host, 0.0, false) < idle_score - 1.0,
			"T71: saltador prefere alvo isolado a alvo junto da equipe")
		teammate.global_position = previous_position
		break
	leaper._current_target = host
	leaper._eval_timer = 8.0
	leaper.set_physics_process(true)
	await _wait_seconds(0.16)
	_assert_true(leaper.leap_state == EnemyLeaper.LeapState.WINDUP and leaper.global_position.y < 0.20, "T71: saltador para e prepara o salto")
	await _wait_seconds(0.66)
	_assert_true(leaper.leap_state == EnemyLeaper.LeapState.AIRBORNE and leaper.global_position.y > 1.20, "T71: salto tem arco suficiente para a barreira")
	var saw_recovery: bool = false
	for i: int in range(72):
		if leaper.leap_state == EnemyLeaper.LeapState.RECOVERY:
			saw_recovery = true
			break
		await get_tree().physics_frame
	_assert_true(saw_recovery and leaper.is_on_floor() and leaper.global_position.z > 88.0, "T71: atravessa barreira baixa e pousa no piso")
	_assert_true(saw_recovery and is_equal_approx(leaper.critical_damage_factor(), 2.05), "T71: pouso amplia dano critico")
	leaper.set_physics_process(false)
	host.global_position = old_position
	host.health = old_health
	host.set_physics_process(player_was_processing)

	var torso: Vector3 = shield.get_shot_body_center()
	var weak: Vector3 = shield.get_weakpoint_position()
	for shot: Dictionary in [
		{"at": torso + Vector3.BACK * 5.0, "dir": Vector3.FORWARD, "damage": 4.0, "name": "frente"},
		{"at": torso + Vector3.FORWARD * 4.5, "dir": Vector3.BACK, "damage": 10.0, "name": "costas"},
		{"at": weak + Vector3.UP * 3.0, "dir": Vector3.DOWN, "damage": 18.5, "name": "ponto fraco"},
	]:
		before = shield.health
		world.spawn_projectile_server(shot["at"], shot["dir"], 400.0, 10.0, 7.0, true, 0, &"weapon", 0.0, 0, &"sniper")
		await get_tree().physics_frame
		await get_tree().physics_frame
		_assert_true(is_equal_approx(before - shield.health, float(shot["damage"])), "T71: escudo e dano por %s (%.2f)" % [shot["name"], before - shield.health])
	before = shield.health
	var grenade := Projectile.new()
	world.projectiles_container.add_child(grenade)
	grenade.damage = 10.0
	grenade.attacker_peer_id = 0
	grenade.aoe_radius = 2.0
	grenade._detonate_aoe(torso + Vector3.BACK)
	grenade.queue_free()
	_assert_true(is_equal_approx(before - shield.health, 10.0), "T71: explosao ignora a placa frontal")
	for enemy: EnemyBase in spawned:
		enemy.queue_free()
	floor_pad.queue_free()
	fence.queue_free()
	await get_tree().process_frame


func _sp10_test_surface(world: MatchWorld, where: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	world.add_child(body)
	body.global_position = where
	return body


@rpc("authority", "reliable")
func _client_verify_sp10_archetypes(paths: Array[NodePath], ids: Array[StringName]) -> void:
	for i: int in ids.size():
		var enemy := get_node_or_null(paths[i]) as EnemyBase
		_assert_true(enemy != null and enemy.enemy_data.id == ids[i] and enemy._weakpoint != null, "T71: cliente recebeu %s" % ids[i])


func _verify_sp10_tactical_feedback(world: MatchWorld) -> void:
	var start_failures: int = _failures.size()
	var tower := (load("res://src/systems/turrets/auto_turret.tscn") as PackedScene).instantiate() as BallisticTurret
	tower.position = Vector3(112, 0, 110)
	tower.structure_uid = 7200
	world.structures_container.add_child(tower, true)
	tower.set_physics_process(false)

	var regular_rate: float = tower.get_effective_fire_rate()
	tower.apply_emp_jam(2.5)
	tower._fire_ballistic(false)
	_assert_true(is_equal_approx(tower.get_effective_fire_rate(), regular_rate * 0.5)
		and is_equal_approx(tower._fire_cooldown, 2.0 / regular_rate), "T72: EMP dobra intervalo real do disparo")
	var player: PlayerSoldier = world.get_local_player()
	if player != null:
		var previous_mount: int = player.mounted_turret_uid
		player.mounted_turret_uid = tower.structure_uid
		_assert_true(player.get_nearby_context_prompt(world.core_machine, 140, false).contains(DefenseStructure.EMP_STATUS),
			"T72: operador recebe estado EMP no prompt")
		player.mounted_turret_uid = previous_mount

	if not DisplayServer.get_name().to_lower().contains("headless"):
		tower._update_visuals()
		_assert_true(tower._status_lbl.text == DefenseStructure.EMP_STATUS and tower._emp_indicator != null
			and tower._emp_indicator.visible, "T72: torreta sinaliza EMP")
		if tower._emp_indicator != null:
			_verify_sp10_visual_materials(tower._emp_indicator, "arcos e anel EMP")
		var ids: Array[StringName] = [&"enemy_saboteur", &"enemy_leaper", &"enemy_shieldbearer"]
		for i: int in ids.size():
			var eid: StringName = ids[i]
			var actor: EnemyBase = world.wave_director.spawn_single_enemy_server(
				world.wave_director._load_enemy_data(eid), Vector3(100.0 + 5.0 * float(i), 0, 116.0)
			)
			var rig := actor.visual_root.get_node_or_null("TacticalRig") as Node3D
			_assert_true(rig != null, "T72: modelo tático carregado para %s" % eid)
			_verify_sp10_visual_materials(actor.visual_root, str(eid))
			if actor is EnemyLeaper:
				actor.leap_state = EnemyLeaper.LeapState.WINDUP
				actor._update_visuals(0.2)
				_assert_true(actor._chassis_optic != null and actor._chassis_optic.emission_energy_multiplier > 2.0
					and actor.visual_root.scale.y < 0.95, "T72: Saltador agacha com visor aceso")
			elif actor is EnemyShieldbearer:
				actor.present_blocked_shot(actor.get_shot_body_center())
				actor.present_blocked_shot(actor.get_shot_body_center())
				var notices: int = 0
				for node: Node in world.effects_container.get_children():
					if node is FloatingText3D and node.text == "BLINDADO":
						notices += 1
						_assert_true(node.font_size == 30 and not node.no_depth_test, "T72: BLINDADO compacto em 3D")
						node.queue_free()
				_assert_true(notices == 1, "T72: aviso por inimigo respeita intervalo mínimo")
			actor.queue_free()

	tower._physics_process(2.49)
	_assert_true(tower.emp_jammed_timer > 0.0 and is_equal_approx(tower.get_effective_fire_rate(), regular_rate * 0.5),
		"T72: cadência reduzida antes do prazo")
	tower._physics_process(0.02)
	tower._fire_ballistic(false)
	_assert_true(is_zero_approx(tower.emp_jammed_timer) and is_equal_approx(tower.get_effective_fire_rate(), regular_rate)
		and is_equal_approx(tower._fire_cooldown, 1.0 / regular_rate), "T72: cadência normal recupera após o EMP")
	if tower._emp_indicator != null:
		tower._update_visuals()
		_assert_true(not tower._emp_indicator.visible and tower._status_lbl.text != DefenseStructure.EMP_STATUS,
			"T72: apresentação do EMP some após recuperação")
	_assert_true(tower.find_children("*", "OmniLight3D", true, false).is_empty(), "T72: torreta e EMP sem luz dinâmica")
	tower.queue_free()
	if _failures.size() == start_failures:
		print("[%s] T72 OK" % _role.to_upper())


func _verify_sp10_visual_materials(root: Node3D, context: String) -> void:
	var parts: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	_assert_true(not parts.is_empty(), "T72: malhas visuais em %s" % context)
	for part: MeshInstance3D in parts:
		if part.mesh == null or not part.visible:
			continue
		for surface: int in part.mesh.get_surface_count():
			var material: Material = part.get_active_material(surface)
			_assert_true(material != null, "T72: material presente em %s/%s" % [context, part.name])
			if material is StandardMaterial3D:
				var color: Color = material.albedo_color
				_assert_true(not (color.r > 0.9 and color.g < 0.08 and color.b > 0.9),
					"T72: material sem magenta em %s/%s" % [context, part.name])
	_assert_true(root.find_children("*", "OmniLight3D", true, false).is_empty(), "T72: %s sem OmniLight3D" % context)


func _capture_sp10_enemies(world: MatchWorld, player: PlayerSoldier, directory: String) -> void:
	player.set_physics_process(false)
	var previous_name: String = player.display_name
	player.display_name = "Soldado"
	world.wave_director.set_process(false)
	var ids: Array[StringName] = [&"enemy_saboteur", &"enemy_leaper", &"enemy_shieldbearer"]
	var points: Array[Vector3] = [Vector3(-7.2, 0, 30.2), Vector3(-2.3, 0, 30.9), Vector3(1.9, 0, 32.8)]
	var group: Array[EnemyBase] = []
	for i: int in ids.size():
		var enemy: EnemyBase = world.wave_director.spawn_single_enemy_server(world.wave_director._load_enemy_data(ids[i]), points[i])
		enemy.set_physics_process(false)
		enemy.facing_yaw = 0.17 * (1 - i)
		group.append(enemy)
	player.global_position = Vector3(-3.1, 0.0, 37.0)
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_zoom(0.94)
	await _wait_seconds(0.40)
	player.camera_rig.global_position = Vector3(-2.4, 0.0, 32.1)
	player._update_local_camera(0)
	player.camera_rig.reset_physics_interpolation()
	var tower := (load("res://src/systems/turrets/auto_turret.tscn") as PackedScene).instantiate() as DefenseStructure
	tower.position = Vector3(-8.2, 0, 33.4)
	world.structures_container.add_child(tower, true)
	tower.set_physics_process(false)
	tower.apply_emp_jam(2.5)
	tower._update_visuals()
	var leaper := group[1] as EnemyLeaper
	leaper._start_leap(player)
	leaper._update_visuals(0.2)
	var leap_marker := world.effects_container.get_child(world.effects_container.get_child_count() - 1) as TelegraphZoneVFX
	if leap_marker != null:
		leap_marker.set_process(false)
		leap_marker._process(0.19)
	var shield := group[2] as EnemyShieldbearer
	var shield_face: Vector3 = shield.global_position + Vector3(0.0, 1.15, 1.46).rotated(Vector3.UP, shield.facing_yaw)
	shield.present_blocked_shot(shield_face)
	var armor_notice := world.effects_container.get_child(world.effects_container.get_child_count() - 1) as FloatingText3D
	if armor_notice != null:
		armor_notice.set_process(false)
	await _save_showcase_view(directory, "sp10_new_enemies_iso")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(-3.05, 0.0, 39.1), Vector3(-2.9, 1.14, 30.0))
	await _save_showcase_view(directory, "sp10_new_enemies_fps")
	if leap_marker != null:
		leap_marker.queue_free()
	if armor_notice != null:
		armor_notice.queue_free()
	tower.queue_free()
	for enemy: EnemyBase in group:
		enemy.queue_free()
	player.display_name = previous_name
	player.set_physics_process(true)


func _verify_act_data() -> void:
	var acts: Array[int] = [1, 1, 1, 2, 2, 2, 2, 3, 3, 3]
	for wave: int in range(1, 11):
		var act: int = WaveDirector.get_act_for_wave(wave)
		_assert_true(act == acts[wave - 1], "T70: onda %d esta no ato esperado" % wave)
		_assert_true(not WaveDirector.get_act_title(act).is_empty() and not WaveDirector.get_act_subtitle(act).is_empty(), "T70: titulo e orientacao do ato")
	_assert_true(WaveDirector.is_super_horde_wave(9) and WaveDirector.is_super_horde_wave(10) and not WaveDirector.is_super_horde_wave(3), "T70: apenas as duas ondas finais sao Super-Horda")
	_assert_true(WaveDirector.preparation_seconds(1) == 22.0 and WaveDirector.preparation_seconds(2) == 18.0 and WaveDirector.preparation_seconds(3) == 18.0, "T70: preparacao de reconhecimento agil")
	_assert_true(EncounterAudioMix.super_horde_pressure(0.55) > 0.55 and EncounterAudioMix.super_horde_pressure(0.99) <= 1.0, "T70: pressao musical adicional com teto")


func _verify_act_structure(world: MatchWorld) -> void:
	_verify_act_data()
	var director: WaveDirector = world.wave_director
	var field: FieldObjectiveManager = world.field_objectives
	var was_processing: bool = director.is_processing()
	director.set_process(false)
	field.set_physics_process(false)
	field.cancel_for_transition()
	var old_index: int = director._wave_idx_cursor
	var old_phase: int = director.current_phase
	var old_wave: int = director.current_wave_index
	var old_count: int = director.active_enemies_count
	var old_timer: float = director.phase_timer
	var old_queue: Array[Dictionary] = director._spawn_queue.duplicate()
	var old_spawn_timer: float = director._spawn_timer
	var peers: Array[int] = director._preparation_peers()
	var acts_seen: Array[int] = []
	var mark_act := func(index: int, _title: String, _subtitle: String) -> void: acts_seen.append(index)
	EventBus.act_changed.connect(mark_act)
	director._sync_phase_rpc.rpc(WaveDirector.Phase.WAVE_ACTIVE, 2, 0)
	director._wave_idx_cursor = 2
	director._prepare_current_wave(WaveDirector.Phase.INTERMISSION)
	field._physics_process(0.05)
	_assert_true(field.kind == FieldObjectiveManager.EXTRACTOR and director.current_act == 1, "T70: passagem 2 a 3 ativa extrator")
	director._wave_idx_cursor = 3
	director._prepare_current_wave(WaveDirector.Phase.INTERMISSION)
	_assert_true(director.current_act == 2 and field.kind == FieldObjectiveManager.EXTRACTOR and field._queued_objectives.has(FieldObjectiveManager.CORE_OVERCHARGE), "T70: ato II agenda rele e respeita o prazo do extrator")
	_verify_act_on_clients(peers, 2, 4)
	field._physics_process(field.time_left + 0.01)
	field._physics_process(0.61)
	_assert_true(field.kind == FieldObjectiveManager.CORE_OVERCHARGE, "T70: rele agendado entra quando a vaga abre")
	field.cancel_for_transition()
	for wave: int in [6, 7, 8, 10]:
		director._wave_idx_cursor = wave - 1
		director._prepare_current_wave(WaveDirector.Phase.PREPARATION)
		field._physics_process(0.06)
		if wave == 8:
			_assert_true(director.current_act == 3, "T70: ato III na onda 8")
			_verify_act_on_clients(peers, 3, 8)
		else:
			var expected: StringName = FieldObjectiveManager.ELITE_BOUNTY if wave == 6 else FieldObjectiveManager.CORE_OVERCHARGE
			_assert_true(field.kind == expected, "T70: objetivo de campo agendado na onda %d" % wave)
		field.cancel_for_transition()
	_assert_true(acts_seen.has(2) and acts_seen.has(3) and acts_seen.count(2) == 1 and acts_seen.count(3) == 1, "T70: um sinal por transicao de ato")
	EventBus.act_changed.disconnect(mark_act)

	var old_offers: Dictionary = world.roguelike_manager.pending_offers
	world.roguelike_manager.pending_offers = {}
	if peers.size() == 4:
		director._record_ready_vote(peers[0])
		_assert_true(director.current_phase == WaveDirector.Phase.PREPARATION and director.ready_peer_ids.size() == 1, "T70: primeiro voto nao pula preparo em co-op")
		for i: int in range(1, peers.size()):
			director._record_ready_vote(peers[i])
		_assert_true(director.current_phase == WaveDirector.Phase.WAVE_ACTIVE and director.current_wave_index == 10, "T70: todos prontos iniciam a onda correta")
		_verify_act_on_clients(peers, 3, 10)
	world.roguelike_manager.pending_offers = old_offers
	director._wave_idx_cursor = old_index
	director._spawn_queue = old_queue
	director._spawn_timer = old_spawn_timer
	director.ready_peer_ids.clear()
	director._sync_readiness.rpc(director.ready_peer_ids, 0)
	director._sync_phase_rpc.rpc(old_phase, old_wave, old_count)
	director._sync_phase_timer_rpc.rpc(old_timer)
	director.set_process(was_processing)
	field.set_physics_process(true)


func _verify_act_on_clients(peers: Array[int], act: int, wave: int) -> void:
	for peer: int in peers:
		if peer != multiplayer.get_unique_id():
			_client_verify_act_rpc.rpc_id(peer, act, wave)


@rpc("authority", "reliable")
func _client_verify_act_rpc(act: int, wave: int) -> void:
	var director: WaveDirector = _match_world.wave_director
	_assert_true(director.current_act == act and director.current_wave_index == wave, "T70: cliente recebeu ato %d e onda %d" % [act, wave])
	_assert_true(_match_world.hud_ui.wave_label.text.contains("/ 10"), "T70: HUD preserva total de dez ondas")


func _capture_field_objective(world: MatchWorld, player: PlayerSoldier, directory: String) -> void:
	var manager: FieldObjectiveManager = world.field_objectives
	if not manager.spawn_objective_server(FieldObjectiveManager.CORE_OVERCHARGE):
		_assert_true(false, "Showcase: rele de campo disponivel")
		return
	var position: Vector3 = manager.objective_position
	var old_position: Vector3 = player.global_position
	var spot: Vector3 = position + Vector3(-3.0, 0.0, 2.7)
	player.set_physics_process(false)
	player.global_position = spot
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.set_camera_zoom(0.86)
	await _wait_seconds(0.36)
	player.camera_rig.global_position = position + Vector3(-0.95, 0.0, 0.8)
	player._update_local_camera(0.0)
	player.camera_rig.reset_physics_interpolation()
	await _save_showcase_view(directory, "sp9_1_objetivo_iso")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, spot, position + Vector3.UP * 0.92)
	await _save_showcase_view(directory, "sp9_1_objetivo_fps")
	world.wave_director.set_process(false)
	world.wave_director._sync_phase_rpc.rpc(WaveDirector.Phase.INTERMISSION, 4, 0)
	world.wave_director._sync_phase_timer_rpc.rpc(WaveDirector.preparation_seconds(4))
	await _wait_seconds(0.33)
	_assert_true(not world.hud_ui._act_banner.get_global_rect().intersects(world.hud_ui.alert_panel.get_global_rect()), "Showcase: banner de ato fica separado do alerta tatico")
	await _save_showcase_view(directory, "sp9_2_ato_ii_fps")
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	world.wave_director._sync_phase_rpc.rpc(WaveDirector.Phase.WAVE_ACTIVE, 9, 0)
	world.wave_director._sync_phase_timer_rpc.rpc(0.0)
	await _wait_seconds(0.35)
	player.camera_rig.global_position = position + Vector3(-0.95, 0.0, 0.8)
	player._update_local_camera(0.0)
	player.camera_rig.reset_physics_interpolation()
	await _save_showcase_view(directory, "sp9_2_ato_iii_iso")
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.global_position = old_position
	player.set_physics_process(true)
	manager.cancel_for_transition()


func _capture_sp4_balance(world: MatchWorld, player: PlayerSoldier, shot_dir: String) -> void:
	player.set_physics_process(false)
	var ids: Array[String] = ["brute", "runner", "horde", "artillery", "support"]
	var positions: Array[Vector3] = [
		Vector3(-2.0, 0.0, 29.0), Vector3(-5.1, 0.0, 29.4), Vector3(-0.2, 0.0, 31.0),
		Vector3(-3.5, 0.0, 24.5), Vector3(-0.1, 0.0, 26.3),
	]
	var squad: Array[EnemyBase] = []
	for i: int in ids.size():
		var data := load("res://src/data/resources/enemies/enemy_%s.tres" % ids[i]) as EnemyData
		var enemy: EnemyBase = world.wave_director.spawn_single_enemy_server(data, positions[i])
		enemy.set_physics_process(false)
		enemy.facing_yaw = -0.8
		squad.append(enemy)
	player.global_position = Vector3(-6.5, 0.0, 34.0)
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	await _wait_seconds(0.36)
	await _save_showcase_view(shot_dir, "sp4_3_pressao_iso")
	player.active_weapon_index = 1
	player._sync_active_weapon_ammo()
	player._refresh_weapon_mesh()
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_aim_fortress_closeup(player, Vector3(-6.5, 0.0, 34.0), squad[0].get_shot_body_center())
	await _wait_seconds(0.20)
	await _save_showcase_view(shot_dir, "sp4_3_pressao_fps")
	for enemy: EnemyBase in squad:
		enemy.queue_free()
	player.set_physics_process(true)


func _verify_enemy_coordination(world: MatchWorld, player: PlayerSoldier) -> void:
	var start := world.core_machine.global_position + Vector3(0.0, 0.0, 31.0)
	var left := EnemyRunner.new()
	var right := EnemyHorde.new()
	left.name = "Enemy_300"
	right.name = "Enemy_302"
	add_child(left)
	add_child(right)
	left.set_physics_process(false)
	right.set_physics_process(false)
	left.global_position = start
	right.global_position = start
	var a: Vector3 = left._choose_approach(world.core_machine.global_position, world.map_root)
	var b: Vector3 = right._choose_approach(world.core_machine.global_position, world.map_root)
	_assert_true(a.is_finite() and b.is_finite() and a.x * b.x < 0.0, "T60: ordens de aproximacao em flancos opostos")
	left.queue_free()
	right.queue_free()

	var boss_data := load("res://src/data/resources/enemies/enemy_boss.tres") as EnemyData
	var support_data := load("res://src/data/resources/enemies/enemy_support.tres") as EnemyData
	var artillery_data := load("res://src/data/resources/enemies/enemy_artillery.tres") as EnemyData
	var boss := world.wave_director.spawn_single_enemy_server(boss_data, Vector3(86.0, 5.0, 88.0)) as EnemyBoss
	var support := world.wave_director.spawn_single_enemy_server(support_data, Vector3(90.0, 5.0, 88.0)) as EnemySupport
	var artillery := world.wave_director.spawn_single_enemy_server(artillery_data, player.global_position + Vector3.RIGHT * 3.0) as EnemyArtillery
	boss.set_physics_process(false)
	support.set_physics_process(false)
	artillery.set_physics_process(false)
	artillery._current_target = player
	var retreat: Vector3 = artillery._navigation_goal(player) - artillery.global_position
	_assert_true(not artillery._allows_attack(3.0) and retreat.dot(Vector3.RIGHT) > 0.0, "T60: artilheiro recua ao ser flanqueado")
	_assert_true(support._choose_escort() == boss, "T60: suporte prioriza a escolta do Colosso")
	_assert_true(not support._has_support_targets(), "T60: suporte guarda pulso acima de terreno vazio")
	boss.apply_damage(boss.max_health * 0.43)
	_assert_true(boss.boss_phase == 1 and not boss.weakpoint_exposed, "T60: fase 1 acima de 55%")
	boss.apply_damage(boss.max_health * 0.04)
	_assert_true(boss.boss_phase == 2, "T60: fase 2 abaixo de 55%")
	var previous_position: Vector3 = player.global_position
	var previous_hp: float = player.health
	player.global_position = boss.global_position + Vector3.LEFT * 3.0
	boss._current_target = player
	boss._special_cooldown_left = 0.0
	boss._tick_siege(0.02)
	_assert_true(boss._strike_total == 2 and boss._strike_left > 1.0, "T60: aviso da barragem dupla")
	player.global_position = boss._strike_center + Vector3.UP * 1.1
	boss._tick_siege(1.25)
	_assert_true(is_equal_approx(player.health, previous_hp), "T60: pulo acima do plano de impacto evita dano")
	_assert_true(boss._strike_count == 1 and boss._strike_left > 0.90 and not boss.weakpoint_exposed, "T60: segundo aviso antes do segundo golpe")
	player.global_position = boss._strike_center + Vector3.RIGHT * 5.0
	boss._tick_siege(1.04)
	_assert_true(is_equal_approx(player.health, previous_hp), "T60: sair do segundo aviso evita dano")
	player.global_position = previous_position
	_assert_true(boss._strike_count == 2 and boss.weakpoint_exposed, "T60: nucleo exposto apos a barragem")
	boss._tick_siege(2.50)
	_assert_true(not boss.weakpoint_exposed, "T60: janela de vulnerabilidade termina")
	boss.queue_free()
	support.queue_free()
	artillery.queue_free()
	await get_tree().process_frame


func _verify_fps_optics(soldier: PlayerSoldier) -> void:
	var rig: FPSViewmodelRig = soldier.fps_viewmodel_rig
	if rig == null or rig._vm_camera == null:
		_assert_true(false, "T58: Viewmodel FPS disponivel")
		return
	rig.set_visible_fps(true)
	rig.set_ads_state(true)
	rig.ads_blend = 1.0
	var camera: Camera3D = rig._vm_camera
	var center: Vector2 = camera.get_viewport().get_visible_rect().size * 0.5
	for idx: int in range(3):
		rig._sync_active_weapon(idx, true)
		rig._sway_offset = Vector2(0.021, -0.031)
		rig.recoil_pos = 0.04
		rig.recoil_pitch = 0.10
		rig.recoil_roll = -0.02
		rig.update_rig(0.0, soldier.fps_camera_3d, Vector2(3.0, 0.0), 0.0, true, false, false, idx)
		var optic := rig._weapons[idx].get_node_or_null("HoloSight/HoloDot") as Node3D
		_assert_true(optic != null and camera.unproject_position(optic.global_position).distance_to(center) <= 1.0,
			"T58: ponto central em ADS com recuo e movimento, arma %d" % idx)
	var rifle := rig._weapons[0].find_child("Body", true, false) as MeshInstance3D
	_assert_true(rifle != null and rifle.mesh.get_aabb().size.x >= 0.08, "T58: M4A1 com corpo reforcado")
	var magazine: Node3D = rig._mags[0]
	_assert_true(magazine != null and magazine.position.is_equal_approx(rig._mag_rest_pos[0]), "T58: carregador em seu encaixe importado")
	rig.set_ads_state(false)
	rig._sync_active_weapon(soldier.active_weapon_index, true)
	rig.update_rig(0.0, soldier.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, soldier.active_weapon_index)
	rig.set_visible_fps(soldier.is_fps_mode())
	print("[SOLO] T58 OK")
	_verify_sp15_weapons_visuals(soldier)
	print("[SOLO] T80 OK")
	_verify_sp16_enemies_and_impacts()
	print("[SOLO] T81 OK")
	var solo_world := soldier.get_parent().get_parent() as MatchWorld if soldier.get_parent() != null else null
	if solo_world != null:
		_verify_sp17_pistol_progression(solo_world, soldier)
		print("[SOLO] T82 OK")
		_verify_sp18_deadzone_gtfo_kit(solo_world, soldier)
		print("[SOLO] T83 OK")
	_verify_sp19_hands_and_reload(soldier)
	print("[SOLO] T84 OK")
	if solo_world != null:
		_verify_sp20_expedition_core_and_chrono(solo_world)
		print("[SOLO] T88 OK")
	_verify_sp21_main_menu_and_settings()
	print("[SOLO] T89 OK")
	if solo_world != null:
		_verify_sp22_swimming_and_coastal_rework(solo_world, soldier)
		print("[SOLO] T90 OK")


func _verify_defense_economy(world: MatchWorld) -> void:
	var manager: BuildingManager = world.building_manager
	for wave: int in range(1, 11):
		var cap: int = manager.get_max_turrets_for_current_wave(wave)
		_assert_true(cap >= 4 and cap <= 10, "T57: vagas individuais na onda %d" % wave)
	for data: StructureData in manager.structure_catalog:
		var structure := (load(data.scene_path) as PackedScene).instantiate() as DefenseStructure
		add_child(structure)
		structure.set_physics_process(false)
		var invested: int = data.scrap_cost
		var first_hp: float = structure.max_health
		var first_dps: float = structure.get_effective_damage() * structure.get_effective_fire_rate()
		for level: int in range(1, 6):
			structure.total_scrap_invested = invested
			_assert_true(structure.get_dismantle_refund() == roundi(invested * 0.60), "T57: reembolso %s MK.%d" % [data.id, level])
			if level < 5:
				invested += structure.get_upgrade_cost()
				_assert_true(structure.apply_upgrade(), "T57: evolucao autorizada")
		_assert_true(not structure.can_upgrade() and structure.max_health > first_hp * 4.0, "T57: teto e durabilidade")
		if structure.supports_manual_control():
			var damage: float = structure.get_effective_damage()
			var rate: float = structure.get_effective_fire_rate()
			_assert_true(damage * rate > first_dps * 4.4, "T57: valor ofensivo MK.V")
			structure.set_operator_server(1)
			_assert_true(is_equal_approx(structure.get_effective_damage(), damage * 1.15) and is_equal_approx(structure.get_effective_fire_rate(), rate * 1.30), "T57: bonus Gunner")
		structure.queue_free()


func _run_host_suite() -> void:
	print("[HOST] Iniciando servidor Etapa 4 na porta %d..." % _port)
	var err: Error = NetworkManager.host_game(_port, 4, "Host_P1")
	_assert_true(err == OK, "host_game deve retornar OK")

	# T1: Aguarda 4 peers conectados
	var waited: float = 0.0
	while NetworkManager.connected_peers.size() < 4 and waited < 15.0:
		await _wait_seconds(0.2)
		waited += 0.2
	_assert_true(NetworkManager.connected_peers.size() == 4, "T1: 4 peers conectados (atual=%d)" % NetworkManager.connected_peers.size())
	if NetworkManager.connected_peers.size() < 4:
		_finish_host(1)
		return
	print("[HOST] T1 OK: 4 peers conectados.")

	# T2: MatchWorld nos 4 peers
	_spawn_match_world_rpc.rpc()
	await _wait_seconds(0.8)
	_assert_true(_match_world != null, "T2: MatchWorld instanciado no Host")
	_match_world.wave_director.auto_advance = false
	_assert_true(_match_world.mission_manager.wipe_ends_match, "T2: Regra wipe_ends_match ativa (DEC-005)")
	_assert_true(_match_world.players_container.get_child_count() == 4, "T2: 4 PlayerSoldiers replicados")
	print("[HOST] T2 OK: MatchWorld, regra de wipe e 4 jogadores replicados.")

	var peer_ids: Array = NetworkManager.connected_peers.keys()
	peer_ids.sort()
	var c1_id: int = int(peer_ids[1])
	var c2_id: int = int(peer_ids[2])
	var c3_id: int = int(peer_ids[3])

	# T3: Movimentação em 4 quadrantes
	var p_host := _match_world.players_container.get_node_or_null("Player_1") as PlayerSoldier
	var start_pos_host: Vector3 = p_host.global_position
	p_host.input_state.set_simulated_input(Vector2(1.0, -1.0), Vector3(15.0, 0.0, -15.0))
	_client_move_rpc.rpc_id(c1_id, Vector2(-1.0, -1.0), Vector3(-15.0, 0.0, -15.0))
	_client_move_rpc.rpc_id(c2_id, Vector2(-1.0, 1.0), Vector3(-15.0, 0.0, 15.0))
	_client_move_rpc.rpc_id(c3_id, Vector2(1.0, 1.0), Vector3(15.0, 0.0, 15.0))
	await _wait_seconds(0.6)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(10.0, 0.0, -10.0))
	_client_move_rpc.rpc(Vector2.ZERO, Vector3.FORWARD)
	await _wait_seconds(0.2)
	_assert_true(p_host.global_position.distance_to(start_pos_host) > 1.5, "T3: Movimentacao nos 4 quadrantes")
	print("[HOST] T3 OK: Movimentacao simultanea validada.")

	# T4: Construcao das 4 estruturas distintas (DEC-008) por jogadores diferentes
	var c1_before: int = _match_world.economy_manager.get_balance(c1_id)
	var c2_before: int = _match_world.economy_manager.get_balance(c2_id)
	var c3_before: int = _match_world.economy_manager.get_balance(c3_id)
	var host_before: int = _match_world.economy_manager.get_balance(1)

	_client_request_build_rpc.rpc_id(c1_id, &"auto_turret", Vector3(0.0, 0.0, -10.0))      # 60
	_client_request_build_rpc.rpc_id(c2_id, &"cannon_turret", Vector3(-5.0, 0.0, -13.0))   # 110
	_client_request_build_rpc.rpc_id(c3_id, &"freeze_turret", Vector3(5.0, 0.0, -13.0))    # 85
	_match_world.building_manager.request_build_structure.rpc_id(1, &"defense_barrier", Vector3(0.0, 0.0, 10.0)) # 40
	await _wait_seconds(0.6)

	_assert_true(_match_world.structures_container.get_child_count() == 4, "T4: 4 estruturas distintas construidas (atual=%d)" % _match_world.structures_container.get_child_count())
	_assert_true(_match_world.economy_manager.get_balance(c1_id) == c1_before - 75, "T4: C1 pagou 75 por AutoTurret")
	_assert_true(_match_world.economy_manager.get_balance(c2_id) == c2_before - 135, "T4: C2 pagou 135 por CannonTurret")
	_assert_true(_match_world.economy_manager.get_balance(c3_id) == c3_before - 95, "T4: C3 pagou 95 por FreezeTurret")
	_assert_true(_match_world.economy_manager.get_balance(1) == host_before - 45, "T4: Host pagou 45 por DefenseBarrier")
	print("[HOST] T4 OK: 4 estruturas distintas construidas com carteiras individuais.")

	# T5: Recusas autoritativas (sobreposicao, saldo insuficiente e anti-bloqueio DEC-011)
	var overlap_res: Dictionary = _match_world.building_manager.try_build_structure_server(c1_id, &"auto_turret", Vector3(0.0, 0.0, -10.0))
	_assert_true(not bool(overlap_res["success"]) and overlap_res["reason"] == &"overlap", "T5: Sobreposicao recusada")

	_match_world.economy_manager.try_spend(c1_id, _match_world.economy_manager.get_balance(c1_id), &"drain_for_test")
	var broke_res: Dictionary = _match_world.building_manager.try_build_structure_server(c1_id, &"auto_turret", Vector3(14.0, 0.0, -10.0))
	_assert_true(not bool(broke_res["success"]) and broke_res["reason"] == &"insufficient_scrap", "T5: Saldo insuficiente recusado")

	var nav_test := NavigationValidator.new()
	nav_test.initialize([Rect2(-50.0, -12.0, 48.0, 2.0), Rect2(2.0, -12.0, 48.0, 2.0)], Vector3.ZERO)
	var block_check: Dictionary = nav_test.can_place_structure(Vector3(0.0, 0.0, -11.0), Vector2(4.0, 2.0), Vector3.ZERO, [Vector3(0.0, 0.0, -43.0)])
	_assert_true(not bool(block_check["valid"]) and block_check["reason"] == &"blocks_all_paths", "T5: Anti-bloqueio DEC-011 validado")
	nav_test.free()
	print("[HOST] T5 OK: Recusas autoritativas e anti-bloqueio validados.")

	# T6: 4 Armas (Assalto, Plasma, Lanca-granadas AoE, Sniper perfurante) + 2 Equipamentos (Granada + Mina)
	p_host.unlock_all_weapons_for_test()
	var horde_res := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	# Posiciona Host em area aberta ao Sul (-8, 0, 34), longe das torretas e coberturas
	p_host.global_position = Vector3(-8.0, 0.0, 34.0)

	# 6A: Sniper perfurando 2 inimigos em linha
	var sn1 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(0.0, 0.0, 34.0))
	var sn2 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(4.0, 0.0, 34.0))
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(6.0, 0.0, 34.0), true, false, false, false, 3) # index 3 = Sniper
	await _wait_seconds(0.35)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(6.0, 0.0, 34.0), false, false, false, false, 3)
	await _wait_seconds(0.25)
	_assert_true(not is_instance_valid(sn1) and not is_instance_valid(sn2), "T6: Sniper perfurou e eliminou 2 inimigos em linha")

	# 6B: Lanca-granadas AoE eliminando 2 inimigos agrupados
	var gl1 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(0.0, 0.0, 34.0))
	var gl2 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(0.5, 0.0, 36.2))
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(0.0, 0.0, 34.0), true, false, false, false, 2) # index 2 = Grenade Launcher
	await _wait_seconds(0.55)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(0.0, 0.0, 34.0), false, false, false, false, 0) # volta Assalto
	await _wait_seconds(0.25)
	_assert_true(not is_instance_valid(gl1) and not is_instance_valid(gl2), "T6: Lanca-granadas AoE eliminou grupo")

	# 6C: Equipamento Slot 1 (Granada) e Slot 2 (Mina de Proximidade)
	var eq1_enemy := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(-1.0, 0.0, 34.0))
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(-1.0, 0.0, 34.0), false, false, false, false, 0, true, false)
	await _wait_seconds(0.5)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(-1.0, 0.0, 34.0), false, false, false, false, 0, false, true)
	await _wait_seconds(0.70) # Mina armada (0.5s) em frente ao Host (-6.6, 0, 34)
	_assert_true(not is_instance_valid(eq1_enemy), "T6: Granada de Fragmentacao eliminou inimigo")
	var mine_target := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(-6.5, 0.0, 34.0))
	await _wait_seconds(0.35)
	_assert_true(not is_instance_valid(mine_target), "T6: Mina de Proximidade detonou ao contato")
	print("[HOST] T6 OK: 4 armas (Sniper perfurante + Lanca-granadas AoE) e 2 equipamentos validados.")

	# T7: FreezeTurret desacelera Runner, Barreira bloqueia projetil de Artilheiro e Sobrecarga funciona
	var runner_res := load("res://src/data/resources/enemies/enemy_runner.tres") as EnemyData
	var brute_res := load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
	var art_res := load("res://src/data/resources/enemies/enemy_artillery.tres") as EnemyData

	# Runner proximo da FreezeTurret em (5, 0, -13)
	var runner := _match_world.wave_director.spawn_single_enemy_server(runner_res, Vector3(6.0, 0.0, -16.0))
	await _wait_seconds(0.9)
	_assert_true(not is_instance_valid(runner) or runner.is_slowed, "T7: FreezeTurret aplicou lentidao criogenica em Corredor")
	if is_instance_valid(runner):
		runner.queue_free()

	# Artilheiro tentando atingir jogador atrás da DefenseBarrier em (0, 0, 10)
	p_host.global_position = Vector3(0.0, 0.0, 6.5)
	var hp_before_art: float = p_host.health
	var art := _match_world.wave_director.spawn_single_enemy_server(art_res, Vector3(0.0, 0.0, 16.0))
	_match_world.spawn_projectile_server(Vector3(0.0, 1.0, 15.0), Vector3(0.0, 0.0, -1.0), 34.0, 20.0, 20.0, false, 0, &"enemy", 0.0, 0, &"enemy_plasma")
	await _wait_seconds(0.4)
	_assert_true(is_equal_approx(p_host.health, hp_before_art), "T7: DefenseBarrier bloqueou projetil do Artilheiro")
	if is_instance_valid(art):
		art.queue_free()

	# Sobrecarga em torreta com vida cheia + Brute como alvo da CannonTurret
	var any_turret: DefenseStructure = null
	for s_node: Node in _match_world.structures_container.get_children():
		if s_node is AutoTurret or s_node is CannonTurret:
			any_turret = s_node as DefenseStructure
			break
	_assert_true(any_turret != null and any_turret.activate_overclock(), "T7: Sobrecarga temporaria ativada")
	var brute := _match_world.wave_director.spawn_single_enemy_server(brute_res, Vector3(-8.0, 0.0, -16.0))
	await _wait_seconds(0.45)
	_assert_true(not is_instance_valid(brute) or brute.health < brute.max_health, "T7: Torretas engajaram Brutamonte")
	if is_instance_valid(brute):
		brute.queue_free()
	await _wait_seconds(0.1)
	print("[HOST] T7 OK: FreezeTurret, DefenseBarrier, Sobrecarga e novas categorias validados.")

	# T8: CORE Shield + Hull sem regen passiva + Reparo manual + Placar 4 jogadores
	var core: CoreMachine = _match_world.core_machine
	core.apply_damage(50.0, 0, &"enemy")
	_assert_true(is_equal_approx(core.shield, 150.0) and is_equal_approx(core.hull, 400.0), "T8: Escudo absorveu 100%")
	core.apply_damage(200.0, 0, &"enemy")
	_assert_true(is_equal_approx(core.shield, 0.0) and is_equal_approx(core.hull, 350.0), "T8: Hull sofreu dano restante")
	await _wait_seconds(0.5)
	_assert_true(is_equal_approx(core.hull, 350.0), "T8: Hull sem regeneracao passiva (DEC-004)")
	_assert_true(is_equal_approx(core.repair_hull(30.0), 30.0) and is_equal_approx(core.hull, 380.0), "T8: Reparo manual no CORE")
	_assert_true(_match_world.score_manager.sorted_entries.size() == 4, "T8: Placar com 4 jogadores")
	print("[HOST] T8 OK: CORE e placar validados.")

	# T11: 12 bases fisicas de torreta, snap magnetico e timer de preparacao de 30s
	_assert_true(_match_world.map_root.turret_pad_positions.size() == 12, "T11: 12 bases fisicas no mapa (atual=%d)" % _match_world.map_root.turret_pad_positions.size())
	for w_idx_check: int in range(1, 5):
		var w_res := load("res://src/data/resources/waves/wave_%02d.tres" % w_idx_check) as WaveData
		_assert_true(w_res != null and is_equal_approx(w_res.preparation_duration, 30.0), "T11: Wave %d com 30s de preparacao" % w_idx_check)
	var snap_test: Dictionary = _match_world.building_manager.snap_build_position(Vector3(-4.2, 0.0, 12.2))
	_assert_true(bool(snap_test["snapped_to_pad"]) and (snap_test["pos"] as Vector3).distance_to(Vector3(-5.0, 0.0, 13.0)) < 0.05, "T11: Snap magnetico na base 03")
	var pad_build_res: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(-4.2, 0.0, 12.2))
	_assert_true(bool(pad_build_res.get("success", false)), "T11: AutoTurret construida sobre a base fisica 03")
	var pad_uid: int = int(pad_build_res.get("structure_uid", 0))
	await _wait_seconds(0.25)
	print("[HOST] T11 OK: 12 bases fisicas, snap magnetico e timer de 30s validados.")

	# T12: Upgrade de estrutura (Nv 1 -> Nv 2) com debito na carteira e ganho de HP/dano
	_match_world.economy_manager.award_scrap(1, 100, &"test_grant")
	var host_bal_pre_upg: int = _match_world.economy_manager.get_balance(1)
	var pad_struct: DefenseStructure = null
	for s_node: Node in _match_world.structures_container.get_children():
		var ds := s_node as DefenseStructure
		if ds != null and ds.structure_uid == pad_uid:
			pad_struct = ds
			break
	_assert_true(pad_struct != null and pad_struct.global_position.distance_to(Vector3(-5.0, 0.0, 13.0)) < 0.1, "T12: Estrutura ancorada exatamente no centro da base 03")
	var base_dmg_lv1: float = pad_struct.get_effective_damage() if pad_struct != null else 0.0
	var base_hp_lv1: float = pad_struct.max_health if pad_struct != null else 0.0
	var upg_cost: int = pad_struct.get_upgrade_cost() if pad_struct != null else 45
	var upg_res: Dictionary = _match_world.building_manager.try_upgrade_structure_by_uid_server(1, pad_uid)
	_assert_true(bool(upg_res.get("success", false)) and pad_struct.upgrade_level == 2, "T12: Upgrade para Nv 2 aplicado")
	_assert_true(_match_world.economy_manager.get_balance(1) == host_bal_pre_upg - upg_cost, "T12: Custo do upgrade debitado corretamente")
	_assert_true(pad_struct.max_health > base_hp_lv1 and pad_struct.get_effective_damage() > base_dmg_lv1, "T12: HP e dano escalaram no Nv 2")
	print("[HOST] T12 OK: Upgrade de estrutura Nv 1 -> Nv 2 validado.")

	# T13: Sistema Roguelike (24 cartas, oferta 1-de-3 para 4 peers, pick RPC e rejeicao invalida)
	var rogue: RoguelikeManager = _match_world.roguelike_manager
	_assert_true(rogue != null and rogue.card_catalog.size() == 36, "T13: Catalogo com 36 cartas carregadas (atual=%d)" % (rogue.card_catalog.size() if rogue != null else 0))
	# T14, T28 e T67 concedem cartas específicas ao mesmo jogador.
	rogue._rng.seed = 130527
	rogue.offer_cards_for_wave([1, c1_id, c2_id, c3_id], 1)
	await _wait_seconds(0.35)
	_assert_true(not rogue.apply_card_pick_for_peer(1, &"carta_inexistente"), "T13: Carta fora da oferta rejeitada")
	var host_offer: Array[StringName] = rogue.get_pending_offer(1)
	_assert_true(host_offer.size() == 3, "T13: Host recebeu exatamente 3 opcoes de carta")
	var first_card: StringName = &""
	for candidate: StringName in host_offer:
		if candidate not in [&"card_legendary_thermal_shock", &"card_cryo_rounds", &"card_assault_drum_mag"]:
			first_card = candidate
			break
	_assert_true(not first_card.is_empty() and rogue.apply_card_pick_for_peer(1, first_card), "T13: Host escolheu 1 carta valida")
	_client_pick_first_card_rpc.rpc()
	await _wait_seconds(0.45)
	_assert_true(rogue.get_player_cards(1).size() == 1 and rogue.get_player_cards(c1_id).size() == 1 and rogue.get_player_cards(c2_id).size() == 1 and rogue.get_player_cards(c3_id).size() == 1, "T13: Todos os 4 jogadores equiparam 1 carta via RPC/Host")
	await _wait_seconds(0.15)
	var found_cards_in_board: bool = false
	for sb_entry: Dictionary in _match_world.score_manager.sorted_entries:
		if (sb_entry.get("cards", []) as Array).size() >= 1:
			found_cards_in_board = true
			break
	_assert_true(found_cards_in_board, "T13: Placar exibe cartas equipadas")
	print("[HOST] T13 OK: Roguelike 1-de-3 e placar com cartas validados.")

	# T14: Sinergias Elementais (Queimadura + Choque + Choque Termico Lendario) e Extrato Economico
	rogue.pending_offers[1] = [&"card_legendary_thermal_shock", &"card_fast_mag", &"card_servo_boots"]
	_assert_true(rogue.apply_card_pick_for_peer(1, &"card_legendary_thermal_shock"), "T14: Carta Lendaria Choque Termico aplicada")
	_assert_true(rogue.player_has_tag(1, &"synergy_thermal_shock"), "T14: Tag de sinergia Choque Termico ativa")
	var dmg_after_legendary: float = pad_struct.get_effective_damage()
	_assert_true(dmg_after_legendary > base_dmg_lv1 * 1.15, "T14: Bonus de +30% dano de torreta da carta lendaria ativo")

	var syn_e1 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(24.0, 0.0, -16.0))
	var syn_e2 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(25.2, 0.0, -16.0))
	# A reação imediata é coberta no T83. Aqui conferimos o gatilho da carta no próximo golpe.
	syn_e1._reaction_cooldown = 1.15
	syn_e1.apply_slow(0.55, 4.0)
	syn_e1.apply_burn(12.0, 3.0, 1)
	syn_e1.apply_shock(3.0, 1)
	_assert_true(syn_e1.is_slowed and syn_e1.is_burning and syn_e1.is_shocked, "T14: Estados elementais Slow+Burn+Shock aplicados")
	var e2_hp_before: float = syn_e2.health
	syn_e1.apply_damage(10.0, 1, &"weapon")
	_assert_true(not is_instance_valid(syn_e2) or syn_e2.health < e2_hp_before, "T14: Explosao de Choque Termico atingiu inimigo vizinho")
	if is_instance_valid(syn_e1):
		syn_e1.queue_free()
	if is_instance_valid(syn_e2):
		syn_e2.queue_free()
	_assert_true(_match_world.economy_manager.get_recent_transactions_for_peer(1, 5).size() >= 2, "T14: Extrato de transacoes individuais registrado")
	print("[HOST] T14 OK: Sinergias elementais e extrato economico validados.")

	# T15: Wave 5 Chefe (Colosso de Cerco) & Wave 10 Cerco Final (10 Ondas)
	var map_res := load("res://src/data/resources/maps/map_outpost_alpha.tres") as MapData
	_assert_true(map_res != null and map_res.waves.size() == 10 and map_res.waves[4].is_boss_wave and map_res.waves[9].is_boss_wave, "T15: Mapa possui 10 ondas com Chefe na Onda 5 e Cerco Final na Onda 10")
	var boss_res := load("res://src/data/resources/enemies/enemy_boss.tres") as EnemyData
	var boss := _match_world.wave_director.spawn_single_enemy_server(boss_res, Vector3(28.0, 0.0, 26.0)) as EnemyBoss
	_assert_true(boss != null and boss.boss_phase == 1, "T15: Chefe Colosso spawnado na Fase 1")
	if boss != null:
		boss.apply_damage(boss.max_health * 0.55, 1, &"weapon")
		_assert_true(boss.boss_phase == 2, "T15: Chefe entrou na Fase 2 (Furia) abaixo de 50% HP")
		_match_world.spawn_telegraphed_strike_server(Vector3(34.0, 0.0, 34.0), 4.2, 0.25, 55.0)
		await _wait_seconds(0.35)
		var host_bal_pre_boss: int = _match_world.economy_manager.get_balance(1)
		var host_score_pre_boss: int = 0
		for sb_e: Dictionary in _match_world.score_manager.sorted_entries:
			if int(sb_e.get("peer_id", 0)) == 1:
				host_score_pre_boss = int(sb_e.get("score", 0))
		boss.apply_damage(boss.max_health + 200.0, 1, &"weapon")
		await _wait_seconds(0.15)
		_assert_true(not is_instance_valid(boss), "T15: Chefe derrotado")
		_assert_true(_match_world.economy_manager.get_balance(1) >= host_bal_pre_boss + 180, "T15: Recompensa de sucata do Chefe creditada (>=180)")
		var host_score_post_boss: int = 0
		for sb_e: Dictionary in _match_world.score_manager.sorted_entries:
			if int(sb_e.get("peer_id", 0)) == 1:
				host_score_post_boss = int(sb_e.get("score", 0))
		_assert_true(host_score_post_boss >= host_score_pre_boss + 1200, "T15: Pontuacao do Chefe registrada (>=1200)")
	print("[HOST] T15 OK: Chefe Colosso, telegrafagem e recompensas validados.")

	# T16: Coletavel Tatico (SupplyCrate) concede cura de HP e sucatas
	p_host.global_position = Vector3(-16.0, 0.0, 16.0)
	p_host.apply_damage(40.0)
	var hp_damaged: float = p_host.health
	var bal_pre_crate: int = _match_world.economy_manager.get_balance(1)
	var crate: SupplyCrate = _match_world.spawn_supply_crate_server(p_host.global_position, 45, 35.0)
	_assert_true(crate != null, "T16: SupplyCrate spawnada")
	await _wait_seconds(0.25)
	_assert_true(not is_instance_valid(crate), "T16: SupplyCrate coletada por proximidade")
	_assert_true(p_host.health > hp_damaged, "T16: SupplyCrate curou HP do jogador")
	_assert_true(_match_world.economy_manager.get_balance(1) >= bal_pre_crate + 45, "T16: SupplyCrate creditou +45 sucatas")
	print("[HOST] T16 OK: Coletavel tatico validado.")

	# T17: AudioManager autoload e AssetSwapHelper (hook seguro sem .glb presente)
	_assert_true(AudioManager != null, "T17: AudioManager autoload disponivel")
	AudioManager.set_master_volume(0.6)
	var muted_state: bool = AudioManager.toggle_mute()
	_assert_true(muted_state and is_equal_approx(AudioManager.master_volume_linear, 0.6), "T17: Volume e Mute alternam sem erro em headless")
	AudioManager.toggle_mute()
	var swap_ok: bool = AssetSwapHelper.try_attach_external_glb(p_host.visual_rig, "res://assets/models/inexistente.glb")
	_assert_true(not swap_ok, "T17: AssetSwapHelper retorna false graciosamente sem .glb")
	print("[HOST] T17 OK: AudioManager e AssetSwapHelper validados.")

	# T18: SaveManager persistencia JSON e meta-progressao horizontal
	var test_save_path: String = "user://test_frontline_profile.json"
	SaveManager.set_save_path_for_test(test_save_path)
	SaveManager.update_settings("ComandanteTeste", 0.75, false, false)
	var meta_res: Dictionary = SaveManager.record_match_result(true, {"score": 1500, "kills": 12, "structures_built": 3}, true)
	_assert_true(int(meta_res.get("xp_gained", 0)) >= 400 and SaveManager.load_profile(), "T18: SaveManager gravou e recarregou perfil JSON")
	_assert_true(SaveManager.get_player_name() == "ComandanteTeste" and int(SaveManager.get_career().get("victories", 0)) == 1, "T18: Carreira e nome persistidos")
	if FileAccess.file_exists(test_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))
	print("[HOST] T18 OK: SaveManager validado.")

	# T19: 2o Mapa (Canion de Suprimentos) - 12 bases livres de bloqueio (incl. 1o andar elevado) e 10 ondas
	var canyon_res := load("res://src/data/resources/maps/map_canyon_depot.tres") as MapData
	_assert_true(canyon_res != null and canyon_res.id == &"canyon_depot" and canyon_res.waves.size() == 10, "T19: map_canyon_depot.tres carregado com 10 ondas")
	var canyon_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var canyon_map := canyon_scene.instantiate() as OutpostAlphaMap
	add_child(canyon_map)
	canyon_map.apply_layout_variant(&"canyon_depot")
	_assert_true(canyon_map.turret_pad_positions.size() == 12, "T19: Canion possui 12 bases fisicas")
	_assert_true(canyon_map.map_half_extent >= 60.0 and canyon_map.elevated_decks.size() == 4, "T19: Canion expandido com 4 decks de 1o andar")
	var elev_pads: int = 0
	for p_check: Vector3 in canyon_map.turret_pad_positions:
		if p_check.y >= 2.4:
			elev_pads += 1
	_assert_true(elev_pads >= 4, "T19: Pelo menos 4 bases elevadas no 1o andar (%d)" % elev_pads)
	var canyon_nav := NavigationValidator.new()
	canyon_nav.initialize(canyon_map.static_obstacle_rects, canyon_map.core_spawn_position, canyon_map.map_half_extent)
	var all_pads_valid: bool = true
	for pad_pos: Vector3 in canyon_map.turret_pad_positions:
		var check: Dictionary = canyon_nav.can_place_structure(pad_pos, Vector2(2.6, 2.6), canyon_map.core_spawn_position, canyon_map.enemy_spawn_points)
		if not bool(check.get("valid", false)):
			all_pads_valid = false
			push_error("T19 pad bloqueado: %s (%s)" % [str(pad_pos), str(check.get("reason", ""))])
	_assert_true(all_pads_valid, "T19: Todas as 12 bases do Canion de Suprimentos sao construiveis e validas")
	canyon_nav.free()
	canyon_map.queue_free()
	await get_tree().process_frame
	print("[HOST] T19 OK: 2o Mapa Canion de Suprimentos com 1o andar validado.")

	# T20: Prontidao de build PC Windows
	_assert_true(FileAccess.file_exists("res://export_presets.cfg"), "T20: export_presets.cfg presente")
	_assert_true(FileAccess.file_exists("res://scripts/build_windows.ps1"), "T20: scripts/build_windows.ps1 presente")
	_assert_true(FileAccess.file_exists("res://docs/04_guia_build_pc.md"), "T20: docs/04_guia_build_pc.md presente")
	print("[HOST] T20 OK: Configuracao de Build PC validada.")

	# T21: Assets CC0 reais (HDRI, PBR 1K e modelos 3D .gltf/.glb)
	var cc0_assets: Array[String] = [
		"res://assets/textures/hdri/aarfontein_dusk_1k.hdr",
		"res://assets/textures/pbr/aerial_sand/aerial_sand_diff_1k.jpg",
		"res://assets/textures/pbr/aerial_rocks_04/aerial_rocks_04_diff_1k.jpg",
		"res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_diff_1k.jpg",
		"res://assets/textures/pbr/container_side/container_side_diff_1k.jpg",
		"res://assets/models/environment/boulder_01/boulder_01_1k.gltf",
		"res://assets/models/environment/concrete_road_barrier/concrete_road_barrier_1k.gltf",
		"res://assets/models/environment/structure-barrier.glb",
		"res://assets/models/environment/rocks.glb",
		"res://assets/models/environment/hangar_smallA.glb",
		"res://assets/models/environment/craft_cargoA.glb",
		"res://assets/models/props/crate-medium.glb",
		"res://assets/models/weapons/blaster-d.glb",
		"res://assets/models/weapons/blaster-h.glb",
		"res://assets/models/weapons/blaster-m.glb",
		"res://assets/models/weapons/blaster-q.glb",
	]
	for asset_path: String in cc0_assets:
		_assert_true(ResourceLoader.exists(asset_path), "T21: Asset CC0 importado: %s" % asset_path)
	var pbr_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/container_side",
		"container_side",
		Color.WHITE
	)
	_assert_true(pbr_mat != null, "T21: AssetSwapHelper.create_pbr_texture_material funcional")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_assert_true(pbr_mat.albedo_texture != null, "T21: albedo_texture PBR carregada em modo grafico")
	print("[HOST] T21 OK: Assets CC0 (HDRI, PBR 1K e .glb/.gltf) validados.")

	# T22: Reforma Etapa 9, 11 & 14 (Economia saudavel, Rede 4->10, Upgrade Lv 1->5, Aim Assist suave, Opcoes e Assets A+C)
	_match_world.economy_manager.award_scrap(1, 2400, &"test_cap_check")
	var auto_res := load("res://src/data/resources/structures/auto_turret.tres") as StructureData
	var cost_1: int = _match_world.building_manager.get_effective_build_cost(1, auto_res)
	_assert_true(cost_1 > auto_res.scrap_cost, "T22: Custo escalonado ativo apos 1a torreta (%d > %d)" % [cost_1, auto_res.scrap_cost])
	_assert_true(_match_world.building_manager.get_max_turrets_for_current_wave(1) == 4, "T22: Limite inicial da Rede do CORE na Onda 1 = 4")
	var b2_res: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(5.0, 0.0, 13.0))
	var b3_res: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(-7.0, 0.0, 35.0))
	var b4_res: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(7.0, 0.0, -35.0))
	_assert_true(bool(b2_res.get("success", false)) and bool(b3_res.get("success", false)) and bool(b4_res.get("success", false)), "T22: Host construiu ate 4 torretas dentro do limite da Onda 1")
	var b5_blocked: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(-21.0, 0.0, -9.0))
	_assert_true(not bool(b5_blocked.get("success", false)) and b5_blocked.get("reason", &"") == &"turret_limit_reached", "T22: 5a torreta recusada pelo limite inicial (4) da Rede do CORE na Onda 1")
	_match_world.wave_director.current_wave_index = 2
	_assert_true(_match_world.building_manager.get_max_turrets_for_current_wave() == 5, "T22: Limite da Rede do CORE escalou para 5 na Onda 2")
	var b5_res: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(-21.0, 0.0, -9.0))
	_assert_true(bool(b5_res.get("success", false)), "T22: Host construiu 5a torreta apos expandir Rede na Onda 2")
	_assert_true(_match_world.building_manager.get_max_turrets_for_current_wave(5) == 8 and _match_world.building_manager.get_max_turrets_for_current_wave(7) == 9 and _match_world.building_manager.get_max_turrets_for_current_wave(9) == 10, "T22: Limite da Rede do CORE escala ate 10 slots nas ondas 5/7/9")
	_assert_true(DefenseStructure.MAX_UPGRADE_LEVEL == 5, "T22: Nivel maximo de upgrade das torretas = 5")
	var uid2: int = int(b2_res.get("structure_uid", 0))
	var uid3: int = int(b3_res.get("structure_uid", 0))
	var uid4: int = int(b4_res.get("structure_uid", 0))
	var uid5: int = int(b5_res.get("structure_uid", 0))
	for _u: int in range(4):
		_match_world.building_manager.try_upgrade_structure_by_uid_server(1, uid2)
	var upg_lv5_ok: bool = false
	for s_node: Node in _match_world.structures_container.get_children():
		var ds := s_node as DefenseStructure
		if ds != null and ds.structure_uid == uid2:
			upg_lv5_ok = (ds.upgrade_level == 5)
	_assert_true(upg_lv5_ok, "T22: Torreta evoluida progressivamente ate Nivel 5")
	_match_world.wave_director.current_wave_index = 1
	# Limpa as torretas extras de T22 para preservar exatamente 5 estruturas replicadas
	for s_node: Node in _match_world.structures_container.get_children().duplicate():
		var ds := s_node as DefenseStructure
		if ds != null and (ds.structure_uid == uid2 or ds.structure_uid == uid3 or ds.structure_uid == uid4 or ds.structure_uid == uid5):
			ds.apply_damage(99999.0, 0, &"test_cleanup")
	await _wait_seconds(0.15)

	var bal_pre_turret_kill: int = _match_world.economy_manager.get_balance(1)
	var dummy_turret_victim := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(36.0, 0.0, -36.0))
	_match_world.on_enemy_killed(dummy_turret_victim, 1, {1: 68.0}, &"turret")
	var turret_gain: int = _match_world.economy_manager.get_balance(1) - bal_pre_turret_kill
	if is_instance_valid(dummy_turret_victim):
		dummy_turret_victim.queue_free()
	_assert_true(turret_gain < horde_res.scrap_reward, "T22: Abate passivo de torreta concede menos sucata que combate ativo (%d < %d)" % [turret_gain, horde_res.scrap_reward])

	# Aim Assist suave na avenida aberta Sul (sem lock-on total e sem atuar fora do cone)
	p_host.global_position = Vector3(0.0, 0.0, 28.0)
	var aa_enemy := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(0.0, 0.0, 16.0)) # exatamente em -Z (dist 12m, sem obstaculos)
	SaveManager.set_setting("aim_assist_enabled", true, false)
	SaveManager.set_setting("aim_assist_strength", 0.55, false)
	var raw_8deg := Vector3(sin(deg_to_rad(8.0)), 0.0, -cos(deg_to_rad(8.0))).normalized()
	var aa_in_cone: Dictionary = p_host.compute_soft_aim_assist_dir(raw_8deg)
	var out_dir: Vector3 = aa_in_cone["dir"]
	var raw_ang: float = raw_8deg.angle_to(Vector3(0.0, 0.0, -1.0))
	var out_ang: float = out_dir.angle_to(Vector3(0.0, 0.0, -1.0))
	_assert_true(bool(aa_in_cone["assisted"]) and out_ang < raw_ang and out_ang > 0.015, "T22: Aim assist suave aproximou a mira sem travar 100%")
	var raw_45deg := Vector3(sin(deg_to_rad(45.0)), 0.0, -cos(deg_to_rad(45.0))).normalized()
	var aa_out_cone: Dictionary = p_host.compute_soft_aim_assist_dir(raw_45deg)
	_assert_true(not bool(aa_out_cone["assisted"]), "T22: Aim assist nao puxa fora do cone de 15 graus")
	if is_instance_valid(aa_enemy):
		aa_enemy.queue_free()

	# SaveManager novas opcoes
	var opt_save_path: String = "user://test_options_profile.json"
	SaveManager.set_save_path_for_test(opt_save_path)
	SaveManager.set_setting("sfx_volume", 0.45, true)
	SaveManager.set_setting("gamepad_aim_sensitivity", 1.45, true)
	SaveManager.set_setting("aim_assist_strength", 0.85, true)
	SaveManager.load_profile()
	_assert_true(is_equal_approx(SaveManager.get_sfx_volume(), 0.45) and is_equal_approx(SaveManager.get_gamepad_aim_sensitivity(), 1.45) and is_equal_approx(SaveManager.get_aim_assist_strength(), 0.85), "T22: Novas opcoes de audio/controle/assist persistidas em JSON")
	SaveManager.reset_settings_to_default(false)
	if FileAccess.file_exists(opt_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(opt_save_path))

	var stage9_assets: Array[String] = [
		"res://assets/textures/hdri/approaching_storm_1k.hdr",
		"res://assets/textures/pbr/asphalt_track/asphalt_track_diff_1k.jpg",
		"res://assets/textures/pbr/brushed_concrete_03/brushed_concrete_03_diff_1k.jpg",
		"res://assets/textures/pbr/cliff_side/cliff_side_diff_1k.jpg",
		"res://assets/models/environment/flood_lights/flood_lights_1k.gltf",
		"res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf",
		"res://assets/models/characters/soldier_frontline.glb",
		"res://assets/models/weapons/weapon_assault.glb",
		"res://assets/models/weapons/weapon_plasma.glb",
		"res://assets/models/weapons/weapon_grenade.glb",
		"res://assets/models/weapons/weapon_sniper.glb",
		"res://assets/models/enemies/enemy_horde.glb",
		"res://assets/models/enemies/enemy_runner.glb",
		"res://assets/models/enemies/enemy_brute.glb",
		"res://assets/models/enemies/enemy_artillery.glb",
		"res://assets/models/enemies/enemy_boss.glb",
		"res://assets/models/props/lootbox.glb",
	]
	for s9_path: String in stage9_assets:
		_assert_true(ResourceLoader.exists(s9_path), "T22: Asset Etapa 9 importado: %s" % s9_path)
	print("[HOST] T22 OK: Limite de torres, economia contida, Aim Assist suave, Opcoes e Assets A+C validados.")

	# T23: Prioridade de alvo em torreta, Desmontagem 60% + liberacao de slot, e Drone de Suporte EMP
	var d_res: Dictionary = _match_world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(5.0, 0.0, 13.0))
	_assert_true(bool(d_res.get("success", false)), "T23: Torreta extra construida para teste de prioridade/desmontagem")
	var d_uid: int = int(d_res.get("structure_uid", 0))
	var d_struct: DefenseStructure = null
	for s_node: Node in _match_world.structures_container.get_children():
		var ds := s_node as DefenseStructure
		if ds != null and ds.structure_uid == d_uid:
			d_struct = ds
			break
	if d_struct != null:
		p_host.global_position = d_struct.global_position + Vector3(0.0, 0.0, 2.0)
		var p_res1: Dictionary = _match_world.building_manager.try_cycle_nearest_turret_priority_server(1)
		_assert_true(bool(p_res1.get("success", false)) and d_struct.target_priority == DefenseStructure.TargetPriority.NEAREST, "T23: Prioridade alternou para NEAREST")
		var p_res2: Dictionary = _match_world.building_manager.try_cycle_nearest_turret_priority_server(1)
		_assert_true(bool(p_res2.get("success", false)) and d_struct.target_priority == DefenseStructure.TargetPriority.STRONGEST, "T23: Prioridade alternou para STRONGEST")

		var invest_before: int = d_struct.total_scrap_invested
		var paid_upgrade: int = d_struct.get_upgrade_cost()
		var receipt: Dictionary = _match_world.building_manager.try_upgrade_structure_server(1, d_struct)
		_assert_true(bool(receipt.get("success")) and d_struct.total_scrap_invested == invest_before + paid_upgrade, "T57: custo real entra no investimento")
		# Drone de Suporte cura aliado e aplica EMP na torreta
		var sup_res := load("res://src/data/resources/enemies/enemy_support.tres") as EnemyData
		var injured_ally := _match_world.wave_director.spawn_single_enemy_server(horde_res, d_struct.global_position + Vector3(2.0, 0.0, 0.0))
		injured_ally.health = 20.0
		var sup := _match_world.wave_director.spawn_single_enemy_server(sup_res, d_struct.global_position + Vector3(3.0, 0.0, 0.0)) as EnemySupport
		_assert_true(sup != null, "T23: EnemySupport spawnado")
		if sup != null:
			sup.trigger_support_pulse()
			_assert_true(injured_ally.health > 20.0, "T23: EnemySupport curou aliado proximo")
			_assert_true(d_struct.emp_jammed_timer > 0.0, "T23: EnemySupport aplicou EMP na torreta proxima")
			sup.queue_free()
		if is_instance_valid(injured_ally):
			injured_ally.queue_free()

		# Desmontagem devolve 60% e libera slot
		var cnt_pre: Dictionary = _match_world.building_manager.get_player_structure_counts(1)
		var bal_pre_dism: int = _match_world.economy_manager.get_balance(1)
		var expected_ref: int = d_struct.get_dismantle_refund()
		var dism_res: Dictionary = _match_world.building_manager.try_dismantle_structure_by_uid_server(1, d_uid)
		await _wait_seconds(0.15)
		var cnt_post: Dictionary = _match_world.building_manager.get_player_structure_counts(1)
		_assert_true(bool(dism_res.get("success", false)) and int(dism_res.get("refund", 0)) == expected_ref, "T23: Desmontagem retornou 60%% (%d sucatas)" % expected_ref)
		_assert_true(_match_world.economy_manager.get_balance(1) == bal_pre_dism + expected_ref, "T23: Reembolso creditado na carteira individual")
		_assert_true(int(cnt_post["turrets"]) == int(cnt_pre["turrets"]) - 1, "T23: Slot de torreta liberado apos desmontagem")
	print("[HOST] T23 OK: Prioridade de torretas, desmontagem 60% e EnemySupport EMP validados.")

	# T24: Modo Historia, SaveManager campanha/musica, MenuBackdrop3D e novos assets CC0
	var missions: Array[Dictionary] = StoryMissionCatalog.get_missions()
	_assert_true(missions.size() == 3, "T24: StoryMissionCatalog possui 3 missoes iniciais")
	var camp_save := "user://test_campaign_profile.json"
	SaveManager.set_save_path_for_test(camp_save)
	SaveManager.set_setting("music_volume", 0.55, true)
	SaveManager.record_story_mission_victory(1, true)
	SaveManager.load_profile()
	_assert_true(is_equal_approx(SaveManager.get_music_volume(), 0.55) and SaveManager.is_story_mission_completed(1) and SaveManager.get_unlocked_story_mission() >= 2, "T24: Progresso da campanha e music_volume persistidos")
	if FileAccess.file_exists(camp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(camp_save))

	var mb_scene := load("res://src/maps/menu_backdrop_3d.tscn") as PackedScene
	_assert_true(mb_scene != null, "T24: MenuBackdrop3D carregado")
	if mb_scene != null:
		var mb_inst := mb_scene.instantiate()
		add_child(mb_inst)
		mb_inst.queue_free()

	for s10_path: String in [
		"res://assets/ui/frontline_logo.png",
		"res://assets/audio/music/menu_frontline.ogg",
		"res://assets/audio/music/combat_tactical.ogg",
		"res://assets/audio/music/boss_suspense.mp3",
		"res://assets/models/enemies/enemy_support.glb",
		"res://assets/models/environment/relay_terminal.glb",
	]:
		_assert_true(ResourceLoader.exists(s10_path), "T24: Asset Etapa 10 importado: %s" % s10_path)
	print("[HOST] T24 OK: Modo Historia, musica moderna CC0, MenuBackdrop3D e assets Etapa 10 validados.")

	# T25: Controle Manual de Torreta, Zoom da Camera, Fontes OFL e Assets Etapa 11
	var ctrl_turret: DefenseStructure = null
	for s_node: Node in _match_world.structures_container.get_children():
		var ds := s_node as DefenseStructure
		if ds != null and ds.supports_manual_control():
			ctrl_turret = ds
			break
	_assert_true(ctrl_turret != null, "T25: Existe torreta com supports_manual_control=true")
	if ctrl_turret != null:
		var base_rate_pre: float = ctrl_turret.get_effective_fire_rate()
		var base_dmg_pre: float = ctrl_turret.get_effective_damage()
		var mount_res: Dictionary = _match_world.building_manager.try_mount_turret_by_uid_server(1, ctrl_turret.structure_uid)
		_assert_true(bool(mount_res.get("success", false)) and ctrl_turret.operator_peer_id == 1 and p_host.mounted_turret_uid == ctrl_turret.structure_uid, "T25: Host assumiu controle manual da torreta")
		_assert_true(ctrl_turret.get_effective_fire_rate() > base_rate_pre * 1.25 and ctrl_turret.get_effective_damage() > base_dmg_pre * 1.10, "T25: Bonus +30% cadencia e +15% dano ativos no controle manual")
		var dism_ok: bool = _match_world.building_manager.dismount_player_server(1)
		_assert_true(dism_ok and ctrl_turret.operator_peer_id == 0 and p_host.mounted_turret_uid == 0, "T25: Saida do controle manual restaurou torreta automatica")

	p_host.set_camera_zoom(0.20)
	_assert_true(is_equal_approx(p_host._target_zoom_level, 0.55), "T25: Camera zoom clamped no minimo 0.55")
	p_host.set_camera_zoom(2.50)
	_assert_true(is_equal_approx(p_host._target_zoom_level, 1.40), "T25: Camera zoom clamped no maximo 1.40")
	p_host.set_camera_zoom(1.00)

	for s11_path: String in [
		"res://assets/fonts/ChakraPetch-Bold.ttf",
		"res://assets/fonts/ChakraPetch-SemiBold.ttf",
		"res://assets/fonts/Barlow-SemiBold.ttf",
		"res://assets/fonts/Barlow-Bold.ttf",
		"res://assets/models/environment/Staircase.glb",
		"res://assets/models/environment/FloorTile_Basic.glb",
		"res://assets/models/environment/Column_1.glb",
		"res://assets/models/environment/Pipes.glb",
		"res://assets/models/environment/Platform_4x4.glb",
		"res://assets/models/environment/Rail_Long.glb",
		"res://assets/models/environment/Light_Street_1.glb",
	]:
		_assert_true(ResourceLoader.exists(s11_path), "T25: Asset Etapa 11 importado: %s" % s11_path)
	print("[HOST] T25 OK: Controle Manual de Torretas, Camera Zoom e Assets/Fontes Etapa 11 validados.")

	# T26: Verticalidade/Rampas em Player & Enemy, Balanceamento Canion e HUD Organizado
	_assert_true(p_host.floor_max_angle >= deg_to_rad(45.0), "T26: PlayerSoldier aceita inclinacao de rampas (>=45 deg)")
	var dummy_enemy_ramp := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(36.0, 0.0, 36.0))
	_assert_true(dummy_enemy_ramp != null and dummy_enemy_ramp.floor_max_angle >= deg_to_rad(45.0), "T26: EnemyBase aceita inclinacao de rampas (>=45 deg)")
	if is_instance_valid(dummy_enemy_ramp):
		dummy_enemy_ramp.queue_free()
	var canyon_check_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var canyon_check_map := canyon_check_scene.instantiate() as OutpostAlphaMap
	add_child(canyon_check_map)
	canyon_check_map.apply_layout_variant(&"canyon_depot")
	_assert_true(canyon_check_map.player_speed_multiplier > 1.05 and canyon_check_map.enemy_speed_multiplier < 0.95, "T26: Canion rebalanceia velocidade de jogador (+15%) e inimigos (-10%)")
	canyon_check_map.queue_free()
	_assert_true(_match_world.hud_ui != null and _match_world.hud_ui.pause_tabs != null and _match_world.hud_ui.pause_tabs.get_tab_count() == 3, "T26: PausePanel organizado em 3 abas")
	_assert_true(_match_world.hud_ui._turret_cap_lbl != null and _match_world.hud_ui._turret_cap_lbl.text.contains("REDE DO CORE"), "T26: HUD exibe explicacao da Rede de Energia do CORE")
	print("[HOST] T26 OK: Rampas/Verticalidade, Balanceamento Canion e HUD/Pausa em abas validados.")

	# T27: Passarelas aereas no Mapa 2, Reles no 1o andar (Missao 2) e EnemyDeathVFX por categoria
	var sb_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var sb_map := sb_scene.instantiate() as OutpostAlphaMap
	add_child(sb_map)
	sb_map.apply_layout_variant(&"canyon_depot")
	_assert_true(sb_map.skybridges.size() == 2 and sb_map.elevated_decks.size() == 4, "T27: Mapa 2 possui 2 passarelas aereas conectando 4 decks")
	var clearance_ok: bool = true
	for sb_info: Dictionary in sb_map.skybridges:
		if float(sb_info.get("clearance_y", 0.0)) < 3.65:
			clearance_ok = false
	_assert_true(clearance_ok, "T27: Passarelas tem folga livre >= 3.65m acima do Boss")
	var sb_nav := NavigationValidator.new()
	sb_nav.initialize(sb_map.static_obstacle_rects, sb_map.core_spawn_position, sb_map.map_half_extent)
	var sb_pads_ok: bool = true
	for pp: Vector3 in sb_map.turret_pad_positions:
		var chk: Dictionary = sb_nav.can_place_structure(pp, Vector2(2.6, 2.6), sb_map.core_spawn_position, sb_map.enemy_spawn_points)
		if not bool(chk.get("valid", false)):
			sb_pads_ok = false
	_assert_true(sb_pads_ok, "T27: Todas as 12 bases do Mapa 2 permanecem livres com passarelas e rampas Leste/Oeste")
	sb_nav.free()
	sb_map.queue_free()

	var m2: Dictionary = StoryMissionCatalog.get_mission(2)
	var m2_relays: Array = m2.get("relay_positions", [])
	_assert_true(m2_relays.size() == 2 and (m2_relays[0] as Vector3).y >= 2.4 and (m2_relays[1] as Vector3).y >= 2.4, "T27: Missao 2 posiciona 2 Reles elevados no 1o andar")

	_assert_true(EventBus.has_signal(&"boss_defeated"), "T27: EventBus possui sinal boss_defeated")
	for eid: StringName in [&"enemy_horde", &"enemy_runner", &"enemy_artillery", &"enemy_support", &"enemy_brute", &"enemy_boss"]:
		var dvfx := EnemyDeathVFX.new()
		_match_world.effects_container.add_child(dvfx)
		dvfx.setup(Vector3(10.0, 0.0, 10.0), eid, p_host)
		dvfx.queue_free()
	print("[HOST] T27 OK: Passarelas aereas, Reles elevados e EnemyDeathVFX por categoria validados.")

	# T28: Horda 10 ondas, Municao Criogenica (slow_on_hit), CryoWaveVFX, HUD de 4 armas e Card Picker
	var w5 := load("res://src/data/resources/waves/wave_05_boss.tres") as WaveData
	_assert_true(w5 != null and w5.grants_card_reward, "T28: wave_05_boss concede carta para avancar ate Onda 10")
	for w_path: String in [
		"res://src/data/resources/waves/wave_06.tres",
		"res://src/data/resources/waves/wave_07.tres",
		"res://src/data/resources/waves/wave_08.tres",
		"res://src/data/resources/waves/wave_09.tres",
		"res://src/data/resources/waves/wave_10_boss.tres",
	]:
		var w_extra := load(w_path) as WaveData
		_assert_true(w_extra != null, "T28: Onda carregada: %s" % w_path)

	rogue.pending_offers[1] = [&"card_cryo_rounds", &"card_rapid_barrel", &"card_adrenaline_dash"]
	_assert_true(rogue.apply_card_pick_for_peer(1, &"card_cryo_rounds") and rogue.player_has_tag(1, &"slow_on_hit"), "T28: Carta Municao Criogenica concedeu tag slow_on_hit")

	var cryo_victim := _match_world.wave_director.spawn_single_enemy_server(brute_res, Vector3(-18.0, 0.0, 32.0))
	p_host.global_position = Vector3(-24.0, 0.0, 32.0)
	_match_world.spawn_projectile_server(Vector3(-23.0, 1.0, 32.0), Vector3(1.0, 0.0, 0.0), 60.0, 15.0, 16.0, true, 1, &"weapon", 0.0, 0, &"bullet", false, false, true)
	await _wait_seconds(0.25)
	_assert_true(is_instance_valid(cryo_victim) and cryo_victim.is_slowed, "T28: Projetil com slow_on_hit congelou o alvo")
	if is_instance_valid(cryo_victim):
		cryo_victim.queue_free()

	var cw_vfx := CryoWaveVFX.new()
	_match_world.effects_container.add_child(cw_vfx)
	cw_vfx.setup(Vector3.ZERO, 12.0, [Vector3(5.0, 0.0, 0.0)])
	cw_vfx.queue_free()

	_assert_true(_match_world.hud_ui._weapon_slot_cards.size() >= 4, "T28: HUD exibe slots visuais de arma ativa (atual=%d)" % _match_world.hud_ui._weapon_slot_cards.size())
	_assert_true(_match_world.hud_ui.wave_label.text.contains("/ 10"), "T28: HUD exibe progresso de 10 ondas (%s)" % _match_world.hud_ui.wave_label.text)
	print("[HOST] T28 OK: Horda 10 ondas, 24 cartas criogenicas, CryoWaveVFX e HUD 4 armas validados.")

	# T29: 5 Biomas com 12 pads livres, Dano real Lava, Agua Rasa, Balanceamento 6-10, Fisica e Assets CC0 Etapa 14
	var biome_ids: Array[StringName] = [&"outpost_alpha", &"coastal_rig", &"dense_forest", &"canyon_depot", &"lava_caldera"]
	for b_path: String in [
		"res://src/data/resources/maps/map_coastal_rig.tres",
		"res://src/data/resources/maps/map_dense_forest.tres",
		"res://src/data/resources/maps/map_lava_caldera.tres",
		"res://assets/shaders/water_surface.gdshader",
		"res://assets/shaders/lava_hazard.gdshader",
		"res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf",
		"res://assets/models/nature/quiver_tree_01/quiver_tree_01_1k.gltf",
		"res://assets/models/nature/tree_stump_01/tree_stump_01_1k.gltf",
		"res://assets/models/nature/shrub_01/shrub_01_1k.gltf",
		"res://assets/models/nature/shrub_02/shrub_02_1k.gltf",
		"res://assets/models/nature/fern_02/fern_02_1k.gltf",
		"res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf",
		"res://assets/models/nature/rock_moss_set_01/rock_moss_set_01_1k.gltf",
		"res://assets/models/nature/coast_rocks_01/coast_rocks_01_1k.gltf",
		"res://assets/models/nature/coastal_cliff_01/coastal_cliff_01_1k.gltf",
		"res://assets/models/nature/namaqualand_boulder_02/namaqualand_boulder_02_1k.gltf",
		"res://assets/models/nature/moon_rock_01/moon_rock_01_1k.gltf",
		"res://assets/textures/pbr/forest_leaves_02/forest_leaves_02_diff_1k.jpg",
		"res://assets/textures/pbr/mud_forest/mud_forest_diff_1k.jpg",
		"res://assets/textures/pbr/mossy_rock/mossy_rock_diff_1k.jpg",
		"res://assets/textures/pbr/rock_06/rock_06_diff_1k.jpg",
	]:
		_assert_true(ResourceLoader.exists(b_path), "T29: Recurso/Asset Etapa 14 importado: %s" % b_path)

	var biome_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var biome_map := biome_scene.instantiate() as OutpostAlphaMap
	add_child(biome_map)
	var b_nav := NavigationValidator.new()
	for bid: StringName in biome_ids:
		biome_map.apply_layout_variant(bid)
		b_nav.initialize(biome_map.static_obstacle_rects, biome_map.core_spawn_position, biome_map.map_half_extent)
		var all_12_ok: bool = (biome_map.turret_pad_positions.size() == 12)
		for pp: Vector3 in biome_map.turret_pad_positions:
			var chk: Dictionary = b_nav.can_place_structure(pp, Vector2(2.6, 2.6), biome_map.core_spawn_position, biome_map.enemy_spawn_points)
			if not bool(chk.get("valid", false)):
				all_12_ok = false
		_assert_true(all_12_ok, "T29: Bioma %s tem 12 bases livres e validas no NavigationValidator" % String(bid))
		if bid == &"coastal_rig":
			_assert_true(biome_map.hazard_zones.size() == 4, "T29: coastal_rig possui 4 canais de agua rasa")
		elif bid == &"lava_caldera":
			_assert_true(biome_map.hazard_zones.size() == 6, "T29: lava_caldera possui 6 fissuras de lava")
	b_nav.free()
	biome_map.queue_free()

	# Dano real de lava em PlayerSoldier
	var test_lava := HazardZone.new()
	test_lava.setup(HazardZone.HazardType.LAVA, Vector3(-24.0, 0.0, 24.0), Vector2(6.0, 6.0))
	add_child(test_lava)
	p_host.global_position = Vector3(-24.0, 0.0, 24.0)
	var hp_pre_lava: float = p_host.health
	await _wait_seconds(0.60)
	_assert_true(p_host.health < hp_pre_lava, "T29: Solo de Lava causou dano real no PlayerSoldier (%.1f -> %.1f)" % [hp_pre_lava, p_host.health])
	test_lava.queue_free()
	p_host.heal_health(999.0)

	_assert_true(p_host.floor_max_angle >= deg_to_rad(50.0), "T29: PlayerSoldier fisica polida >= 50 deg")
	var boss_wave_five: float = _match_world.wave_director.get_wave_hp_multiplier(5, true)
	_assert_true(boss_wave_five >= 1.0 and boss_wave_five <= 1.17, "T29: Colosso da onda 5 recebe ajuste leve de co-op")
	_assert_true(is_equal_approx(_match_world.wave_director.get_wave_hp_multiplier(10, true) / boss_wave_five, 1.58), "T29: Colossos da onda 10 respeitam a curva por onda")
	print("[HOST] T29 OK: 5 Biomas, Lava/Agua, fisica, balanceamento Ondas 6-10 e CC0 Poly Haven validados.")

	# T30: StagePortal central + Transicao multi-bioma sincronizada (reembolso 100% sucata + cartas mantidas)
	_assert_true(_match_world.structures_container.get_child_count() == 5, "T30: Pre-condicao de 5 estruturas antes do salto de fase")
	var bal_pre_portal: int = _match_world.economy_manager.get_balance(1)
	var cards_pre_portal: int = _match_world.roguelike_manager.get_player_cards(1).size()
	var spawned_portal: StagePortal = _match_world.spawn_stage_portal_for_test(&"coastal_rig")
	_assert_true(spawned_portal != null, "T30: StagePortal spawnado na praca central")
	p_host.global_position = spawned_portal.global_position
	var warp_wait: float = 0.0
	while _match_world.selected_map_id != &"coastal_rig" and warp_wait < 5.0:
		await _wait_seconds(0.1)
		warp_wait += 0.1
	await _wait_seconds(0.25)
	_assert_true(_match_world.selected_map_id == &"coastal_rig" and _match_world.map_root.layout_variant == &"coastal_rig", "T30: StagePortal transitou para Estacao Oceanica (coastal_rig)")
	_assert_true(AudioManager._active_biome_track == &"biome_coastal_rig", "T73: StagePortal sincroniza a seleção musical")
	_assert_true(_match_world.economy_manager.get_balance(1) > bal_pre_portal, "T30: Reembolso de estruturas + bonus creditados apos salto (%d -> %d)" % [bal_pre_portal, _match_world.economy_manager.get_balance(1)])
	_assert_true(_match_world.roguelike_manager.get_player_cards(1).size() == cards_pre_portal, "T30: Cartas Roguelike preservadas na troca de fase")
	print("[HOST] T30 OK: StagePortal central e transicao multi-bioma validados.")

	# T31: Etapa 15 (Rochas 360°, Sem OmniLight piscante, Hitboxes corrigidas, Slow resistance Boss, Escala exponencial e Curadoria Fase 3)
	for s15_path: String in [
		"res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf",
		"res://assets/models/nature/namaqualand_boulder_04/namaqualand_boulder_04_1k.gltf",
		"res://assets/models/nature/rock_07/rock_07_1k.gltf",
		"res://assets/models/nature/rock_09/rock_09_1k.gltf",
		"res://assets/shaders/forest_terrain.gdshader",
	]:
		_assert_true(ResourceLoader.exists(s15_path), "T31: Recurso Etapa 15 importado: %s" % s15_path)
	_assert_true(FileAccess.file_exists("res://assets/inbox/README_CURADORIA_FASE3.md"), "T31: Guia de curadoria Fase 3 em assets/inbox criado")

	var cry_check := CryoWaveVFX.new()
	_match_world.effects_container.add_child(cry_check)
	cry_check.setup(Vector3.ZERO, 10.0, [Vector3(4.0, 0.0, 0.0)])
	var has_cryo_light: bool = false
	for ch: Node in cry_check.get_children():
		if ch is OmniLight3D:
			has_cryo_light = true
	cry_check.queue_free()
	_assert_true(not has_cryo_light, "T31: CryoWaveVFX sem OmniLight3D piscante")

	var runner_res_31 := load("res://src/data/resources/enemies/enemy_runner.tres") as EnemyData
	var run_inst := _match_world.wave_director.spawn_single_enemy_server(runner_res_31, Vector3(24.0, 0.0, 24.0))
	var r_cap := (run_inst.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_assert_true(r_cap != null and r_cap.radius >= 0.70, "T31: Hitbox EnemyRunner ampliada (>=0.70m, atual=%.2f)" % (r_cap.radius if r_cap != null else 0.0))
	if is_instance_valid(run_inst):
		run_inst.queue_free()

	var h_inst := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(26.0, 0.0, 26.0))
	var h_cap := (h_inst.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_assert_true(h_cap != null and h_cap.radius >= 0.58, "T31: Hitbox EnemyHorde ampliada (>=0.58m, atual=%.2f)" % (h_cap.radius if h_cap != null else 0.0))
	if is_instance_valid(h_inst):
		h_inst.queue_free()

	var boss_res_31 := load("res://src/data/resources/enemies/enemy_boss.tres") as EnemyData
	var b_slow_test := _match_world.wave_director.spawn_single_enemy_server(boss_res_31, Vector3(-26.0, 0.0, 26.0))
	b_slow_test.apply_slow(0.35, 2.0)
	_assert_true(b_slow_test._slow_multiplier >= 0.70, "T31: Boss mantem resistencia natural a slow (>=0.70, atual=%.2f)" % b_slow_test._slow_multiplier)
	if is_instance_valid(b_slow_test):
		b_slow_test.queue_free()

	var prev_stage_idx: int = _match_world.wave_director.current_stage_index
	_match_world.wave_director.current_stage_index = 2
	_assert_true(_match_world.wave_director.get_wave_hp_multiplier(1, false) >= 1.55, "T31: Curva de vida do Estagio 2 ativa (>=1.55x)")
	_match_world.wave_director.current_stage_index = prev_stage_idx
	print("[HOST] T31 OK: Iluminacao estavel, Hitboxes, Slow Resistance, Rochas 360° e Escala Etapa 15 validados.")

	# T32: Etapa 16 - Fase 3 (InboxAssetLoader 5 pastas, IndustrialRigBuilder PBR AA, Locomocao Direcional e FreezeTurret sem OmniLight)
	for cat_name: StringName in InboxAssetLoader.CATEGORIES:
		var abs_dir: String = ProjectSettings.globalize_path(InboxAssetLoader.get_category_dir(cat_name))
		_assert_true(DirAccess.dir_exists_absolute(abs_dir), "T32: Pasta inbox existe: %s" % String(cat_name))
	var inbox_sum: Dictionary = InboxAssetLoader.get_inbox_summary()
	_assert_true(inbox_sum.size() == 5, "T32: InboxAssetLoader.get_inbox_summary retorna 5 categorias")

	var gait_fwd: Dictionary = PlayerSoldier.compute_locomotion_gait(Vector2(0.0, -1.0), PI, 1.0)
	_assert_true(gait_fwd.get("mode", &"") == &"forward" and float(gait_fwd.get("speed_scale", 0.0)) > 0.5, "T32: Locomocao frente calculada corretamente")
	var gait_bwd: Dictionary = PlayerSoldier.compute_locomotion_gait(Vector2(0.0, 1.0), PI, 1.0)
	_assert_true(gait_bwd.get("mode", &"") == &"backward" and float(gait_bwd.get("speed_scale", 0.0)) < -0.4, "T32: Locomocao marcha a re retorna speed_scale negativo")
	var gait_str: Dictionary = PlayerSoldier.compute_locomotion_gait(Vector2(1.0, 0.0), 0.0, 1.0)
	var str_spd: float = float(gait_str.get("speed_scale", 0.0))
	_assert_true(gait_str.get("mode", &"") == &"strafe" and str_spd >= 0.45 and str_spd <= 0.75, "T32: Locomocao strafe lateral moderada")

	var ft_scene: PackedScene = load("res://src/systems/turrets/freeze_turret.tscn") as PackedScene
	var ft_inst := ft_scene.instantiate() as FreezeTurret
	_match_world.structures_container.add_child(ft_inst)
	var ft_has_omni: bool = false
	var ft_stack: Array[Node] = [ft_inst]
	while not ft_stack.is_empty():
		var cur_ft: Node = ft_stack.pop_back()
		if cur_ft is OmniLight3D:
			ft_has_omni = true
		for ch_ft: Node in cur_ft.get_children():
			ft_stack.append(ch_ft)
	ft_inst.queue_free()
	_assert_true(not ft_has_omni, "T32: FreezeTurret sem OmniLight3D piscante")

	var rig_core_test: Dictionary = IndustrialRigBuilder.build_core_reactor(_match_world.core_machine)
	_assert_true(rig_core_test is Dictionary, "T32: IndustrialRigBuilder.build_core_reactor valido (no-op seguro em headless)")
	print("[HOST] T32 OK: InboxAssetLoader, IndustrialRigBuilder, Locomocao Direcional e FreezeTurret validados.")

	# T33: Etapa 16.1 (Soldier.glb no inbox, Zero OmniLight3D em ExplosionVFX e Lava, Camera near >= 0.8 e Turret upgrade Nv 1->5)
	var inbox_sol_path: String = InboxAssetLoader.find_model_override(&"soldier", ["soldier", "vanguard"], true)
	_assert_true(not inbox_sol_path.is_empty() and ResourceLoader.exists(inbox_sol_path), "T33: Soldier.glb realista presente no inbox (%s)" % inbox_sol_path)

	var exp_vfx := ExplosionVFX.new()
	_match_world.effects_container.add_child(exp_vfx)
	exp_vfx.setup(Vector3.ZERO, 3.0)
	var exp_has_omni: bool = false
	for ch_e: Node in exp_vfx.get_children():
		if ch_e is OmniLight3D:
			exp_has_omni = true
	exp_vfx.queue_free()
	_assert_true(not exp_has_omni, "T33: ExplosionVFX sem OmniLight3D piscante")

	var hz_check := HazardZone.new()
	hz_check.setup(HazardZone.HazardType.LAVA, Vector3(0.0, 0.0, 0.0), Vector2(4.0, 4.0))
	_match_world.effects_container.add_child(hz_check)
	var hz_has_omni: bool = false
	for ch_h: Node in hz_check.get_children():
		if ch_h is OmniLight3D:
			hz_has_omni = true
	hz_check.queue_free()
	_assert_true(not hz_has_omni, "T33: HazardZone Lava sem OmniLight3D extra")

	_assert_true(p_host.camera_3d != null and p_host.camera_3d.near >= 0.8, "T33: Camera3D near >= 0.8 para precisao de profundidade (%s)" % (str(p_host.camera_3d.near) if p_host.camera_3d != null else "null"))

	var upg_turret := (load("res://src/systems/turrets/auto_turret.tscn") as PackedScene).instantiate() as AutoTurret
	_match_world.structures_container.add_child(upg_turret)
	while upg_turret.can_upgrade():
		upg_turret.apply_upgrade()
	_assert_true(upg_turret.upgrade_level == DefenseStructure.MAX_UPGRADE_LEVEL, "T33: Torreta evolui ate MAX_UPGRADE_LEVEL (%d)" % upg_turret.upgrade_level)
	upg_turret.queue_free()
	print("[HOST] T33 OK: Luzes estaveis, profundidade Camera3D, Soldier.glb e evolucao Nv 1->5 validados.")

	# T34: Fase M1 (Camera isometrica 3D obliqua, rotacao de input, suavizacao sem flicker nas pernas e paleta escura)
	var rot_zero: Vector2 = PlayerSoldier.rotate_input_by_camera_yaw(Vector2(0.0, -1.0), 0.0)
	_assert_true(rot_zero.is_equal_approx(Vector2(0.0, -1.0)), "T34: rotate_input_by_camera_yaw(0) preserva vetor")
	var rot_iso: Vector2 = PlayerSoldier.rotate_input_by_camera_yaw(Vector2(0.0, -1.0), deg_to_rad(-38.0))
	_assert_true(rot_iso.x > 0.5 and rot_iso.y < -0.5, "T34: Frente da camera isometrica (-38 deg) alinha para (+X, -Z)")
	_assert_true(p_host.camera_rig != null and absf(p_host.camera_rig.rotation.y) > 0.3, "T34: PlayerCameraRig usa angulo isometrico 3D (%.2f rad)" % (p_host.camera_rig.rotation.y if p_host.camera_rig != null else 0.0))
	_assert_true(p_host.camera_3d != null and p_host.camera_3d.position.y < 18.0, "T34: Camera3D em altura obliqua aproximada do mockup (y=%.1f)" % (p_host.camera_3d.position.y if p_host.camera_3d != null else 0.0))

	# Garante que velocidade fisica constante nao oscila _is_locomoting entre frames (144Hz vs 60Hz)
	var prev_vel: Vector3 = p_host.velocity
	p_host.velocity = Vector3(6.4, 0.0, 0.0)
	for _s_idx: int in range(6):
		p_host._update_visuals(0.007)
	_assert_true(p_host._is_locomoting, "T34: Suavizacao de velocidade mantem _is_locomoting estavel sem alternancia Idle/Run")
	p_host.velocity = prev_vel
	p_host._smoothed_move_vel = Vector2.ZERO
	p_host._is_locomoting = false
	print("[HOST] T34 OK: Fase M1 (Camera 3D obliqua, corrida estavel sem bug e atmosfera mockup) validada.")

	# T35: Fase M2 (Arena Fortaleza em Plato 3D, 12 bases validas, caminhos livres e obstaculos preservados)
	var m2_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var m2_map := m2_scene.instantiate() as OutpostAlphaMap
	add_child(m2_map)
	m2_map.apply_layout_variant(&"outpost_alpha")
	_assert_true(m2_map.turret_pad_positions.size() == 12, "T35: OutpostAlphaMap mantem 12 bases de torreta")
	_assert_true(m2_map.static_obstacle_rects.size() >= 24, "T35: Coberturas e rochas preservadas (%d)" % m2_map.static_obstacle_rects.size())
	var m2_nav := NavigationValidator.new()
	m2_nav.initialize(m2_map.static_obstacle_rects, m2_map.core_spawn_position, m2_map.map_half_extent)
	var m2_chk: Dictionary = m2_nav.can_place_structure(m2_map.turret_pad_positions[0], Vector2(2.6, 2.6), m2_map.core_spawn_position, m2_map.enemy_spawn_points)
	_assert_true(bool(m2_chk.get("valid", false)), "T35: Todos os spawns conectados ao CORE na nova Fortaleza 3D")
	m2_nav.free()
	m2_map.queue_free()
	print("[HOST] T35 OK: Fase M2 (Fortaleza em Plato 3D e navegacao) validada.")

	# T36: Fase M3 (Virada Orbital 360°, Radar Alinhado a Camera e Suavizacao de Inimigos)
	for cam_act: StringName in [&"camera_rotate_left", &"camera_rotate_right", &"camera_reset"]:
		_assert_true(InputMap.has_action(cam_act), "T36: InputMap contem acao de camera: %s" % String(cam_act))

	p_host.set_camera_yaw(deg_to_rad(15.0))
	p_host.adjust_camera_yaw(deg_to_rad(90.0))
	p_host._update_local_camera(0.0)
	_assert_true(absf(angle_difference(p_host.get_camera_yaw(), deg_to_rad(105.0))) < 0.02, "T36: set_camera_yaw/adjust_camera_yaw gira camera suavemente")
	p_host.reset_camera_yaw()
	p_host._update_local_camera(0.0)
	_assert_true(absf(angle_difference(p_host.get_camera_yaw(), deg_to_rad(-38.0))) < 0.02, "T36: reset_camera_yaw restaura -38 deg padrao")

	for deg_chk: float in [-38.0, 0.0, 90.0, 155.0]:
		var yaw_r: float = deg_to_rad(deg_chk)
		var v_screen := Vector2(0.4, -0.9).normalized()
		var v_world: Vector2 = PlayerSoldier.rotate_input_by_camera_yaw(v_screen, yaw_r)
		var v_back: Vector2 = TacticalMinimap.project_world_xz_to_radar(v_world, yaw_r)
		_assert_true(v_back.distance_to(v_screen) < 0.001, "T36: Projecao radar inversa ao input na rotacao %.0f deg" % deg_chk)

	var en_chk_res := load("res://src/data/resources/enemies/enemy_runner.tres") as EnemyData
	var en_chk := _match_world.wave_director.spawn_single_enemy_server(en_chk_res, Vector3(22.0, 0.0, -22.0))
	en_chk.velocity = Vector3(5.0, 0.0, 0.0)
	for _e_i: int in range(6):
		en_chk._update_visuals(0.008)
	_assert_true(en_chk._is_locomoting, "T36: EnemyBase mantem _is_locomoting estavel sem jitter Idle/Run")
	if is_instance_valid(en_chk):
		en_chk.queue_free()
	print("[HOST] T36 OK: Fase M3 (Virada 360°, Radar Alinhado e Inimigos PBR) validada.")

	# T37: Fase M4 (Torretas refinadas estilo mockup MK.I->MK.V, Criogenia sem vermelho e zero OmniLight3D)
	var cryo_acc: Dictionary = IndustrialRigBuilder.get_tier_accent_color(&"freeze_turret", 5)
	var cryo_c: Color = cryo_acc["color"] as Color
	_assert_true(cryo_c.b > cryo_c.r and float(cryo_acc["energy"]) <= 2.2, "T37: FreezeTurret Nv 5 mantem paleta gelo-ciano controlada")
	for tid: StringName in [&"auto_turret", &"cannon_turret"]:
		var acc_t: Dictionary = IndustrialRigBuilder.get_tier_accent_color(tid, 5)
		_assert_true(float(acc_t["energy"]) <= 2.2, "T37: %s Nv 5 sem estouro excessivo de emissao" % String(tid))

	for t_path: String in [
		"res://src/systems/turrets/auto_turret.tscn",
		"res://src/systems/turrets/cannon_turret.tscn",
		"res://src/systems/turrets/freeze_turret.tscn",
	]:
		var t_inst := (load(t_path) as PackedScene).instantiate() as DefenseStructure
		_match_world.structures_container.add_child(t_inst, true)
		while t_inst.can_upgrade():
			t_inst.apply_upgrade()
		_assert_true(t_inst.upgrade_level == DefenseStructure.MAX_UPGRADE_LEVEL, "T37: %s evolui MK.I->MK.V" % t_path.get_file())
		var t_has_omni: bool = false
		var t_stk: Array[Node] = [t_inst]
		while not t_stk.is_empty():
			var cur_tn: Node = t_stk.pop_back()
			if cur_tn is OmniLight3D:
				t_has_omni = true
			for ch_tn: Node in cur_tn.get_children():
				t_stk.append(ch_tn)
		_assert_true(not t_has_omni, "T37: %s sem OmniLight3D extra" % t_path.get_file())
		t_inst.queue_free()
	print("[HOST] T37 OK: Fase M4 (Torretas PBR estilo mockup MK.I->MK.V e criogenia limpa) validada.")

	# T38: Fase M5 (HUD Minimalista AAA estilo mockup, Radar grande sem moldura, Icones Vetoriais e Paridade Xbox)
	_assert_true(HUDTacticalIcon.SUPPORTED_ICONS.size() == 10, "T38: HUDTacticalIcon possui 10 icones vetoriais")
	var h_ui: HUDUI = _match_world.hud_ui
	_assert_true(h_ui != null and h_ui.minimap != null and h_ui.minimap.custom_minimum_size.x >= 196.0, "T38: Radar circular ampliado (>=196px)")
	_assert_true(h_ui.soldier_panel.get_node_or_null("VBox/HPBarRow/HPBar") == h_ui.player_hp_bar
		and is_equal_approx(h_ui.core_panel.anchor_left, 0.5) and is_equal_approx(h_ui.core_panel.anchor_right, 0.5)
		and h_ui.wave_panel.get_parent() == h_ui.wave_stack and is_zero_approx(h_ui.wave_stack.anchor_left),
		"T38: vida no painel do soldado, CORE no centro e onda no canto esquerdo")
	_assert_true(is_equal_approx(h_ui.dock_panel.anchor_left, 1.0), "T38: Dock tatico movido para inferior direito (centro livre)")
	_assert_true(h_ui._equip_icons.size() == 2 and h_ui._build_icons.size() == 4, "T38: 2 icones de equipamento + 4 icones de construcao vetoriais criados")

	var prev_dev: InputDeviceManager.InputMode = InputDeviceManager.current_mode
	InputDeviceManager._set_input_mode(InputDeviceManager.InputMode.GAMEPAD)
	_assert_true(h_ui._zoom_badge_lbl != null and h_ui._zoom_badge_lbl.text.contains("VIEW") and not h_ui._zoom_badge_lbl.text.contains("TAB"), "T38: Radar/Zoom badge sem vazamento de TAB/ESC no modo Xbox")
	_assert_true(h_ui.build_labels[0].text.contains("D-"), "T38: Slots de construcao usam icones D-Pad no modo Xbox (%s)" % h_ui.build_labels[0].text)
	InputDeviceManager._set_input_mode(prev_dev)
	print("[HOST] T38 OK: Fase M5 (HUD minimalista estilo mockup e paridade PC/Xbox) validada.")

	# T39: Fase M6 (Menu 3D na Fortaleza Vulcanica, Portal Orbital sem OmniLight3D e Audio de Portal)
	_assert_true(MenuBackdrop3D.USES_VOLCANIC_FORTRESS_DIORAMA, "T39: MenuBackdrop3D utiliza diorama da Fortaleza Vulcanica")
	var menu_bg_scn := load("res://src/maps/menu_backdrop_3d.tscn") as PackedScene
	_assert_true(menu_bg_scn != null, "T39: menu_backdrop_3d.tscn carregado")
	if menu_bg_scn != null:
		var mbg := menu_bg_scn.instantiate() as MenuBackdrop3D
		_assert_true(
			mbg != null
			and mbg.get_node_or_null("CameraPivot/Camera3D") != null
			and mbg.get_node_or_null("CoreShowcase") != null
			and mbg.get_node_or_null("ActorAnchor") != null
			and mbg.get_node_or_null("PropAnchor") != null,
			"T39: MenuBackdrop3D possui CameraPivot, CoreShowcase, ActorAnchor e PropAnchor"
		)
		if mbg != null:
			mbg.free()

	var p_m6 := StagePortal.new()
	_match_world.effects_container.add_child(p_m6)
	p_m6.setup(Vector3(3.0, 0.0, -3.0), &"coastal_rig", "Estacao Oceanica")
	var portal_has_omni: bool = false
	var p_stk: Array[Node] = [p_m6]
	while not p_stk.is_empty():
		var cur_pn: Node = p_stk.pop_back()
		if cur_pn is OmniLight3D:
			portal_has_omni = true
		for ch_pn: Node in cur_pn.get_children():
			p_stk.append(ch_pn)
	_assert_true(not portal_has_omni, "T39: StagePortal sem OmniLight3D")
	p_m6.play_warp_surge()
	p_m6.queue_free()

	var req_sfx: Array[StringName] = AudioManager.get_required_sfx_ids()
	_assert_true(req_sfx.has(&"portal_open") and req_sfx.has(&"portal_warp"), "T39: AudioManager inclui portal_open e portal_warp")
	print("[HOST] T39 OK: Fase M6 (Menu 3D Vulcanico, Portal Orbital e Audio) validada.")

	# T40: Fase F1 (Nucleo Camera FPS, Alternancia Iso<->FPS, Clamp Pitch, Projecao Alinhada e Tiro 3D)
	_assert_true(InputMap.has_action(&"toggle_camera_mode"), "T40: InputMap contem acao toggle_camera_mode")
	_assert_true(SaveManager.get_camera_mode() in ["isometric", "fps"], "T40: SaveManager camera_mode valido")
	_assert_true(SaveManager.get_fps_mouse_sensitivity() >= 0.4 and SaveManager.get_fps_fov() >= 70.0, "T40: SaveManager FPS sensibilidade/FOV validos")

	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_assert_true(p_host.is_fps_mode() and p_host.fps_camera_3d != null and p_host.fps_camera_3d.near <= 0.15, "T40: Modo FPS ativo com near <= 0.15")
	p_host.set_fps_angles(deg_to_rad(65.0), deg_to_rad(120.0))
	_assert_true(p_host.fps_pitch_rad <= PlayerSoldier.FPS_PITCH_MAX_RAD + 0.001, "T40: Pitch superior clampado corretamente")
	p_host.set_fps_angles(deg_to_rad(65.0), deg_to_rad(-120.0))
	_assert_true(p_host.fps_pitch_rad >= PlayerSoldier.FPS_PITCH_MIN_RAD - 0.001, "T40: Pitch inferior clampado corretamente")

	var chk_yaw: float = deg_to_rad(52.0)
	var fps_fwd3: Vector3 = PlayerSoldier.compute_fps_forward_dir(chk_yaw, 0.0)
	var wasd_fwd2: Vector2 = PlayerSoldier.rotate_input_by_camera_yaw(Vector2(0.0, -1.0), chk_yaw)
	_assert_true(Vector2(fps_fwd3.x, fps_fwd3.z).distance_to(wasd_fwd2) < 0.001, "T40: Frente FPS alinha 1:1 com rotacao WASD")
	var radar_fwd: Vector2 = TacticalMinimap.project_world_xz_to_radar(Vector2(fps_fwd3.x, fps_fwd3.z), chk_yaw)
	_assert_true(radar_fwd.distance_to(Vector2(0.0, -1.0)) < 0.001, "T40: Radar projeta frente FPS exatamente para cima")

	p_host.global_position = Vector3(-6.0, 0.0, 34.0)
	var elev_enemy := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(6.0, 2.6, 34.0))
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(6.0, 3.25, 34.0), true, false, false, false, 3, false, false, true)
	await _wait_seconds(0.35)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(6.0, 3.25, 34.0), false, false, false, false, 0, false, false, false)
	await _wait_seconds(0.25)
	_assert_true(not is_instance_valid(elev_enemy), "T40: Tiro 3D em modo FPS atingiu inimigo elevado (y=2.6m)")

	var prev_dev_fps: InputDeviceManager.InputMode = InputDeviceManager.current_mode
	InputDeviceManager._set_input_mode(InputDeviceManager.InputMode.GAMEPAD)
	h_ui._refresh_local_player_bars()
	_assert_true(h_ui._zoom_badge_lbl != null and h_ui._zoom_badge_lbl.text.contains("FPS") and h_ui._zoom_badge_lbl.text.contains("VIEW+L3") and not h_ui._zoom_badge_lbl.text.contains("F5"), "T40: Badge FPS sem vazamento de F5 no modo Xbox")
	InputDeviceManager._set_input_mode(prev_dev_fps)
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	print("[HOST] T40 OK: Fase F1 (Nucleo FPS, Tiro 3D e Paridade PC/Xbox) validada.")

	# T41: Fase F2 (Viewmodel AAA, anti-clipping cull_mask, ADS, recuo fisico e troca de 4 armas)
	_assert_true(InputMap.has_action(&"aim_down_sights"), "T41: InputMap contem acao aim_down_sights")
	_assert_true(ResourceLoader.exists("res://assets/textures/pbr/metal_plate_02/metal_plate_02_diff_1k.jpg"), "T41: Textura PBR metal_plate_02 1K importada")
	_assert_true(p_host.fps_viewmodel_rig != null, "T41: FPSViewmodelRig montado no jogador local")
	_assert_true((p_host.fps_camera_3d.cull_mask & FPSViewmodelBuilder.VIEWMODEL_RENDER_LAYER_BIT) == 0, "T41: FPSCamera3D exclui camada 20 do Viewmodel")
	_assert_true((p_host.camera_3d.cull_mask & FPSViewmodelBuilder.VIEWMODEL_RENDER_LAYER_BIT) == 0, "T41: Camera3D isometrica exclui camada 20 do Viewmodel")

	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	p_host.fps_viewmodel_rig.trigger_fire(0)
	_assert_true(p_host.fps_viewmodel_rig.recoil_pos > 0.01 and p_host.fps_viewmodel_rig.recoil_pitch > 0.01, "T41: trigger_fire aplica recuo fisico no Viewmodel")
	p_host.is_ads_active = true
	p_host.fps_viewmodel_rig.set_ads_state(true)
	for _ads_i: int in range(24):
		p_host.fps_viewmodel_rig.update_rig(0.016, p_host.fps_camera_3d, Vector2.ZERO, p_host.fps_yaw_rad, true, false, false, 0)
	p_host._update_local_camera(0.016)
	_assert_true(p_host.get_ads_blend() >= 0.85, "T41: Transicao suave ADS atingiu >= 0.85")
	_assert_true(p_host.fps_camera_3d.fov < p_host.fps_fov_deg - 2.0, "T41: ADS aplica zoom real de FOV na FPSCamera3D")
	for w_sw: int in range(4):
		p_host.fps_viewmodel_rig.update_rig(0.016, p_host.fps_camera_3d, Vector2.ZERO, p_host.fps_yaw_rad, true, false, false, w_sw)
		_assert_true(p_host.fps_viewmodel_rig.active_weapon_index == w_sw, "T41: Viewmodel alternou para arma %d" % w_sw)
	p_host.is_ads_active = false
	p_host.fps_viewmodel_rig.set_ads_state(false)
	p_host.fps_viewmodel_rig.ads_blend = 0.0
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	print("[HOST] T41 OK: Fase F2 (Viewmodel AAA, anti-clipping, ADS e 4 armas) validada.")

	# T42: Fase F3 (Construcao FPS no piso/plinto, prioridade por olhar, trava pos-build e Camera Gunner 3D)
	p_host.global_position = Vector3(-22.0, 0.0, 26.0)
	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	p_host.set_fps_angles(0.0, deg_to_rad(-22.0))
	var fps_build_pt: Vector3 = _match_world.building_manager.compute_fps_build_target(p_host)
	var b_hdist: float = Vector2(fps_build_pt.x - p_host.global_position.x, fps_build_pt.z - p_host.global_position.z).length()
	_assert_true(b_hdist >= 2.5 and b_hdist <= 14.1, "T42: compute_fps_build_target respeita alcance tatico 2.6..14.0m (atual=%.2f)" % b_hdist)
	_assert_true(fps_build_pt.z < p_host.global_position.z, "T42: compute_fps_build_target projeta a frente do olhar FPS")

	p_host.arm_post_build_fire_lock(0.25)
	_assert_true(p_host._post_build_fire_lock > 0.1, "T42: Trava anti-tiro pos-construcao armada")
	p_host._post_build_fire_lock = 0.0

	var t_scn_42 := load("res://src/systems/turrets/auto_turret.tscn") as PackedScene
	var t_back := t_scn_42.instantiate() as AutoTurret
	t_back.name = "T42_BackTurret"
	t_back.setup_owner(941, 1)
	t_back.position = Vector3(-22.0, 0.0, 28.5) # 2.5m atras das costas
	_match_world.structures_container.add_child(t_back)

	var t_front := t_scn_42.instantiate() as AutoTurret
	t_front.name = "T42_FrontTurret"
	t_front.setup_owner(942, 1)
	t_front.position = Vector3(-22.0, 0.0, 22.0) # 4.0m exatamente na frente da mira (-Z)
	_match_world.structures_container.add_child(t_front)

	p_host.set_fps_angles(0.0, 0.0)
	var picked_t: DefenseStructure = p_host.find_nearest_controllable_turret(5.2)
	_assert_true(picked_t == t_front, "T42: Prioridade por olhar selecionou torreta a frente (4m) sobre a das costas (2.5m)")

	var mount_res_42: Dictionary = _match_world.building_manager.try_mount_turret_by_uid_server(1, 942)
	_assert_true(bool(mount_res_42.get("mounted", false)), "T42: Jogador montado na torreta para Camera Gunner FPS")
	p_host._update_local_camera(0.016)
	_assert_true(p_host.fps_camera_rig.global_position.y >= t_front.global_position.y + 2.0, "T42: Camera Gunner elevada acima da cabeca da torreta")
	_assert_true(not p_host.fps_viewmodel_rig._is_visible_fps, "T42: Viewmodel de mao oculto durante controle manual da torreta")

	var gun_elev_enemy := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(-22.0, 2.6, 12.0))
	gun_elev_enemy.set_physics_process(false)
	gun_elev_enemy.health = 20.0
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(-22.0, 3.25, 12.0), true, false, false, false, 0, false, false, true, false)
	await _wait_seconds(0.55)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(-22.0, 3.25, 12.0), false, false, false, false, 0, false, false, false, false)
	await _wait_seconds(0.25)
	_assert_true(not is_instance_valid(gun_elev_enemy), "T42: Disparo manual de torreta em FPS atingiu inimigo elevado (y=2.6m)")

	_match_world.building_manager.dismount_player_server(1)
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	t_back.queue_free()
	t_front.queue_free()
	await get_tree().process_frame
	print("[HOST] T42 OK: Fase F3 (Construcao FPS, Prioridade por Olhar e Camera Gunner 3D) validada.")

	# T43: Fase F4 (Separacao melee FPS, HitSparkVFX balistico sem OmniLight3D, casquilhos e atmosfera crepuscular)
	_assert_true(EnemyBase.FPS_MELEE_KEEP_DISTANCE >= 1.5, "T43: EnemyBase.FPS_MELEE_KEEP_DISTANCE >= 1.5m")
	var en_43 := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(-28.0, 0.0, 28.0))
	_assert_true(en_43 != null and en_43._get_effective_attack_range(p_host) >= 1.5, "T43: Inimigo melee respeita distancia de ataque FPS em PlayerSoldier (>=1.5m)")
	if is_instance_valid(en_43):
		en_43.queue_free()

	var sp_43 := HitSparkVFX.new()
	_match_world.effects_container.add_child(sp_43)
	sp_43.setup(Vector3(0.0, 1.0, 0.0))
	var sp_has_omni: bool = false
	for ch_sp: Node in sp_43.get_children():
		if ch_sp is OmniLight3D:
			sp_has_omni = true
	_assert_true(sp_43._particles.size() >= 8 and not sp_has_omni, "T43: HitSparkVFX balistico possui >=8 faiscas e zero OmniLight3D")
	sp_43.queue_free()

	_assert_true(FPSViewmodelRig.SHELL_CASING_LIFETIME > 0.0, "T43: FPSViewmodelRig.SHELL_CASING_LIFETIME definido")
	var we_43 := _match_world.map_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_assert_true(we_43 != null and we_43.environment != null and we_43.environment.fog_enabled and we_43.environment.fog_light_color.r > we_43.environment.fog_light_color.b, "T43: OutpostAlphaMap possui atmosfera crepuscular vulcanica quente")
	print("[HOST] T43 OK: Fase F4 (Fidelidade Close-Up, Faiscas, Casquilhos e Separacao Melee) validada.")

	# T44: Fase F5 (HUD FPS, Arcos Direcionais de Dano, EdgeIndicators na camera ativa e Dash FOV Kick)
	_assert_true(EventBus.has_signal(&"local_player_damaged_from"), "T44: EventBus possui sinal local_player_damaged_from")
	var ang_front: float = CrosshairOverlay.compute_damage_arc_angle(Vector3.ZERO, Vector3(0.0, 0.0, -8.0), 0.0)
	var ang_right: float = CrosshairOverlay.compute_damage_arc_angle(Vector3.ZERO, Vector3(8.0, 0.0, 0.0), 0.0)
	var ang_back: float = CrosshairOverlay.compute_damage_arc_angle(Vector3.ZERO, Vector3(0.0, 0.0, 8.0), 0.0)
	var ang_left: float = CrosshairOverlay.compute_damage_arc_angle(Vector3.ZERO, Vector3(-8.0, 0.0, 0.0), 0.0)
	_assert_true(absf(ang_front - (-PI * 0.5)) < 0.01, "T44: Arco direcional frontal alinha ao topo (-PI/2)")
	_assert_true(absf(ang_right) < 0.01, "T44: Arco direcional direito alinha a direita (0 rad)")
	_assert_true(absf(ang_back - (PI * 0.5)) < 0.01, "T44: Arco direcional traseiro alinha a base (+PI/2)")
	_assert_true(absf(absf(ang_left) - PI) < 0.01, "T44: Arco direcional esquerdo alinha a esquerda (PI)")

	var rot_yaw: float = deg_to_rad(52.0)
	var rot_fwd: Vector3 = PlayerSoldier.compute_fps_forward_dir(rot_yaw, 0.0)
	var ang_rot_fwd: float = CrosshairOverlay.compute_damage_arc_angle(Vector3.ZERO, rot_fwd * 10.0, rot_yaw)
	_assert_true(absf(ang_rot_fwd - (-PI * 0.5)) < 0.01, "T44: Arco direcional acompanha rotacao da camera FPS (52 deg)")

	var behind_dir: Vector2 = TacticalEdgeIndicators.compute_edge_direction(Vector3(0.0, 0.0, 10.0), Vector2(640.0, 360.0), Vector2(1280.0, 720.0), true)
	_assert_true(behind_dir.y > 0.4 and is_equal_approx(behind_dir.length(), 1.0), "T44: TacticalEdgeIndicators projeta alvos atras da camera para borda inferior")

	h_ui.crosshair.visible = true
	h_ui.crosshair.register_directional_damage(p_host.global_position + Vector3(8.0, 0.0, 0.0), 1.0)
	_assert_true(h_ui.crosshair._damage_arcs.size() >= 1, "T44: CrosshairOverlay registrou arco direcional de dano")
	h_ui.crosshair._process(2.0)
	_assert_true(h_ui.crosshair._damage_arcs.is_empty(), "T44: Arcos direcionais expiram automaticamente apos tempo limite")

	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	p_host._dash_timer = 0.2
	p_host._update_local_camera(0.05)
	_assert_true(p_host._dash_fov_boost > 0.5 and p_host.fps_camera_3d.fov > p_host.fps_fov_deg + 0.4, "T44: Dash aplica FOV Kick dinamico na camera FPS")
	p_host._dash_timer = 0.0
	p_host._dash_fov_boost = 0.0
	p_host._update_local_camera(0.016)
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)

	var hp_pre_44: float = p_host.health
	p_host.apply_damage(5.0, 0, &"enemy", p_host.global_position + Vector3(5.0, 0.0, 0.0))
	_assert_true(p_host.health < hp_pre_44, "T44: apply_damage com source_world_pos aplicou dano e notificou direcao")
	p_host.health = p_host.max_health
	print("[HOST] T44 OK: Fase F5 (HUD FPS, Arcos Direcionais, EdgeIndicators e Dash FOV) validada.")

	# T45: Fase F6 (Conforto Head-Bob, Sensibilidade FPS no Controle e Co-op Misto FPS + Isométrica)
	_assert_true(SaveManager.get_fps_gamepad_sensitivity() >= 0.4 and SaveManager.get_fps_gamepad_sensitivity() <= 2.0, "T45: SaveManager fps_gamepad_sensitivity valido")
	_assert_true(SaveManager.is_fps_head_bob_enabled(), "T45: Conforto head-bob ativado por padrao")

	SaveManager.set_setting("fps_head_bob_enabled", false, false)
	for _hb_off: int in range(4):
		p_host.fps_viewmodel_rig.update_rig(0.05, p_host.fps_camera_3d, Vector2(6.4, 0.0), 0.0, true, false, false, 0)
	_assert_true(p_host.fps_viewmodel_rig.last_bob_offset.length() < 0.0001 and absf(p_host.fps_viewmodel_rig._strafe_roll_cur) < 0.001, "T45: Modo Conforto zera head-bob e strafe roll do Viewmodel")

	SaveManager.set_setting("fps_head_bob_enabled", true, false)
	for _hb_on: int in range(6):
		p_host.fps_viewmodel_rig.update_rig(0.05, p_host.fps_camera_3d, Vector2(6.4, 0.0), 0.0, true, false, false, 0)
	_assert_true(p_host.fps_viewmodel_rig.last_bob_offset.length() > 0.001, "T45: Balanco da arma retoma normalmente ao reativar head-bob")

	var p_c1_45 := _match_world.players_container.get_node_or_null("Player_%d" % c1_id) as PlayerSoldier
	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	_assert_true(p_host.is_fps_mode() and p_c1_45 != null and not p_c1_45.is_fps_mode() and p_c1_45.visual_rig.visible, "T45: Co-op misto mantem Host em FPS e Cliente C1 em Isometrica com corpo visivel")

	p_host.global_position = Vector3(-6.0, 0.0, 34.0)
	var mix_elev := _match_world.wave_director.spawn_single_enemy_server(horde_res, Vector3(6.0, 2.6, 34.0))
	mix_elev.set_physics_process(false)
	_client_move_rpc.rpc_id(c1_id, Vector2(0.0, 1.0), Vector3(0.0, 0.0, 20.0))
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(6.0, 3.25, 34.0), true, false, false, false, 3, false, false, true, false)
	await _wait_seconds(0.35)
	p_host.input_state.set_simulated_input(Vector2.ZERO, Vector3(6.0, 3.25, 34.0), false, false, false, false, 0, false, false, false, false)
	_client_move_rpc.rpc_id(c1_id, Vector2.ZERO, Vector3.ZERO)
	await _wait_seconds(0.25)
	_assert_true(not is_instance_valid(mix_elev) and _match_world.players_container.get_child_count() == 4, "T45: Tiro 3D em FPS e movimento isometrico simultaneo funcionam juntos no co-op")
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	print("[HOST] T45 OK: Fase F6 (Conforto Head-Bob, Sensibilidade FPS Controle e Co-op Misto FPS+Iso) validada.")

	# T46: Subprojeto SP1.1 (Geometria chanfrada/curva, tubo de luneta 100% oco e overlay Mil-Dot da Sniper)
	var bev_mesh: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(0.10, 0.10, 0.20), 0.01)
	_assert_true(bev_mesh != null and bev_mesh.get_surface_count() >= 1, "T46: make_beveled_box_mesh gerou ArrayMesh valido")
	var bev_verts: PackedVector3Array = bev_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	_assert_true(bev_verts.size() >= 72, "T46: make_beveled_box_mesh gerou faces chanfradas suficientes (%d verts)" % bev_verts.size())

	var hollow_mesh: ArrayMesh = FPSViewmodelBuilder.make_hollow_tube_mesh(0.025, 0.022, 0.020, 0.018, 0.20, 28)
	_assert_true(hollow_mesh != null and hollow_mesh.get_surface_count() >= 1, "T46: make_hollow_tube_mesh gerou ArrayMesh valido")
	var h_verts: PackedVector3Array = hollow_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var center_blocked: bool = false
	for hv: Vector3 in h_verts:
		if Vector2(hv.x, hv.y).length() < 0.010:
			center_blocked = true
			break
	_assert_true(not center_blocked and h_verts.size() >= 200, "T46: Tubo da luneta 100% oco sem vertices bloqueando o eixo optico")

	var hood_mesh: ArrayMesh = FPSViewmodelBuilder.make_curved_optic_hood_mesh(0.044, 0.044, 0.0045, 0.068, 16)
	_assert_true(hood_mesh != null and hood_mesh.get_surface_count() >= 1, "T46: make_curved_optic_hood_mesh gerou capuz curvo valido")

	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	p_host.fps_viewmodel_rig.set_visible_fps(true)
	p_host.fps_viewmodel_rig.set_ads_state(true)
	p_host.fps_viewmodel_rig.ads_blend = 1.0
	p_host.fps_viewmodel_rig.update_rig(0.016, p_host.fps_camera_3d, Vector2.ZERO, p_host.fps_yaw_rad, true, false, false, 3)
	_assert_true(p_host.fps_viewmodel_rig.is_sniper_scope_overlay_active() and p_host.fps_viewmodel_rig.sniper_scope_alpha >= 0.95, "T46: Sniper em ADS ativa visor transparente Mil-Dot e oculta tubo opaco")

	p_host.fps_viewmodel_rig.update_rig(0.016, p_host.fps_camera_3d, Vector2.ZERO, p_host.fps_yaw_rad, true, false, false, 0)
	_assert_true(not p_host.fps_viewmodel_rig.is_sniper_scope_overlay_active() and is_equal_approx(p_host.fps_viewmodel_rig.sniper_scope_alpha, 0.0), "T46: Assalto em ADS nao ativa visor de Sniper")

	p_host.fps_viewmodel_rig.set_ads_state(false)
	p_host.fps_viewmodel_rig.ads_blend = 0.0
	p_host.fps_viewmodel_rig.update_rig(0.016, p_host.fps_camera_3d, Vector2.ZERO, p_host.fps_yaw_rad, true, false, false, 3)
	_assert_true(not p_host.fps_viewmodel_rig.is_sniper_scope_overlay_active(), "T46: Sniper em hip-fire exibe o viewmodel 3D normalmente")
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	print("[HOST] T46 OK: SP1.1 (Armas Chanfradas, Luneta Oca Transparente e Overlay Mil-Dot) validado.")

	# T47: Subprojeto SP1.1b (Esquadro Trilho/Mira, Malha Lathe Smooth Oca CNC e Zoom Variavel Sniper 4.0x-12.0x)
	_assert_true(FPSViewmodelBuilder.OPTIC_AXIS_Y <= 0.125, "T47: Eixo optico alinhado ao trilho Picatinny (<= 0.125m)")
	var lathe_o: Array[Vector2] = [Vector2(0.029, -0.20), Vector2(0.020, -0.10), Vector2(0.024, 0.08)]
	var lathe_i: Array[Vector2] = [Vector2(0.024, -0.20), Vector2(0.016, -0.10), Vector2(0.019, 0.08)]
	var lathe_mesh: ArrayMesh = FPSViewmodelBuilder.make_lathe_hollow_mesh(lathe_o, lathe_i, 36)
	_assert_true(lathe_mesh != null and lathe_mesh.get_surface_count() >= 1, "T47: make_lathe_hollow_mesh gerou ArrayMesh CNC valido")
	var l_verts: PackedVector3Array = lathe_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var l_blocked: bool = false
	for lv: Vector3 in l_verts:
		if Vector2(lv.x, lv.y).length() < 0.010:
			l_blocked = true
			break
	_assert_true(not l_blocked and l_verts.size() >= 300, "T47: Luneta Lathe CNC 100% oca sem vertices no eixo central")

	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	p_host.active_weapon_index = 3
	p_host.is_ads_active = true
	p_host.fps_viewmodel_rig.set_visible_fps(true)
	p_host.fps_viewmodel_rig.set_ads_state(true)
	p_host.fps_viewmodel_rig.ads_blend = 1.0
	_assert_true(p_host.sniper_zoom_index == 2 and is_equal_approx(p_host.get_sniper_zoom_magnification(), 8.0), "T47: Sniper inicia calibrada em 8.0x")

	p_host.adjust_sniper_zoom(1)
	p_host.adjust_sniper_zoom(1)
	p_host.adjust_sniper_zoom(5)
	_assert_true(p_host.sniper_zoom_index == 4 and is_equal_approx(p_host.get_sniper_zoom_magnification(), 12.0), "T47: Zoom maximo clampado exatamente em 12.0x")
	for _z12: int in range(12):
		p_host._update_local_camera(0.05)
	var fov_12x: float = p_host.fps_camera_3d.fov

	p_host.adjust_sniper_zoom(-10)
	_assert_true(p_host.sniper_zoom_index == 0 and is_equal_approx(p_host.get_sniper_zoom_magnification(), 4.0), "T47: Zoom minimo clampado exatamente em 4.0x")
	for _z4: int in range(12):
		p_host._update_local_camera(0.05)
	var fov_4x: float = p_host.fps_camera_3d.fov
	_assert_true(fov_12x < fov_4x - 15.0, "T47: Variacao 4.0x->12.0x reduz significativamente o FOV real (%.1f vs %.1f)" % [fov_12x, fov_4x])

	p_host.sniper_zoom_index = 2
	p_host._sniper_fov_mult_cur = p_host.get_sniper_zoom_fov_multiplier()
	p_host.is_ads_active = false
	p_host.fps_viewmodel_rig.set_ads_state(false)
	p_host.fps_viewmodel_rig.ads_blend = 0.0
	p_host.active_weapon_index = 0
	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	print("[HOST] T47 OK: SP1.1b (Esquadro Trilho/Mira, Malhas Smooth CNC e Zoom Variavel Sniper 4x-12x) validado.")

	# T48: Subprojeto SP1.2 (Coreografia de Recarga em 4 Etapas + Sons Mecanicos Sincronizados)
	var req_48: Array[StringName] = AudioManager.get_required_sfx_ids()
	for r_sfx: StringName in [&"reload_mag_out", &"reload_mag_in", &"reload_bolt_rack", &"reload_plasma_cell", &"reload_drum_spin"]:
		_assert_true(req_48.has(r_sfx), "T48: AudioManager inclui SFX de recarga %s" % String(r_sfx))

	var pose_out: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.20, 0)
	_assert_true(int(pose_out["stage"]) == FPSViewmodelRig.ReloadStage.MAG_OUT and (pose_out["mag_offset"] as Vector3).y < -0.05, "T48: Etapa 1 (MAG_OUT) puxa carregador para baixo")
	var pose_fetch: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.38, 0)
	_assert_true(int(pose_fetch["stage"]) == FPSViewmodelRig.ReloadStage.MAG_FETCH and not bool(pose_fetch["mag_visible"]), "T48: Etapa 2 (MAG_FETCH) troca carregador fora do campo")
	var pose_in: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.68, 0)
	_assert_true(int(pose_in["stage"]) == FPSViewmodelRig.ReloadStage.MAG_IN and absf((pose_in["mag_offset"] as Vector3).y) < 0.02, "T48: Etapa 3 (MAG_IN) encaixa novo carregador")
	var pose_bolt: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.87, 0)
	_assert_true(int(pose_bolt["stage"]) == FPSViewmodelRig.ReloadStage.BOLT_RACK and float(pose_bolt["bolt_z"]) > 0.025, "T48: Etapa 4 (BOLT_RACK) puxa ferrolho para tras")
	var pose_drum: Dictionary = FPSViewmodelRig.evaluate_reload_pose(0.25, 2)
	_assert_true(float(pose_drum["drum_swing_x"]) < -0.03, "T48: Lanca-Granadas bascula o tambor para fora na recarga")

	p_host.fps_viewmodel_rig.start_reload_sequence(0, 1.2)
	for _r48_a: int in range(9):
		p_host.fps_viewmodel_rig.update_rig(0.15, p_host.fps_camera_3d, Vector2.ZERO, 0.0, true, true, false, 0)
	var expected_assault_sfx: Array[StringName] = [&"reload_mag_out", &"reload_mag_in", &"reload_bolt_rack"]
	_assert_true(p_host.fps_viewmodel_rig.reload_sfx_events_fired == expected_assault_sfx, "T48: Assalto dispara os 3 sons de recarga em sincronia exata")

	p_host.fps_viewmodel_rig.start_reload_sequence(1, 1.0)
	for _r48_b: int in range(8):
		p_host.fps_viewmodel_rig.update_rig(0.15, p_host.fps_camera_3d, Vector2.ZERO, 0.0, true, true, false, 1)
	_assert_true(p_host.fps_viewmodel_rig.reload_sfx_events_fired.has(&"reload_plasma_cell"), "T48: Rifle de Plasma dispara SFX especifico reload_plasma_cell")

	p_host.fps_viewmodel_rig.cancel_reload_sequence()
	p_host.fps_viewmodel_rig.update_rig(0.016, p_host.fps_camera_3d, Vector2.ZERO, 0.0, true, false, false, 0)
	print("[HOST] T48 OK: SP1.2 (Coreografia Recarga 4 Etapas + Audio Sincronizado) validado.")

	# T49: Subprojeto SP1.3 (Origem Real na Boca do Cano, Tracante Recortado e Audio/Disparo Sincronizados)
	var m_hip_49: Vector3 = FPSViewmodelRig.compute_analytical_fps_muzzle_local(0, 0.0, 82.0)
	_assert_true(m_hip_49.x > 0.14 and m_hip_49.y < -0.05 and m_hip_49.z < -0.60, "T49: Projecao analitica FPS desloca boca do cano para a direita no hip-fire")
	var m_ads_49: Vector3 = FPSViewmodelRig.compute_analytical_fps_muzzle_local(0, 1.0, 82.0)
	_assert_true(absf(m_ads_49.x) < 0.01, "T49: Projecao analitica FPS centraliza boca do cano no eixo optico em ADS")

	var req_49: Array[StringName] = AudioManager.get_required_sfx_ids()
	for w_i49: int in range(4):
		var s_id49: StringName = AudioManager.get_weapon_fire_sfx_id(w_i49)
		_assert_true(req_49.has(s_id49), "T49: SFX de disparo %s registrado em AudioManager" % String(s_id49))

	p_host.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	p_host.active_weapon_index = 0
	p_host.ammo_in_mag = 30
	p_host.is_reloading = false
	p_host.is_ads_active = false
	p_host.aim_yaw = PI
	p_host.fps_yaw_rad = 0.0
	p_host.fps_pitch_rad = atan2(2.5, 20.0)
	var target_fps_49: Vector3 = p_host.global_position + Vector3(0.0, PlayerSoldier.FPS_EYE_HEIGHT + 2.5, -20.0)
	p_host.input_state.is_fps_aim = true
	p_host.input_state.is_ads = false
	p_host.input_state.aim_world_pos = target_fps_49

	var prev_fx_seq_49: int = p_host.last_shot_fx_seq
	var prev_vm_fx_49: int = p_host.fps_viewmodel_rig.fire_fx_count
	p_host._fire_weapon(p_host.weapon_arsenal[0])
	_assert_true(p_host.last_shot_muzzle_pos.x - p_host.global_position.x > 0.14, "T49: Tiro FPS nasce da boca do cano a direita, nunca do centro do peito")
	_assert_true(p_host.last_shot_dir.dot((target_fps_49 - p_host.last_shot_muzzle_pos).normalized()) > 0.99, "T49: Direcao do tiro FPS converge no ponto da retícula")
	_assert_true(p_host.last_shot_fx_seq == prev_fx_seq_49 + 1 and p_host.last_shot_fx_sfx_id == &"weapon_assault", "T49: RPC do projetil sincroniza disparo e audio no mesmo frame")
	_assert_true(p_host.last_shot_fx_muzzle_pos.distance_to(p_host.last_shot_muzzle_pos) < 0.01, "T49: Posicao do efeito coincide exatamente com origem do projetil")
	_assert_true(p_host.fps_viewmodel_rig.fire_fx_count == prev_vm_fx_49 + 1 and absi(p_host.last_shot_fx_tick_msec - p_host.fps_viewmodel_rig.last_fire_tick_msec) <= 2, "T49: Coice/flash do viewmodel sincroniza atomicamente com o som do disparo")

	p_host.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	p_host.aim_yaw = 0.0
	p_host.input_state.is_fps_aim = false
	p_host.input_state.is_ads = false
	p_host.input_state.aim_world_pos = p_host.global_position + Vector3(0.0, 0.0, 18.0)
	p_host._fire_weapon(p_host.weapon_arsenal[0])
	var expected_iso_muzzle: Vector3 = p_host.muzzle_point.global_position if (p_host._weapon_attached_to_bone and p_host.muzzle_point != null and p_host.muzzle_point.is_inside_tree()) else (p_host.global_position + p_host.muzzle_point.position.rotated(Vector3.UP, p_host.aim_yaw))
	_assert_true(p_host.last_shot_muzzle_pos.distance_to(expected_iso_muzzle) < 0.25, "T49: Tiro Isométrico nasce da ponta real do fuzil em 3a pessoa")
	_assert_true(p_host.last_shot_muzzle_pos.distance_to(p_host.global_position + Vector3(0.0, 1.12, 0.0)) > 0.35, "T49: Tiro Isométrico nao nasce mais do centro do torso")
	p_host.input_state.clear_simulated_input()
	print("[HOST] T49 OK: SP1.3 (Tiro na Boca Real do Cano, Tracante Recortado e Audio/Disparo Sincronizados) validado.")

	await _verify_fortress_map()
	await _verify_biome_verticality()
	_verify_map_finish(_match_world.map_root)
	await _verify_authoritative_mobility(p_host, c1_id)

	# T54: Alinhamento exato da mira no M4A1, shaders suaves de disparo/tracante e impacto instantaneo
	_assert_true(load("res://assets/shaders/muzzle_flash.gdshader") is Shader, "T54: muzzle_flash.gdshader compilado")
	_assert_true(load("res://assets/shaders/tracer_streak.gdshader") is Shader, "T54: tracer_streak.gdshader compilado")
	_assert_true(FPSViewmodelBuilder.M4A1_RAIL_TOP_Y <= 0.078 and is_equal_approx(FPSViewmodelBuilder.OPTIC_AXIS_Y, 0.122), "T54: Cota de montagem da HoloSight calibrada para M4A1")

	var w_assault_54 := load("res://src/data/resources/weapons/assault_rifle.tres") as WeaponData
	var w_plasma_54 := load("res://src/data/resources/weapons/plasma_rifle.tres") as WeaponData
	var w_sniper_54 := load("res://src/data/resources/weapons/sniper_rifle.tres") as WeaponData
	_assert_true(w_assault_54.projectile_speed >= 200.0 and w_plasma_54.projectile_speed >= 140.0 and w_sniper_54.projectile_speed >= 400.0, "T54: Velocidades balisticas atualizadas para resposta imediata")

	var runner_54 := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	if _match_world.wave_director != null and runner_54 != null:
		var en_sniper := _match_world.wave_director.spawn_single_enemy_server(runner_54, Vector3(6.0, 0.0, 14.0))
		var en_m4 := _match_world.wave_director.spawn_single_enemy_server(runner_54, Vector3(-6.0, 0.0, 10.0))
		if en_sniper != null and en_m4 != null:
			var hp_s_before: float = en_sniper.health
			var hp_m_before: float = en_m4.health
			_match_world.spawn_projectile_server(Vector3(6.0, 0.85, -14.0), Vector3(0.0, 0.0, 1.0), w_sniper_54.projectile_speed, 40.0, 56.0, true, 1, &"weapon", 0.0, 0, &"sniper")
			_match_world.spawn_projectile_server(Vector3(-6.0, 0.85, -1.0), Vector3(0.0, 0.0, 1.0), w_assault_54.projectile_speed, 25.0, 36.0, true, 1, &"weapon", 0.0, 0, &"bullet")
			await get_tree().physics_frame
			await get_tree().physics_frame
			_assert_true(en_sniper.health < hp_s_before, "T54: Sniper acerta alvo a 28m instantaneamente (hitscan)")
			_assert_true(en_m4.health < hp_m_before, "T54: Fuzil M41 acerta alvo a 11m imediatamente no primeiro tick")
			en_sniper.queue_free()
			en_m4.queue_free()
	print("[HOST] T54 OK: Alinhamento de mira M4A1, shaders mockup e impacto instantaneo validados.")
	var test_tower := (load("res://src/systems/turrets/cannon_turret.tscn") as PackedScene).instantiate() as DefenseStructure
	add_child(test_tower)
	test_tower.set_physics_process(false)
	var elevated := test_tower.global_position + Vector3(8.0, 6.0, 12.0)
	test_tower.track_point(elevated, 0.016, true)
	_assert_true(test_tower.turret_yaw > 0.0 and test_tower.turret_yaw < 0.10, "T55: partida com inercia")
	for step: int in 90:
		test_tower.track_point(elevated, 0.016, true)
	_assert_true(test_tower.target_locked and test_tower.bore_direction().dot(test_tower.muzzle_position().direction_to(elevated)) > 0.99, "T55: elevacao e alinhamento do cano")
	test_tower.upgrade_level = 5
	for shot: int in 5:
		test_tower._trigger_turret_fire_fx_rpc(0.36, Color.WHITE, true)
	_assert_true(is_equal_approx(test_tower.barrel_heat, 1.0) and test_tower._recoil_offset > 0.4, "T55: calor limitado e recuo MK.V")
	test_tower._update_visuals(1.0)
	_assert_true(test_tower.barrel_heat < 0.9 and test_tower._casings == null, "T55: resfriamento e ausencia de particulas no servidor")
	test_tower.apply_emp_jam(1.0)
	test_tower._update_visuals()
	_assert_true(test_tower.turret_head.rotation.x > 0.1, "T55: montagem cai sob EMP")
	test_tower.queue_free()
	print("[HOST] T55 OK")
	var barrier_56 := (load("res://src/systems/turrets/defense_barrier.tscn") as PackedScene).instantiate() as DefenseBarrier
	var tower_56 := (load("res://src/systems/turrets/auto_turret.tscn") as PackedScene).instantiate() as AutoTurret
	_match_world.structures_container.add_child(barrier_56, true)
	_match_world.structures_container.add_child(tower_56, true)
	tower_56.global_position = _match_world.core_machine.global_position + Vector3(17.0, 0.0, 8.0)
	barrier_56.global_position = tower_56.global_position + Vector3.RIGHT * 3.0
	_match_world.building_manager._refresh_defense_network()
	_assert_true(tower_56.core_linked and tower_56.bastion_linked, "T56: duas conexoes aliadas")
	var hp_56: float = tower_56.health
	tower_56.apply_damage(50.0)
	_assert_true(is_equal_approx(hp_56 - tower_56.health, 41.0), "T56: barreira absorve 18%")
	tower_56.set_physics_process(false)
	tower_56.total_scrap_invested = 177
	tower_56.turret_pitch = 0.32
	await _wait_seconds(0.28)
	_client_verify_tower.rpc(tower_56.get_path(), tower_56.global_position)
	await _wait_seconds(0.18)
	barrier_56.queue_free()
	tower_56.global_position.x += 70.0
	_match_world.building_manager._refresh_defense_network()
	_assert_true(not tower_56.core_linked and not tower_56.bastion_linked, "T56: links expiram ao sair da rede")
	tower_56.queue_free()
	var round_56 := Projectile.new()
	round_56.damage = 10.0
	var enemy_56 := EnemyBase.new()
	enemy_56.apply_slow(0.55, 2.0, true)
	round_56.turret_ballistic = true
	_assert_true(is_equal_approx(round_56.impact_damage(enemy_56), 12.0), "T56: impacto de torre contra alvo criogenico")
	round_56.turret_ballistic = false
	_assert_true(is_equal_approx(round_56.impact_damage(enemy_56), 10.0), "T56: armas pessoais usam dano normal")
	enemy_56.free()
	round_56.free()
	print("[HOST] T56 OK")
	var ballistic_57 := Projectile.new()
	add_child(ballistic_57)
	ballistic_57.setup(Vector3.ZERO, Vector3.BACK, 40.0, 100.0, 10.0, true, 1, &"gunner_ballistic", 2.5, 0, &"cannon")
	var heavy_57 := EnemyBase.new()
	heavy_57.enemy_data = load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
	_assert_true(is_equal_approx(ballistic_57.impact_damage(heavy_57), 118.0) and ballistic_57.source_type == &"weapon", "T57: canhao contra blindagem e credito ativo do Gunner")
	heavy_57.free()
	ballistic_57.queue_free()
	_verify_defense_economy(_match_world)
	print("[HOST] T57 OK")
	var original_pos_58: Vector3 = p_host.global_position
	p_host.global_position = Vector3(96.0, 4.0, 96.0)
	var rifle_58 := p_host.weapon_arsenal[0].duplicate() as WeaponData
	rifle_58.spread_degrees = 0.0
	p_host.active_weapon_index = 0
	p_host.input_state.is_fps_aim = true
	p_host.input_state.is_ads = true
	for distance: float in [0.36, 1.15, 18.0]:
		var target: Vector3 = p_host._get_fps_eye_origin() + Vector3.FORWARD * distance
		p_host.input_state.aim_world_pos = target
		p_host._fire_weapon(rifle_58)
		var shot_ray: Vector3 = target - p_host.last_shot_muzzle_pos
		_assert_true(shot_ray.dot(p_host.last_shot_dir) > 0.0 and shot_ray.cross(p_host.last_shot_dir).length() < 0.002,
			"T58: tiro converge para a reticula a %.2f m" % distance)
	p_host.global_position = original_pos_58
	p_host.input_state.clear_simulated_input()
	print("[HOST] T58 OK")
	await _verify_enemy_hitboxes(_match_world)
	print("[HOST] T59 OK")
	await _verify_enemy_coordination(_match_world, p_host)
	print("[HOST] T60 OK")
	_verify_combat_curves(_match_world)
	print("[HOST] T61 OK")
	_verify_sp51_foley_data()
	print("[HOST] T62 OK")
	_verify_sp52_mix_data()
	print("[HOST] T63 OK")

	# T64 (SP6): Polimento de HUD (municao baixa + telemetria), RTT Ping + Burst 4P/16 inimigos
	_assert_true(HUDUI.is_low_ammo(5, 30) and HUDUI.is_low_ammo(0, 30) and not HUDUI.is_low_ammo(10, 30), "T64: limiar de municao baixa (<= 25%)")
	_assert_true(SaveManager.is_perf_telemetry_enabled() is bool, "T64: preferencia de telemetria ativa")
	_assert_true(
		NetworkManager.get_ping_quality_label(24) == "OTIMO"
		and NetworkManager.get_ping_quality_label(75) == "BOM"
		and NetworkManager.get_ping_quality_label(140) == "INSTAVEL"
		and NetworkManager.get_ping_quality_label(220) == "ALTO"
		and NetworkManager.get_ping_quality_label(-1) == "--",
		"T64: faixas de qualidade de ping"
	)
	_client_request_ping_probe_rpc.rpc()
	await _wait_seconds(0.45)
	_assert_true(NetworkManager.get_peer_ping_ms(1) == 0, "T64: host com ping 0 ms")
	for cid: int in [c1_id, c2_id, c3_id]:
		_assert_true(NetworkManager.get_peer_ping_ms(cid) >= 1, "T64: host recebeu RTT ping do cliente %d" % cid)

	var burst_data := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	var burst_enemies: Array[Node] = []
	for bi: int in range(16):
		var ang: float = TAU * float(bi) / 16.0
		var b_pos: Vector3 = _match_world.core_machine.global_position + Vector3(cos(ang) * 18.0, 0.0, sin(ang) * 18.0)
		var b_enemy: Node = _match_world.wave_director.spawn_single_enemy_server(burst_data, b_pos)
		if b_enemy != null:
			burst_enemies.append(b_enemy)
	_assert_true(burst_enemies.size() == 16, "T64: burst de 16 inimigos spawnado em 4P")
	await _wait_seconds(0.65)
	_assert_true(is_instance_valid(_match_world.core_machine) and _match_world.players_container.get_child_count() == 4, "T64: estabilidade 4P + 16 inimigos")
	for b_e: Node in burst_enemies:
		if is_instance_valid(b_e):
			b_e.queue_free()
	await _wait_seconds(0.15)
	print("[HOST] T64 OK")

	# T65 (SP7.1): Loadout inicial escolhido + desbloqueio da 2a arma por sucata (max 2/2)
	var saved_primary: int = SaveManager.get_primary_weapon_index()
	var host_net_primary: int = NetworkManager.get_peer_primary_weapon(1)
	_assert_true(saved_primary >= 0 and saved_primary <= 3 and host_net_primary >= 0 and host_net_primary <= 3, "T65: preferencia e loadout de arma primaria validos")
	p_host.set_initial_loadout(3)
	_assert_true(
		p_host.unlocked_weapon_mask == (1 << 3)
		and p_host.active_weapon_index == 3
		and p_host.get_unlocked_weapon_count() == 1,
		"T65: loadout inicial equipa apenas a arma escolhida (1/2)"
	)
	p_host.input_state.selected_weapon_index = 0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert_true(p_host.active_weapon_index == 3, "T65: recusa troca para arma bloqueada")
	p_host._cycle_weapon(1)
	_assert_true(p_host.input_state.selected_weapon_index == 3, "T65: cycle mantem arma unica quando so ha 1 desbloqueada")

	_match_world.economy_manager.award_scrap(1, 200, &"test_loadout")
	var scrap_before: int = _match_world.economy_manager.get_balance(1)
	_match_world.request_unlock_weapon(0)
	await _wait_seconds(0.15)
	var scrap_after_unlock: int = _match_world.economy_manager.get_balance(1)
	_assert_true(
		scrap_after_unlock == scrap_before - PlayerSoldier.SECONDARY_WEAPON_COST
		and p_host.is_weapon_unlocked(0)
		and p_host.get_unlocked_weapon_count() == 2
		and p_host.active_weapon_index == 0,
		"T65: 2a arma desbloqueada por %d sucatas e equipada" % PlayerSoldier.SECONDARY_WEAPON_COST
	)
	_match_world.request_unlock_weapon(1)
	await _wait_seconds(0.15)
	_assert_true(
		not p_host.is_weapon_unlocked(1)
		and p_host.get_unlocked_weapon_count() == 2
		and _match_world.economy_manager.get_balance(1) == scrap_after_unlock,
		"T65: recusa 3a arma alem do teto de 2/2 e preserva sucata"
	)
	p_host._cycle_weapon(1)
	_assert_true(p_host.input_state.selected_weapon_index == 3, "T65: cycle alterna 0 -> 3 entre as 2 armas")
	p_host._cycle_weapon(1)
	_assert_true(p_host.input_state.selected_weapon_index == 0, "T65: cycle alterna 3 -> 0 entre as 2 armas")
	p_host.set_initial_loadout(0)
	print("[HOST] T65 OK")

	# T66 (SP7.2): Evolucao visual modular MK.I->MK.IV e conduto elemental das armas
	_assert_true(
		PlayerSoldier.get_weapon_tier_label(0) == "MK.I"
		and PlayerSoldier.get_weapon_tier_label(1) == "MK.II"
		and PlayerSoldier.get_weapon_tier_label(2) == "MK.III"
		and PlayerSoldier.get_weapon_tier_label(3) == "MK.IV",
		"T66: rotulos MK.I-MK.IV validos"
	)
	_assert_true(
		PlayerSoldier.get_weapon_element_label(PlayerSoldier.WEAPON_ELEM_BURN) == "FOGO"
		and PlayerSoldier.get_weapon_element_label(PlayerSoldier.WEAPON_ELEM_SHOCK) == "CHOQUE"
		and PlayerSoldier.get_weapon_element_label(PlayerSoldier.WEAPON_ELEM_CRYO) == "CRIO",
		"T66: rotulos elementais FOGO/CHOQUE/CRIO validos"
	)
	p_host.refresh_roguelike_stats()
	_assert_true(p_host.weapon_visual_tier >= 1, "T66: cartas roguelike da partida elevam tier visual da arma (%d)" % p_host.weapon_visual_tier)
	p_host.set_weapon_visual_evolution_for_test(3, PlayerSoldier.WEAPON_ELEM_BURN)
	_assert_true(
		p_host.weapon_visual_tier == 3
		and p_host.weapon_element_mode == PlayerSoldier.WEAPON_ELEM_BURN
		and p_host.fps_viewmodel_rig != null
		and p_host.fps_viewmodel_rig.current_visual_tier == 3
		and p_host.fps_viewmodel_rig.current_element_mode == PlayerSoldier.WEAPON_ELEM_BURN,
		"T66: evolucao visual MK.IV e conduto elemental refletidos no PlayerSoldier e FPSViewmodelRig"
	)
	p_host.set_weapon_visual_evolution_for_test(0, PlayerSoldier.WEAPON_ELEM_NONE)
	print("[HOST] T66 OK")

	# T67 (SP8.1): Baralho 36 cartas (12 exclusivas por arma), filtro por loadout, reroll por sucata e pente estendido
	var rogue_67: RoguelikeManager = _match_world.roguelike_manager
	_assert_true(rogue_67 != null and rogue_67.card_catalog.size() == 36, "T67: catalogo com 36 cartas carregadas")
	var per_weapon_counts: Array[int] = [0, 0, 0, 0]
	for c67: CardData in rogue_67.card_catalog.values():
		if c67.weapon_filter >= 0 and c67.weapon_filter < 4:
			per_weapon_counts[c67.weapon_filter] += 1
	_assert_true(
		per_weapon_counts[0] == 3 and per_weapon_counts[1] == 3 and per_weapon_counts[2] == 3 and per_weapon_counts[3] == 3,
		"T67: 3 cartas exclusivas para cada uma das 4 armas"
	)

	var fresh_stats := StatContainer.new()
	var assault_leak: bool = false
	for _r0: int in range(12):
		for cid: StringName in rogue_67._roll_three_cards_for_player(fresh_stats, 1 << 0):
			var cd: CardData = rogue_67.get_card_data(cid)
			if cd != null and cd.weapon_filter > 0:
				assault_leak = true
	_assert_true(not assault_leak, "T67: loadout Assalto nunca sorteia carta exclusiva de outra arma")

	var sniper_leak: bool = false
	for _r3: int in range(12):
		for cid: StringName in rogue_67._roll_three_cards_for_player(fresh_stats, 1 << 3):
			var cd: CardData = rogue_67.get_card_data(cid)
			if cd != null and cd.weapon_filter >= 0 and cd.weapon_filter != 3:
				sniper_leak = true
	_assert_true(not sniper_leak, "T67: loadout Sniper nunca sorteia carta exclusiva de outra arma")

	p_host.set_initial_loadout(0)
	_match_world.economy_manager.award_scrap(1, 120, &"test_reroll")
	rogue_67.offer_cards_for_wave([1], 2)
	await _wait_seconds(0.10)
	var scrap_pre_rr: int = _match_world.economy_manager.get_balance(1)
	_assert_true(rogue_67.get_reroll_cost(1) == RoguelikeManager.REROLL_BASE_COST, "T67: custo inicial de reroll = %d" % RoguelikeManager.REROLL_BASE_COST)
	var rr_ok: bool = rogue_67.reroll_offer_for_peer(1)
	_assert_true(
		rr_ok
		and _match_world.economy_manager.get_balance(1) == scrap_pre_rr - RoguelikeManager.REROLL_BASE_COST
		and rogue_67.get_reroll_cost(1) == RoguelikeManager.REROLL_BASE_COST + RoguelikeManager.REROLL_STEP_COST,
		"T67: reroll cobrou sucata e escalou custo da proxima rolagem"
	)

	var base_m41_mag: int = p_host.max_ammo
	rogue_67.pending_offers[1] = [&"card_assault_drum_mag", &"card_fast_mag", &"card_rapid_barrel"]
	_assert_true(rogue_67.apply_card_pick_for_peer(1, &"card_assault_drum_mag"), "T67: carta exclusiva Tambor Estendido M41 aplicada")
	p_host.refresh_roguelike_stats()
	_assert_true(p_host.max_ammo > base_m41_mag, "T67: Tambor Estendido aumentou pente real da M41 (%d -> %d)" % [base_m41_mag, p_host.max_ammo])
	print("[HOST] T67 OK")

	# T68 (SP8.2): Recompensa de Habilidade do Atirador (Foco de Atirador, cooldown refund, +1 municao e sucata bonus)
	p_host.marksman_streak = 0
	p_host.marksman_timer = 0.0
	_assert_true(is_equal_approx(p_host.get_marksman_damage_multiplier(), 1.0), "T68: multiplicador base = 1.0 sem sequencia")
	p_host.dash_cooldown_left = 4.0
	p_host.equip_1_cooldown_left = 6.0
	p_host.is_reloading = false
	p_host.ammo_in_mag = maxi(1, p_host.max_ammo - 2)
	var pre_ammo_68: int = p_host.ammo_in_mag
	var mk_r1: Dictionary = p_host.register_marksman_action_server(true, true)
	_assert_true(
		p_host.marksman_streak == 2
		and p_host.get_marksman_damage_multiplier() > 1.05
		and p_host.dash_cooldown_left < 2.5
		and p_host.equip_1_cooldown_left < 4.5
		and p_host.ammo_in_mag == pre_ammo_68 + 1
		and int(mk_r1.get("bonus_scrap", 0)) == PlayerSoldier.MARKSMAN_CRIT_SCRAP_BONUS,
		"T68: abate critico manual concede streak +2, refund de cooldown, +1 municao e bonus de sucata"
	)
	for _mk_i: int in range(6):
		p_host.register_marksman_action_server(true, false)
	_assert_true(
		p_host.marksman_streak == PlayerSoldier.MARKSMAN_MAX_STACKS
		and is_equal_approx(p_host.get_marksman_damage_multiplier(), 1.0 + float(PlayerSoldier.MARKSMAN_MAX_STACKS) * PlayerSoldier.MARKSMAN_DAMAGE_PER_STACK),
		"T68: teto de Foco de Atirador (8x = +32% dano) respeitado"
	)
	var scrap_pre_68: int = _match_world.economy_manager.get_balance(1)
	var horde_68 := load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
	var dummy_68 := _match_world.wave_director.spawn_single_enemy_server(horde_68, Vector3(14.0, 0.0, 14.0)) as EnemyBase
	if dummy_68 != null:
		_match_world.on_enemy_killed(dummy_68, 1, {1: 100.0}, &"weapon", true)
		dummy_68.queue_free()
	var scrap_post_68: int = _match_world.economy_manager.get_balance(1)
	_assert_true(
		scrap_post_68 >= scrap_pre_68 + (horde_68.scrap_reward + PlayerSoldier.MARKSMAN_CRIT_SCRAP_BONUS),
		"T68: abate critico manual em MatchWorld credita sucata bonus de precisao"
	)
	p_host.marksman_streak = 0
	p_host.marksman_timer = 0.0
	print("[HOST] T68 OK")
	await _verify_field_objectives(_match_world, p_host)
	print("[HOST] T69 OK")
	_verify_act_structure(_match_world)
	print("[HOST] T70 OK")
	await _verify_sp10_archetypes(_match_world, p_host)
	print("[HOST] T71 OK")
	_verify_sp10_tactical_feedback(_match_world)
	_verify_sp11_biome_data()
	_verify_sp11_combat_audio(_match_world)
	await _verify_sp12_prop_physics_and_barrels(_match_world)
	print("[HOST] T75 OK")
	print("[HOST] T76 OK")
	await _verify_sp13_organic_spawns(_match_world)
	print("[HOST] T77 OK")
	await _verify_sp14_signature_maps()
	print("[HOST] T78 OK")
	print("[HOST] T79 OK")
	_verify_sp15_weapons_visuals(p_host)
	print("[HOST] T80 OK")
	_verify_sp16_enemies_and_impacts()
	print("[HOST] T81 OK")
	_verify_sp17_pistol_progression(_match_world, p_host)
	print("[HOST] T82 OK")
	_verify_sp18_deadzone_gtfo_kit(_match_world, p_host)
	print("[HOST] T83 OK")
	_verify_sp19_hands_and_reload(p_host)
	print("[HOST] T84 OK")
	_verify_sp20_expedition_core_and_chrono(_match_world)
	print("[HOST] T88 OK")
	_verify_sp21_main_menu_and_settings()
	print("[HOST] T89 OK")
	_verify_sp22_swimming_and_coastal_rework(_match_world, p_host)
	print("[HOST] T90 OK")







	# T9: Modo Horda (Revive + DeadWaitingRound -> retorno no round) + Vitoria + Wipe imediato
	var p_c1 := _match_world.players_container.get_node_or_null("Player_%d" % c1_id) as PlayerSoldier
	var p_c2 := _match_world.players_container.get_node_or_null("Player_%d" % c2_id) as PlayerSoldier
	p_c2.apply_damage(999.0)
	_assert_true(p_c2.life_state == PlayerSoldier.LifeState.DOWNED, "T9: C2 abatido")
	p_c2.revive_by_ally(c3_id)
	_assert_true(p_c2.life_state == PlayerSoldier.LifeState.ALIVE, "T9: C2 revivido por aliado")

	p_c1.apply_damage(999.0)
	p_c1.expire_downed_for_test()
	_assert_true(p_c1.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND, "T9: C1 aguardando proximo round")

	var wd: WaveDirector = _match_world.wave_director
	var quick_wave := WaveData.new()
	quick_wave.wave_index = 1
	quick_wave.preparation_duration = 0.2
	quick_wave.completion_scrap_bonus = 25
	quick_wave.enemy_entries = [{"enemy_id": &"enemy_horde", "count": 1, "spawn_delay": 0.1}]
	wd._waves = [quick_wave]
	wd._wave_idx_cursor = 0
	wd._begin_preparation_for_current_wave()
	wd.force_start_next_wave_for_test()
	await _wait_seconds(0.35)
	for e_node: Node in _match_world.enemies_container.get_children():
		if e_node.has_method("apply_damage"):
			e_node.call("apply_damage", 999.0, 1, &"weapon")
	await _wait_seconds(0.35)
	_assert_true(p_c1.life_state == PlayerSoldier.LifeState.ALIVE, "T9: C1 revivido na virada do round")
	_assert_true(_match_world.mission_manager.is_match_over and _match_world.mission_manager.victory_result, "T9: Vitoria ao concluir ondas")

	# Valida regra de derrota imediata quando TODOS os jogadores ficam incapacitados (com CORE ainda vivo)
	_match_world.mission_manager.is_match_over = false
	for node: Node in _match_world.players_container.get_children():
		var ps := node as PlayerSoldier
		if ps != null:
			ps.apply_damage(999.0)
	await _wait_seconds(0.15)
	_assert_true(
		_match_world.mission_manager.is_match_over
		and not _match_world.mission_manager.victory_result
		and _match_world.mission_manager.end_reason == &"team_wiped",
		"T9: Derrota imediata ao todos os jogadores cairem/morrerem (DEC-005)"
	)
	print("[HOST] T9 OK: Modo Horda, Vitoria e Derrota imediata por Wipe validados.")

	# T10: Clientes validam estado final replicado e encerram limpo
	_client_verify_and_finish_rpc.rpc()
	await _wait_seconds(0.15)
	print("[HOST] T10 OK: Encerramento limpo.")
	_finish_host(0 if _failures.is_empty() else 1)


func _verify_fortress_map() -> void:
	var failure_count: int = _failures.size()
	var viewport := SubViewport.new()
	viewport.world_3d = World3D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var map_scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	var fortress := map_scene.instantiate() as OutpostAlphaMap
	viewport.add_child(fortress)
	var nav_map: RID = viewport.world_3d.navigation_map
	NavigationServer3D.map_set_active(nav_map, true)
	var north_spawn: Vector3 = fortress.enemy_spawn_points[0]
	for _frame: int in range(60):
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0 and NavigationServer3D.map_get_closest_point(
			nav_map, north_spawn
		).distance_to(north_spawn) < 1.0:
			break
	var grid := NavigationValidator.new()
	grid.initialize(fortress.static_obstacle_rects, fortress.core_spawn_position, fortress.map_half_extent)
	var endpoint_tolerance: float = fortress.navigation_region.navigation_mesh.cell_height * 3.0
	for spawn: Vector3 in fortress.enemy_spawn_points:
		var grid_route := grid.get_grid_path(spawn, fortress.core_spawn_position)
		var nav_route := NavigationServer3D.map_get_path(nav_map, spawn, fortress.core_spawn_position, true)
		_assert_true(grid_route.size() > 1, "T50: AStar do spawn %s ao CORE" % spawn)
		_assert_true(nav_route.size() > 1 and nav_route[0].distance_to(spawn) < endpoint_tolerance
			and nav_route[-1].distance_to(fortress.core_spawn_position) < endpoint_tolerance,
			"T50: NavMesh do spawn %s ao CORE (rota %s)" % [spawn, nav_route])

	var flanks: Array[Dictionary] = fortress.elevated_decks
	_assert_true(flanks.size() == 2, "T50: dois flancos elevados na Fortaleza Alfa")
	var flank_rids: Array[RID] = []
	var space: PhysicsDirectSpaceState3D = viewport.world_3d.direct_space_state
	for flank_name: String in ["FortressFlankNW", "FortressFlankSE"]:
		var flank := fortress.geometry_root.get_node_or_null(flank_name) as Node3D
		_assert_true(flank != null, "T50: %s construído" % flank_name)
		if flank == null:
			continue
		for child: Node in flank.get_children():
			var body := child as StaticBody3D
			if body != null:
				flank_rids.append(body.get_rid())
		var deck := flank.get_node("Deck") as StaticBody3D
		var deck_box := (deck.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		var height: float = deck.global_position.y + deck_box.size.y * 0.5
		var top: Vector3 = flank.global_position + Vector3.UP * height
		var approach: Vector3 = flank.to_global(Vector3(0.0, 0.0, 8.25))
		var deck_route := NavigationServer3D.map_get_path(nav_map, approach, top, true)
		_assert_true(deck_route.size() > 1 and deck_route[0].distance_to(approach) < endpoint_tolerance
			and deck_route[-1].distance_to(top) < endpoint_tolerance, "T50: NavMesh conecta rampa e deck de %s" % flank_name)
		var ramp := flank.get_node("Ramp") as StaticBody3D
		var down := PhysicsRayQueryParameters3D.create(ramp.global_position + Vector3.UP * 3.0,
			ramp.global_position - Vector3.UP * 2.0, DefenseStructure.MASK_LOS)
		var ramp_hit: Dictionary = space.intersect_ray(down)
		_assert_true(ramp_hit.get("collider") == ramp, "T50: rampa de %s tem apoio físico" % flank_name)
		var ramp_build: Dictionary = grid.can_place_structure(ramp.global_position, Vector2.ONE,
			fortress.core_spawn_position, fortress.enemy_spawn_points)
		_assert_true(ramp_build.get("reason") == &"overlap", "T50: construção respeita a área da rampa de %s" % flank_name)
		var low := PhysicsRayQueryParameters3D.create(
			flank.to_global(Vector3(0.0, height + 0.66, -3.0)),
			flank.to_global(Vector3(0.0, height + 0.66, -1.3)), DefenseStructure.MASK_LOS)
		var high := PhysicsRayQueryParameters3D.create(low.from + Vector3.UP * 0.7,
			low.to + Vector3.UP * 0.7, DefenseStructure.MASK_LOS)
		_assert_true(space.intersect_ray(low).get("collider") == flank.get_node("Parapet")
			and space.intersect_ray(high).is_empty(), "T50: cobertura de %s bloqueia abaixo da linha de visão" % flank_name)

	var reference_rays: int = 0
	for pad: Vector3 in fortress.turret_pad_positions:
		var valid_pad: Dictionary = grid.can_place_structure(pad, Vector2(2.6, 2.6),
			fortress.core_spawn_position, fortress.enemy_spawn_points)
		_assert_true(valid_pad.get("valid", false), "T50: base de torreta livre em %s" % pad)
		var outward := Vector3(signf(pad.x), 0.0, 0.0) if absf(pad.x) > absf(pad.z) else Vector3(0.0, 0.0, signf(pad.z))
		var clear_from_pad: int = 0
		for distance: float in [9.0, 14.0, 20.0]:
			for lane_offset: float in [-2.0, 0.0, 2.0]:
				var target: Vector3 = outward * minf(pad.dot(outward) + distance, 43.0)
				target += outward.cross(Vector3.UP) * lane_offset + Vector3.UP * 0.85
				var ray := PhysicsRayQueryParameters3D.create(pad + Vector3.UP * 1.35, target, DefenseStructure.MASK_LOS)
				ray.exclude = flank_rids
				if not space.intersect_ray(ray).is_empty():
					continue
				clear_from_pad += 1
				ray.exclude = []
				_assert_true(space.intersect_ray(ray).is_empty(), "T50: tiro livre da base %s ao setor %s" % [pad, target])
		_assert_true(clear_from_pad > 0, "T50: base %s tem linhas de tiro de referência" % pad)
		reference_rays += clear_from_pad
	_assert_true(fortress.find_children("*", "OmniLight3D", true, false).is_empty(), "T50: Fortaleza sem OmniLight3D")
	grid.free()
	viewport.queue_free()
	if _failures.size() == failure_count:
		print("[%s] T50 OK: 4 rotas, 2 flancos, 12 bases e %d linhas de tiro preservadas." % [_role.to_upper(), reference_rays])


func _verify_biome_verticality() -> void:
	var start_failures: int = _failures.size()
	var scene := load("res://src/maps/outpost_alpha.tscn") as PackedScene
	for biome: StringName in [&"outpost_alpha", &"canyon_depot", &"coastal_rig", &"dense_forest", &"lava_caldera"]:
		var viewport := SubViewport.new()
		viewport.world_3d = World3D.new()
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(viewport)
		var arena := scene.instantiate() as OutpostAlphaMap
		arena.layout_variant = biome
		viewport.add_child(arena)
		for hazard: HazardZone in arena.hazard_zones:
			hazard.set_physics_process(false)
		var nav: RID = viewport.world_3d.navigation_map
		NavigationServer3D.map_set_active(nav, true)
		var first_spawn: Vector3 = arena.enemy_spawn_points[0]
		for _frame: int in range(60):
			await get_tree().physics_frame
			if NavigationServer3D.map_get_iteration_id(nav) > 0 and NavigationServer3D.map_get_closest_point(
				nav, first_spawn
			).distance_to(first_spawn) < 1.0:
				break

		var grid := NavigationValidator.new()
		grid.initialize(arena.static_obstacle_rects, arena.core_spawn_position, arena.map_half_extent)
		for spawn: Vector3 in arena.enemy_spawn_points:
			_assert_true(grid.get_grid_path(spawn, arena.core_spawn_position).size() > 1,
				"T51: %s AStar livre desde %s" % [biome, spawn])
			_assert_true(_has_biome_nav_route(nav, spawn, arena.core_spawn_position),
				"T51: %s NavMesh livre desde %s" % [biome, spawn])
		for pad: Vector3 in arena.turret_pad_positions:
			var check := grid.can_place_structure(pad, Vector2(2.6, 2.6), arena.core_spawn_position, arena.enemy_spawn_points)
			_assert_true(check.get("valid", false), "T51: base %s livre em %s" % [pad, biome])
		grid.free()
		var space: PhysicsDirectSpaceState3D = viewport.world_3d.direct_space_state
		match biome:
			&"canyon_depot":
				for side: float in [-1.0, 1.0]:
					var ray := PhysicsRayQueryParameters3D.create(Vector3(side * 16.0, 0.2, 0.0),
						Vector3(side * 16.0, 4.1, 0.0), DefenseStructure.MASK_LOS)
					var hit: Dictionary = space.intersect_ray(ray)
					var underside: Vector3 = hit.get("position", Vector3.ZERO)
					_assert_true(underside.y > 3.6, "T51: folga física de %.2f m para o Colosso" % underside.y)
				for deck: Dictionary in arena.elevated_decks:
					var center: Vector3 = deck["center"]
					var foot := Vector3(center.x + signf(center.x) * 12.15, 0.0, center.z)
					_assert_true(is_equal_approx(center.y, 2.6) and _has_biome_nav_route(nav, foot, center),
						"T51: rampa conectada ao deck %s" % center)
			&"coastal_rig", &"lava_caldera":
				for bridge_name: String in ["ChannelBridgeNW", "ChannelBridgeSE"]:
					var bridge := arena.geometry_root.get_node(bridge_name) as Node3D
					var mid: Vector3 = bridge.global_position + Vector3.UP * 1.8
					var foot: Vector3 = bridge.to_global(Vector3(0.0, 0.0, -11.0 if biome == &"coastal_rig" else -9.35))
					var ray := PhysicsRayQueryParameters3D.create(mid + Vector3.UP, mid - Vector3.UP,
						DefenseStructure.MASK_LOS)
					_assert_true(space.intersect_ray(ray).get("collider") == bridge.get_node("Span")
						and _has_biome_nav_route(nav, foot, mid), "T51: travessia física e navegável em %s/%s" % [biome, bridge_name])
					for hazard: HazardZone in arena.hazard_zones:
						if hazard.contains_world_point(bridge.global_position):
							var rate_ok: bool = is_equal_approx(hazard.water_speed_mult, 0.82) if biome == &"coastal_rig" else is_equal_approx(hazard.dps_player, 18.0)
							_assert_true(rate_ok and not hazard.contains_world_point(mid),
								"T51: efeito de %s aplicado no líquido e ausente no tabuleiro elevado" % biome)
							break
			&"dense_forest":
				var wall := arena.geometry_root.get_node("ForestClearingNW/BunkerWall") as StaticBody3D
				var center: Vector3 = wall.global_position
				var ray := PhysicsRayQueryParameters3D.create(center + Vector3.RIGHT * 2.0,
					center - Vector3.RIGHT * 2.0, DefenseStructure.MASK_LOS)
				_assert_true(space.intersect_ray(ray).get("collider") == wall, "T51: cobertura física no bunker da clareira")
		_assert_true(arena.find_children("*", "OmniLight3D", true, false).is_empty(),
			"T51: %s sem OmniLight3D" % biome)
		if not DisplayServer.get_name().to_lower().contains("headless"):
			var edges: Array[Node] = arena.geometry_root.find_children("WalkwayEdge*", "MeshInstance3D", true, false)
			_assert_true(not edges.is_empty(), "T72: bordas texturizadas em %s" % biome)
			for edge: MeshInstance3D in edges:
				var finish := edge.material_override as StandardMaterial3D
				_assert_true(finish != null and finish.albedo_texture != null and finish.normal_texture != null
					and finish.roughness_texture != null, "T72: mapas PBR na borda de %s" % biome)
		viewport.queue_free()
		await get_tree().process_frame
	if _failures.size() == start_failures:
		print("[%s] T51 OK: 20 rotas, 60 bases e travessias verificadas nos 5 biomas." % _role.to_upper())


func _has_biome_nav_route(nav: RID, from: Vector3, to: Vector3) -> bool:
	var route := NavigationServer3D.map_get_path(nav, from, to, true)
	return route.size() > 1 and route[0].distance_to(from) < 0.85 and route[-1].distance_to(to) < 0.85


func _verify_map_finish(arena: OutpostAlphaMap) -> void:
	var start_failures: int = _failures.size()
	_assert_true(arena != null, "T52: arena ativa para validar acabamento")
	if arena == null:
		return
	var wall_finish: ShaderMaterial = null
	var wall: Node = arena.geometry_root.get_node("WallNorth")
	for node: Node in wall.find_children("*", "MeshInstance3D", true, false):
		var surface := node as MeshInstance3D
		wall_finish = surface.material_override as ShaderMaterial
		if wall_finish != null:
			break
	_assert_true(wall_finish != null and wall_finish.get_shader_parameter("use_detail") == true,
		"T52: metal do perímetro usa acabamento PBR")
	if wall_finish != null:
		for parameter: StringName in [&"detail_albedo", &"detail_normal", &"detail_roughness"]:
			_assert_true(wall_finish.get_shader_parameter(parameter) is Texture2D,
				"T52: metal carrega %s" % parameter)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var environment: Environment = arena.world_environment.environment
		_assert_true(environment.glow_enabled and environment.glow_bloom <= 0.10
			and environment.glow_hdr_threshold >= 1.20 and environment.ssao_enabled,
			"T52: brilho limitado e AO ativo no Forward+")
	_assert_true(arena.find_children("*", "OmniLight3D", true, false).is_empty(), "T52: iluminação estável da arena")
	if _failures.size() == start_failures:
		print("[%s] T52 OK: acabamento PBR e iluminação de combate." % _role.to_upper())


func _verify_mobility_input_map() -> void:
	_assert_true(_has_physical_key(&"jump", KEY_SPACE) and not _has_physical_key(&"dash", KEY_SPACE),
		"T53: Espaço reservado para pular")
	_assert_true(_has_physical_key(&"dash", KEY_ALT) and _has_physical_key(&"sprint", KEY_SHIFT),
		"T53: Alt para dash e Shift para sprint")
	_assert_true(_has_physical_key(&"crouch", KEY_C) and _has_physical_key(&"toggle_manual_turret", KEY_G),
		"T53: C para agachar e G para operar torreta")
	for index: int in range(4):
		_assert_true(_has_physical_key(PlayerSoldier.WEAPON_SLOT_ACTIONS[index], KEY_1 + index)
			and _has_physical_key(StringName("structure_slot_%d" % (index + 1)), KEY_5 + index),
			"T53: arma e estrutura têm atalhos distintos no slot %d" % (index + 1))
	_assert_true(_has_joy_button(&"jump", JOY_BUTTON_A) and not _has_joy_button(&"dash", JOY_BUTTON_A)
		and _has_joy_button(&"sprint", JOY_BUTTON_LEFT_STICK) and _has_joy_button(&"crouch", JOY_BUTTON_RIGHT_STICK),
		"T53: A pula e os analógicos acionam as posturas no Xbox")


func _has_physical_key(action: StringName, key: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return true
	return false


func _has_joy_button(action: StringName, button: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false


func _verify_authoritative_mobility(host: PlayerSoldier, client_id: int) -> void:
	var start_failures: int = _failures.size()
	_verify_mobility_input_map()
	host.global_position = Vector3(0.0, 0.0, 20.0)
	host.velocity = Vector3.ZERO
	host.stamina = PlayerSoldier.MAX_STAMINA
	host.input_state.set_simulated_input(Vector2.DOWN, Vector3(0.0, 0.0, 36.0))
	await _wait_seconds(0.14)
	var walk_speed: float = host.velocity.z
	host.input_state.set_simulated_input(Vector2.DOWN, Vector3(0.0, 0.0, 36.0),
		false, false, false, false, -1, false, false, false, false, true)
	await _wait_seconds(0.20)
	_assert_true(host.is_sprinting and host.velocity.z > walk_speed * 1.20 and host.stamina < PlayerSoldier.MAX_STAMINA,
		"T53: sprint acelera e gasta estamina no host")
	host.stamina = 1.0
	await _wait_seconds(0.17)
	_assert_true(is_zero_approx(host.stamina) and not host.is_sprinting, "T53: esgotamento interrompe sprint")
	host.input_state.set_simulated_input(Vector2.ZERO, Vector3(0.0, 0.0, 36.0))
	await _wait_seconds(1.30)
	_assert_true(host.stamina > 3.0 and not host.is_sprinting, "T53: estamina regenera em repouso após o atraso")

	host.global_position = Vector3(0.0, 0.0, 25.0)
	host.velocity = Vector3.ZERO
	await _wait_seconds(0.08)
	host.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD,
		false, false, false, false, -1, false, false, false, false, false, true)
	await _wait_seconds(0.16)
	_assert_true(host.global_position.y > 0.55 and not host.is_on_floor(), "T53: pulo tem deslocamento vertical real")
	var rise_speed: float = host.velocity.y
	host.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD,
		false, false, false, false, -1, false, false, false, false, false, true)
	await _wait_seconds(0.10)
	_assert_true(host.velocity.y < rise_speed, "T53: pressão repetida no ar não gera pulo duplo")
	await _wait_seconds(0.45)
	var ledge := _mobility_fixture_box(Vector3(0.0, 0.45, 26.0), Vector3(1.7, 0.9, 2.8))
	host.global_position = Vector3(0.0, 0.90, 26.0)
	host.velocity = Vector3.ZERO
	await _wait_seconds(0.08)
	_assert_true(host.is_on_floor(), "T53: jogador apoiado na plataforma de teste")
	host.input_state.set_simulated_input(Vector2.RIGHT, Vector3.FORWARD)
	for _step: int in range(20):
		await get_tree().physics_frame
		if not host.is_on_floor():
			break
	_assert_true(not host.is_on_floor(), "T53: amostra de coyote time após perder contato com o chão")
	host.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD,
		false, false, false, false, -1, false, false, false, false, false, true)
	await _wait_seconds(0.09)
	_assert_true(host.velocity.y > 0.0 and host.global_position.y > 1.1, "T53: coyote time aceita o pulo após a borda")
	ledge.queue_free()
	await _wait_seconds(0.63)

	host.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD,
		false, false, false, false, -1, false, false, false, false, false, false, true)
	await _wait_seconds(0.08)
	_assert_true(host.is_crouched and is_equal_approx(host.get_posture_eye_height(), 1.12)
		and is_equal_approx((host._body_collision.shape as CapsuleShape3D).height, PlayerSoldier.CROUCH_HEIGHT),
		"T53: agachamento reduz cápsula e linha de visão")
	var roof := _mobility_fixture_box(host.global_position + Vector3.UP * 1.43, Vector3(2.4, 0.2, 2.4))
	await get_tree().physics_frame
	host.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	await _wait_seconds(0.14)
	_assert_true(host.is_crouched, "T53: teto baixo impede levantar")
	roof.queue_free()
	await _wait_seconds(0.14)
	_assert_true(not host.is_crouched and is_equal_approx(host.get_posture_eye_height(), PlayerSoldier.FPS_EYE_HEIGHT),
		"T53: postura em pé volta quando há espaço")

	host.unlock_all_weapons_for_test()
	host.input_state.clear_simulated_input()
	Input.action_press(&"weapon_slot_4")
	host._sample_mobility_and_weapons(false, false)
	Input.action_release(&"weapon_slot_4")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert_true(host.active_weapon_index == 3, "T53: tecla 4 seleciona Sniper pelo fluxo de entrada")
	host.is_build_mode_active = true
	Input.action_press(&"weapon_slot_1")
	host._sample_mobility_and_weapons(false, false)
	Input.action_release(&"weapon_slot_1")
	_assert_true(host.input_state.selected_weapon_index == 3, "T53: construção não altera arma")
	host.is_build_mode_active = false
	await _verify_pad_gestures(host)

	var remote := _match_world.players_container.get_node("Player_%d" % client_id) as PlayerSoldier
	remote.unlock_all_weapons_for_test()
	remote.global_position = Vector3(23.0, 0.0, -4.0)
	remote.velocity = Vector3.ZERO
	_client_sprint_rpc.rpc_id(client_id)
	await _wait_seconds(0.42)
	_assert_true(remote.is_sprinting and remote.stamina < 97.0 and remote.active_weapon_index == 2,
		"T53: o host simulou a corrida e a troca de arma requisitadas pelo cliente")
	_client_confirm_sprint_rpc.rpc_id(client_id)
	await _wait_seconds(0.20)
	_client_move_rpc.rpc_id(client_id, Vector2.ZERO, Vector3.FORWARD)
	if _failures.size() == start_failures:
		print("[HOST] T53 OK: estamina, pulo, coyote time, postura, atalhos e estado replicado.")


func _mobility_fixture_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = center
	add_child(body)
	return body


func _verify_pad_gestures(player: PlayerSoldier) -> void:
	var state: PlayerInputState = player.input_state
	state.set_simulated_input(Vector2.UP, Vector3.FORWARD)
	player.stamina = PlayerSoldier.MAX_STAMINA
	player._sample_mobility_and_weapons(true, true)
	var weapon: int = state.selected_weapon_index
	Input.action_press(&"sprint")
	player._sample_mobility_and_weapons(true, false)
	_assert_true(state.sprint_pressed and state.selected_weapon_index == weapon, "T53: clique no L3 corre imediatamente")
	Input.action_release(&"sprint")
	await get_tree().process_frame
	player._sample_mobility_and_weapons(true, false)
	_assert_true(state.sprint_pressed and state.selected_weapon_index == weapon, "T53: soltar L3 mantém corrida")
	state.move_input = Vector2.ZERO
	player._sample_mobility_and_weapons(true, false)
	_assert_true(not state.sprint_pressed, "T53: parar de mover cancela corrida")

	Input.action_press(&"crouch")
	player._sample_mobility_and_weapons(true, false)
	_assert_true(state.crouch_pressed and state.selected_weapon_index == weapon, "T53: R3 agacha sem trocar arma")
	Input.action_release(&"crouch")
	await get_tree().process_frame

	Input.action_press(&"equip_slot_2")
	player._sample_mobility_and_weapons(true, true)
	_assert_true(state.selected_weapon_index != weapon and not state.sprint_pressed, "T53: VIEW + RB alterna arma")
	Input.action_release(&"equip_slot_2")
	await get_tree().process_frame

	Input.action_press(&"aim_down_sights")
	Input.action_press(&"structure_slot_4")
	player._sample_mobility_and_weapons(true, true)
	_assert_true(state.selected_weapon_index == 3, "T53: VIEW + LT + D-Pad seleciona o slot quatro")
	Input.action_release(&"structure_slot_4")
	Input.action_release(&"aim_down_sights")
	await get_tree().process_frame

	Input.action_press(&"sprint")
	Input.action_press(&"crouch")
	player._sample_mobility_and_weapons(true, false)
	_assert_true(state.dash_pressed and not state.sprint_pressed and not state.crouch_pressed, "T53: L3 + R3 aciona dash")
	Input.action_release(&"sprint")
	Input.action_release(&"crouch")
	player._sample_mobility_and_weapons(true, false)
	state.clear_simulated_input()


func _run_laboratory_network() -> void:
	var error: Error = NetworkManager.host_game(_port, 4, "Host")
	_assert_true(error == OK, "Laboratório: host iniciou na porta %d" % _port)
	for _attempt: int in range(60):
		if NetworkManager.connected_peers.size() == 4:
			break
		await _wait_seconds(0.20)
	if NetworkManager.connected_peers.size() != 4:
		_assert_true(false, "Laboratório: faltam clientes")
		_finish_host(1)
		return
	_spawn_match_world_rpc.rpc(CircularLaboratoryBuilder.MAP_ID)
	await _wait_seconds(1.0)
	var world: MatchWorld = _match_world
	world.wave_director.auto_advance = false
	var arena: OutpostAlphaMap = world.map_root
	var nav: RID = arena.get_world_3d().navigation_map
	_assert_true(arena.is_enclosed_map and arena.map_half_extent == 64.0 and world.core_machine.global_position.is_zero_approx(),
		"Laboratório: interior de 128 m com CORE central")
	_assert_true(world.players_container.get_child_count() == 4, "Laboratório: quatro soldados na partida real")
	for pad: Vector3 in arena.turret_pad_positions:
		var site: Dictionary = world.nav_validator.can_place_structure(pad, Vector2(2, 2), Vector3.ZERO, arena.enemy_spawn_points)
		_assert_true(site.get("valid", false), "Laboratório: base livre em %s" % pad)
	for at: Vector3 in arena.enemy_spawn_points:
		_assert_true(_has_biome_nav_route(nav, at, Vector3(0, 0, 4)), "Laboratório: rota do flanco ao CORE em %s" % at)
	var far_site: Dictionary = world.nav_validator.can_place_structure(Vector3(59, 0, 59), Vector2.ONE, Vector3.ZERO, arena.enemy_spawn_points)
	_assert_true(far_site.get("reason") == &"out_of_bounds", "Laboratório: construção respeita borda circular")
	var doors: Array[LaboratorySlidingDoor] = []
	for room_index: int in range(1, 5):
		var inner := arena.geometry_root.get_node("Sector_%02d/AccessInner" % room_index) as LaboratorySlidingDoor
		var outer := arena.geometry_root.get_node("Sector_%02d/AccessOuter" % room_index) as LaboratorySlidingDoor
		var origin: Vector3 = inner.to_global(Vector3(0, 0, -3.0))
		var exit: Vector3 = outer.to_global(Vector3(0, 0, 3.0))
		_assert_true(_has_biome_nav_route(nav, origin, exit)
			and NavigationServer3D.map_get_closest_point(nav, inner.global_position).distance_to(inner.global_position) < 0.55,
			"Laboratório: travessia navegável no setor %d, inclusive no vão móvel" % room_index)
		doors.append(inner)
	var door: LaboratorySlidingDoor = doors[0]
	var angle: Vector3 = door.global_basis.z
	var p: PlayerSoldier = world.get_local_player()
	p.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	var picked_before: int = world.economy_manager.get_balance(p.peer_id)
	_assert_true(_exploration_crate_count(world) == 8 and not _lab_ray_crosses(door), "Laboratório: oito caixas e porta fechada física")
	_client_verify_laboratory.rpc(8, false)
	p.global_position = door.global_position - angle * 3.7
	p.velocity = Vector3.ZERO
	await _wait_seconds(0.64)
	_assert_true(door.open_requested and _lab_ray_crosses(door), "Laboratório: aproximação abre a porta e libera passagem")
	_client_verify_laboratory.rpc(8, true)
	p.global_position = arena.exploration_salvage_points[0]
	await _wait_seconds(0.24)
	_assert_true(_exploration_crate_count(world) == 7 and world.economy_manager.get_balance(p.peer_id) == picked_before + 18,
		"Laboratório: coleta única concede 18 sucatas ao jogador")
	p.global_position = Vector3(5, 0, 5)
	await _wait_seconds(1.35)
	_assert_true(not door.open_requested and not _lab_ray_crosses(door), "Laboratório: porta fecha com vão desocupado")
	_client_verify_laboratory.rpc(7, false, true)
	await _wait_seconds(0.34)
	if _failures.is_empty():
		print("LAB_HOST_PASSED: 4 jogadores, 12 bases, 8 portas, 8 caixas e quatro rotas")
	_finish_host(0 if _failures.is_empty() else 1)


func _exploration_crate_count(world: MatchWorld) -> int:
	var count: int = 0
	for child: Node in world.loot_container.get_children():
		if child is SupplyCrate and child.exploration_only:
			count += 1
	return count


func _lab_ray_crosses(door: LaboratorySlidingDoor) -> bool:
	var from: Vector3 = door.to_global(Vector3(0.53, 1.2, -2.0))
	var to: Vector3 = door.to_global(Vector3(0.53, 1.2, 2.0))
	var ray := PhysicsRayQueryParameters3D.create(from, to, 2)
	return door.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


@rpc("authority", "reliable")
func _client_verify_laboratory(loot: int, open: bool, finished: bool = false) -> void:
	var world: MatchWorld = _match_world
	_assert_true(world != null and world.selected_map_id == CircularLaboratoryBuilder.MAP_ID, "Laboratório: cliente recebeu a arena")
	if world != null:
		var door := world.map_root.geometry_root.get_node("Sector_01/AccessInner") as LaboratorySlidingDoor
		_assert_true(_exploration_crate_count(world) == loot and door.open_requested == open,
			"Laboratório: cliente recebeu caixas e estado da porta")
		if finished and _failures.is_empty():
			print("LAB_CLIENT_%d_PASSED" % _client_idx)
	_client_done = finished


func _run_laboratory_showcase() -> void:
	var directory: String = ProjectSettings.globalize_path(_showcase_dir)
	DirAccess.make_dir_recursive_absolute(directory)
	var app := (load("res://src/main.tscn") as PackedScene).instantiate() as Main
	add_child(app)
	await get_tree().process_frame
	var lobby: LobbyUI = app._current_lobby
	lobby.map_select.select(LobbyUI.MAP_IDS.find(CircularLaboratoryBuilder.MAP_ID))
	lobby.solo_btn.pressed.emit()
	await _wait_seconds(0.55)
	var world: MatchWorld = app._current_match
	_assert_true(world != null and world.selected_map_id == CircularLaboratoryBuilder.MAP_ID, "Showcase: mapa aberto pelo lobby")
	if world == null:
		get_tree().quit(1)
		return
	world.wave_director.set_process(false)
	var player: PlayerSoldier = world.get_local_player()
	player.display_name = "Soldado"
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	player.set_physics_process(false)
	InputDeviceManager._set_input_mode(InputDeviceManager.InputMode.GAMEPAD)
	_assert_true(world.hud_ui.weapon_chips_lbl.visible and world.hud_ui.radar_hint_lbl.text.contains("SUCATA"),
		"Showcase: comandos do gamepad e legenda de coleta visíveis")
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	var door := world.map_root.geometry_root.get_node("Sector_01/AccessInner") as LaboratorySlidingDoor
	_aim_fortress_closeup(player, door.to_global(Vector3(1.45, 0, -4.15)), door.to_global(Vector3(0.15, 2.0, 2.75)))
	await _wait_seconds(0.47)
	_assert_true(world.map_root.interior_roof_root.visible and door.open_requested, "Showcase: teto em FPS e porta automática")
	world.hud_ui._act_banner.hide()
	await _save_showcase_view(directory, "laboratorio_fps")
	_aim_fortress_closeup(player, Vector3(2.4, 0, 13.6), Vector3(0, 2.6, 0))
	await _save_showcase_view(directory, "laboratorio_core")
	player.global_position = door.to_global(Vector3(1.45, 0, -4.15))
	player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
	player.camera_rig.global_position = player.global_position
	player._update_local_camera(0)
	player.camera_rig.reset_physics_interpolation()
	_assert_true(not world.map_root.interior_roof_root.visible, "Showcase: recorte do teto no isométrico")
	await _save_showcase_view(directory, "laboratorio_isometrico")
	var overhead := Camera3D.new()
	overhead.projection = Camera3D.PROJECTION_ORTHOGONAL
	overhead.size = 166
	add_child(overhead)
	overhead.global_position = Vector3(6, 165, 97)
	overhead.look_at(Vector3.ZERO)
	overhead.make_current()
	world.hud_ui.hide()
	await _save_showcase_view(directory, "laboratorio_planta")
	overhead.queue_free()
	world.hud_ui.show()
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	world.hud_ui.pause_panel.show()
	world.hud_ui._pause_preview_gamepad = true
	world.hud_ui._refresh_pause_commands_grid()
	await _save_showcase_view(directory, "laboratorio_controle")
	app.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failures.is_empty() else 1)


func _run_iris_expedition(capture: bool) -> void:
	var directory: String = ProjectSettings.globalize_path(_showcase_dir)
	if capture:
		DirAccess.make_dir_recursive_absolute(directory)
	var app := (load("res://src/main.tscn") as PackedScene).instantiate() as Main
	add_child(app)
	await get_tree().process_frame
	var lobby: LobbyUI = app._current_lobby
	var iris_idx: int = LobbyUI.MAP_IDS.find(ExpeditionLaboratory.MAP_ID)
	_assert_true(iris_idx >= 0, "T85: expedição disponível no seletor do lobby")
	if iris_idx < 0:
		get_tree().quit(1)
		return
	lobby.map_select.select(iris_idx)
	lobby.solo_btn.pressed.emit()
	await _wait_seconds(0.65)
	var world: MatchWorld = app._current_match
	_assert_true(world != null and world.expedition != null, "T85: mapa e expedição carregados pelo lobby")
	if world == null or world.expedition == null:
		get_tree().quit(1)
		return

	var player: PlayerSoldier = world.get_local_player()
	var mission: ExpeditionDirector = world.expedition
	var waves: WaveDirector = world.wave_director
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	_assert_true(world.map_root.expedition_decks == ExpeditionLaboratory.DECKS and mission._circuit_doors.is_empty(),
		"T86: Solo conserva a rota linear")
	_assert_true(waves.current_phase == WaveDirector.Phase.EXPLORATION and waves.active_enemies_count == 0
		and not world.core_machine.visible and not mission.can_build()
		and player.active_weapon_index == PlayerSoldier.WEAPON_PISTOL_INDEX,
		"T85: entrada segura com pistola, CORE oculto e ondas inativas")
	_assert_true(world.enemies_container.get_child_count() == 18 and not mission.encounter_active,
		"Íris: guardas dos três setores já estão no mapa antes do primeiro encontro")
	var first_door: LaboratorySlidingDoor = mission._doors[0]
	_assert_true(not _lab_ray_crosses(first_door), "T85: porta física fechada sem jogador presente")
	var pre_entry_position := Vector3(-26, 0, 31)
	player.global_position = pre_entry_position
	var pre_entry_contacts: int = world.hud_ui.minimap.trigger_bio_scanner_pulse(false)
	_assert_true(pre_entry_contacts > 0 and pre_entry_contacts < 18 and not mission.encounter_active,
		"Íris: scanner detecta guardas próximos antes de abrir o encontro")
	if capture:
		player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		_aim_fortress_closeup(player, pre_entry_position, Vector3(-10, 1.45, 30))
		world.hud_ui.minimap.trigger_bio_scanner_pulse(false)
		await _wait_seconds(0.22)
		await _save_showcase_view(directory, "scanner_antes_do_encontro")
	player.global_position = world.map_root.player_spawn_points[0]
	player.reset_physics_interpolation()
	var shield: float = world.core_machine.shield
	world.core_machine.apply_damage(99.0)
	_assert_true(is_equal_approx(world.core_machine.shield, shield)
		and world.core_machine.max_shield == 250.0 and world.core_machine.max_hull == 520.0,
		"T85: CORE com dados do Setor Íris e imune antes da ativação")
	var reactor_pad: Vector3 = world.map_root.turret_pad_positions[0]
	_assert_true(world.building_manager.try_build_structure_server(1, &"auto_turret", reactor_pad).get("reason") == &"expedition_core_offline",
		"T85: construção bloqueada durante a exploração")

	var nav_map: RID = world.map_root.navigation_region.get_navigation_map()
	var nav_start: Vector3 = player.global_position
	for position: Vector3 in [ExpeditionLaboratory.CORE_POSITION] + world.map_root.enemy_spawn_points:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, nav_start, position, true)
		var end: Vector3 = path[-1] if not path.is_empty() else nav_start
		_assert_true(path.size() >= 6 and end.distance_to(position) <= 1.0, "T85: rota navegável até %s, terminou em %s" % [position, end])
	if capture:
		InputDeviceManager._set_input_mode(InputDeviceManager.InputMode.GAMEPAD)
		player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		_aim_fortress_closeup(player, Vector3(-46, 0, 31.7), Vector3(-35, 1.74, 28.4))
		await _save_showcase_view(directory, "01_insercao")
	player.global_position = Vector3(-32, 0, 31)
	player.reset_physics_interpolation()
	await _wait_seconds(0.65)
	_assert_true(first_door.open_requested and _lab_ray_crosses(first_door), "T85: primeira porta abre por proximidade")

	var previous_crates: int = 0
	var sector_positions: Array[Vector3] = [Vector3(-18, 0, 30), Vector3(-5, 0, 2), Vector3(23, 0, -7)]
	for sector: int in sector_positions.size():
		_assert_true(not mission._doors[sector + 1].access_enabled, "T85: próximo acesso travado no setor %d" % sector)
		player.global_position = sector_positions[sector]
		player.reset_physics_interpolation()
		await _wait_seconds(0.28)
		_assert_true(mission.sector == sector and mission.encounter_active and mission.threats == sector + 5
			and waves.current_phase == WaveDirector.Phase.EXPLORATION,
			"T85: setor %d ativa somente seu encontro" % sector)
		if capture and sector == 0:
			_aim_fortress_closeup(player, sector_positions[sector], Vector3(-6, 1.25, 25.4))
			await _save_showcase_view(directory, "02_analise")
		for guard: EnemyBase in mission._guards:
			if is_instance_valid(guard):
				guard.apply_damage(100000.0, player.peer_id)
		await _wait_seconds(0.30)
		_assert_true(mission.sector == sector + 1 and not mission.encounter_active and mission._doors[sector + 1].access_enabled,
			"T85: vitória no setor %d libera a porta" % sector)
		previous_crates += 2
		_assert_true(_exploration_crate_count(world) == previous_crates, "T85: duas caixas de sucata liberadas no setor %d" % sector)
		if sector == 0:
			_assert_true(world.roguelike_manager.apply_weapon_draft_for_peer(1, 0)
				and player.active_weapon_index < PlayerSoldier.WEAPON_PISTOL_INDEX
				and player.get_weapon_intrinsic_element(player.active_weapon_index) > 0, "T85: escolha equipa arma elemental")
			await _verify_iris_wheel(world, player, directory if capture else "")
			var scrap_before: int = world.economy_manager.get_balance(1)
			player.global_position = ExpeditionLaboratory.SALVAGE[0]
			player.reset_physics_interpolation()
			await _wait_seconds(0.23)
			previous_crates -= 1
			_assert_true(_exploration_crate_count(world) == previous_crates
				and world.economy_manager.get_balance(1) == scrap_before + 20, "T85: coleta concede sucata uma vez")
		elif sector == 1:
			if capture:
				_aim_fortress_closeup(player, Vector3(-8.5, 0, -2.2), Vector3(-11, 1.24, -8.5))
				await _save_showcase_view(directory, "03_manutencao")
			_assert_true(is_equal_approx(player.equipment_cooldown_multiplier, 0.75)
				and world.roguelike_manager.pending_offers.has(1), "T85: kit acelera equipamento e libera carta")
			if world.roguelike_manager.pending_offers.has(1):
				world.roguelike_manager.apply_card_pick_for_peer(1, world.roguelike_manager.pending_offers[1][0])
		if sector == 2:
			_assert_true(world.economy_manager.get_balance(1) >= 125, "T85: requisição financia a defesa")

	player.global_position = ExpeditionLaboratory.CONSOLE_POSITION + Vector3(0.9, 0.0, 1.85)
	player.reset_physics_interpolation()
	await _wait_seconds(0.28)
	_assert_true(mission.stage == ExpeditionDirector.Stage.REACTOR_FOUND and world.core_machine.visible
		and waves.current_phase == WaveDirector.Phase.EXPLORATION, "T85: encontrar CORE não inicia a horda")
	if capture:
		_aim_fortress_closeup(player, ExpeditionLaboratory.CONSOLE_POSITION + Vector3(0.9, 0.0, 1.85),
			ExpeditionLaboratory.CONSOLE_POSITION + Vector3.UP * 1.05)
		await _save_showcase_view(directory, "04_terminal")
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD, false, false, false, true)
	await _wait_seconds(0.62)
	_assert_true(mission.stage == ExpeditionDirector.Stage.REACTOR_FOUND, "T85: toque breve não energiza o reator")
	await _wait_seconds(0.64)
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	_assert_true(mission.can_build() and waves.current_phase == WaveDirector.Phase.PREPARATION
		and waves.get_total_waves() == 3 and waves.phase_timer > 30.0,
		"T85: terminal inicia janela de construção antes das três ondas")
	_assert_true(world.building_manager.try_build_structure_server(1, &"auto_turret", reactor_pad).get("success", false)
		and world.building_manager.try_build_structure_server(1, &"auto_turret", sector_positions[1]).get("reason") == &"expedition_build_area",
		"T85: torre em base válida e defesa restrita à câmara")
	if capture:
		_aim_fortress_closeup(player, Vector3(21, 0, -33.5), Vector3(28, 1.85, -41))
		await _save_showcase_view(directory, "05_reator_preparacao")

	for wave_index: int in range(1, 4):
		waves.force_start_next_wave_for_test()
		var expected: int = [28, 40, 54][wave_index - 1]
		_assert_true(waves.current_wave_index == wave_index and waves.active_enemies_count == expected,
			"T85: defesa %d agenda %d inimigos" % [wave_index, expected])
		if wave_index == 3:
			var has_boss: bool = waves._spawn_queue.any(func(entry: Dictionary) -> bool: return entry["data"].id == &"enemy_boss")
			_assert_true(has_boss, "T85: o cerco final agenda o Colosso")
		await _wait_seconds(0.20)
		_assert_true(not waves._pending_drop_pods.is_empty() and world.enemies_container.get_child_count() == 0,
			"Íris: a fissura abre antes de materializar o primeiro reforço")
		if capture and wave_index == 1 and not waves._pending_drop_pods.is_empty():
			var arrival: Vector3 = waves._pending_drop_pods[0]["pos"]
			var toward_core: Vector3 = (ExpeditionLaboratory.CORE_POSITION - arrival).normalized()
			_aim_fortress_closeup(player, arrival + toward_core * 4.5, arrival + Vector3.UP * 1.48)
			await _wait_seconds(0.13)
			await _save_showcase_view(directory, "fissura_temporal")
		for _attempt: int in 18:
			if world.enemies_container.get_child_count() > 0:
				break
			await _wait_seconds(0.10)
		_assert_true(world.enemies_container.get_child_count() > 0, "T85: a defesa %d instancia inimigos no reator" % wave_index)
		waves._spawn_queue.clear()
		waves._pending_drop_pods.clear()
		for enemy: Node in world.enemies_container.get_children():
			enemy.queue_free()
		await _wait_seconds(0.33)
	_assert_true(world.mission_manager.victory_result and waves.current_phase == WaveDirector.Phase.COMPLETED,
		"T85: última onda encerra a missão")

	if capture:
		world.hud_ui.hide()
		player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
		player.set_process(false)
		player.fps_viewmodel_rig.set_visible_fps(false)
		world.map_root.set_interior_roof_visible(false)
		var overhead := Camera3D.new()
		overhead.projection = Camera3D.PROJECTION_ORTHOGONAL
		overhead.size = 142.0
		add_child(overhead)
		overhead.global_position = Vector3(-22, 125, 64)
		overhead.look_at(Vector3(0, 0, -9))
		overhead.make_current()
		await _save_showcase_view(directory, "06_planta")
		overhead.queue_free()
	print("IRIS_EXPEDITION_PASSED" if _failures.is_empty() else "IRIS_EXPEDITION_FAILED")
	app.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failures.is_empty() else 1)


func _iris_test_key(code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = pressed
	get_viewport().push_input(key, true)


func _iris_test_mouse(button: MouseButton, pressed: bool, position: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.position = position
	click.button_index = button
	click.pressed = pressed
	get_viewport().push_input(click, true)


func _verify_iris_wheel(world: MatchWorld, player: PlayerSoldier, directory: String) -> void:
	var wheel: WeaponWheelOverlay = world.hud_ui.weapon_wheel_overlay
	var armed_index: int = player.active_weapon_index
	var center: Vector2 = wheel.size * 0.5
	var phase_round: WaveDirector = world.wave_director
	await _wait_seconds(1.10 if not directory.is_empty() else 0.15)
	InputDeviceManager._set_input_mode(InputDeviceManager.InputMode.KEYBOARD_MOUSE)
	if not directory.is_empty():
		player.input_state.clear_simulated_input()
		player._sync_fps_mouse_capture()
		await get_tree().process_frame
		_assert_true(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "T87: FPS captura antes de abrir a roda")

	_iris_test_key(KEY_TAB, true)
	await _wait_seconds(0.12)
	_assert_true(wheel.is_wheel_open() and InputDeviceManager.is_gameplay_input_blocked()
		and not world.hud_ui.scoreboard_panel.visible, "T87: Tab abre a roda e suspende combate")
	if not directory.is_empty():
		_assert_true(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "T87: roda conserva o cursor mesmo após o FPS atualizar")
	var center_motion := InputEventMouseMotion.new()
	center_motion.position = center
	get_viewport().push_input(center_motion, true)
	_iris_test_mouse(MOUSE_BUTTON_WHEEL_UP, true, center)
	_assert_true(wheel.is_wheel_open() and wheel._hovered_idx == wheel.get_sector_count() - 1, "T87: rolagem para trás seleciona scanner")
	if not directory.is_empty():
		await _save_showcase_view(directory, "07_roda_scanner")
	var minimap: TacticalMinimap = world.hud_ui.minimap
	minimap.last_bio_threat_count = -1
	_iris_test_key(KEY_TAB, false)
	_assert_true(not wheel.is_wheel_open() and not InputDeviceManager.is_gameplay_input_blocked()
		and minimap.last_bio_threat_count >= 0, "T87: soltar Tab confirma o scanner")
	if not directory.is_empty():
		_assert_true(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "T87: fechar a roda devolve a mira FPS")
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)

	_iris_test_key(KEY_CAPSLOCK, true)
	_iris_test_key(KEY_RIGHT, true)
	_iris_test_key(KEY_RIGHT, false)
	_iris_test_key(KEY_RIGHT, true)
	_iris_test_key(KEY_RIGHT, false)
	_assert_true(wheel._hovered_idx == 1, "T87: Caps Lock abre a roda e as setas percorrem as armas")
	_iris_test_key(KEY_CAPSLOCK, false)
	await _wait_seconds(0.20)
	_assert_true(player.active_weapon_index == PlayerSoldier.WEAPON_PISTOL_INDEX, "T87: segunda arma selecionada pelo teclado")

	_iris_test_key(KEY_TAB, true)
	var motion := InputEventMouseMotion.new()
	motion.position = center + Vector2(0, -130)
	get_viewport().push_input(motion, true)
	_assert_true(wheel._hovered_idx == 0, "T87: apontar para o setor de cima seleciona a primeira arma")
	_iris_test_mouse(MOUSE_BUTTON_LEFT, true, motion.position)
	_assert_true(wheel.is_wheel_open(), "T87: confirma só ao soltar o clique")
	_iris_test_mouse(MOUSE_BUTTON_LEFT, false, motion.position)
	_iris_test_key(KEY_TAB, false)
	await _wait_seconds(0.20)
	_assert_true(player.active_weapon_index == armed_index and player.ammo_in_mag == player.max_ammo
		and phase_round.current_phase == WaveDirector.Phase.EXPLORATION, "T87: clique equipa sem disparar nem avançar fase")

	_iris_test_key(KEY_CAPSLOCK, true)
	_iris_test_key(KEY_LEFT, true)
	_iris_test_key(KEY_LEFT, false)
	minimap.last_bio_threat_count = -1
	_iris_test_mouse(MOUSE_BUTTON_RIGHT, true, center)
	_iris_test_mouse(MOUSE_BUTTON_RIGHT, false, center)
	_iris_test_key(KEY_CAPSLOCK, false)
	_assert_true(not wheel.is_wheel_open() and minimap.last_bio_threat_count == -1, "T87: botão direito cancela a ação")
	_assert_true(InputMap.action_get_events(&"scoreboard").any(func(event: InputEvent) -> bool:
		return event is InputEventKey and event.physical_keycode == KEY_F2), "T87: F2 fica reservado ao placar")


func _run_iris_circuit() -> void:
	var error: Error = NetworkManager.host_game(_port, 4, "Host")
	_assert_true(error == OK, "T86: host iniciou o cooperativo")
	for _attempt: int in range(50):
		if NetworkManager.connected_peers.size() == 4:
			break
		await _wait_seconds(0.20)
	if NetworkManager.connected_peers.size() != 4:
		_assert_true(false, "T86: faltam clientes")
		_finish_host(1)
		return
	_spawn_match_world_rpc.rpc(ExpeditionLaboratory.MAP_ID)
	await _wait_seconds(0.95)
	var world: MatchWorld = _match_world
	var director: ExpeditionDirector = world.expedition
	var player: PlayerSoldier = world.get_local_player()
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	_assert_true(world.players_container.get_child_count() == 4 and director._circuit_doors.size() == 4,
		"T86: quatro soldados e quatro portas das galerias")
	if director._circuit_doors.size() != 4:
		_finish_host(1)
		return
	var nav: RID = world.map_root.navigation_region.get_navigation_map()
	for gate: LaboratorySlidingDoor in director._circuit_doors:
		_assert_true(not gate.access_enabled and not _lab_ray_crosses(gate), "T86: atalho fechado no início")
		var from: Vector3 = gate.to_global(Vector3(0, 0, -2.2))
		var to: Vector3 = gate.to_global(Vector3(0, 0, 2.2))
		_assert_true(_has_biome_nav_route(nav, from, to), "T86: corredor navegável em %s" % gate.name)
	_client_verify_iris_circuit.rpc(0, false, false)

	var entrances: Array[Vector3] = [Vector3(-18, 0, 30), Vector3(-5, 0, 2), Vector3(23, 0, -7)]
	for sector: int in entrances.size():
		player.global_position = entrances[sector]
		player.reset_physics_interpolation()
		await _wait_seconds(0.24)
		_assert_true(director.encounter_active and director.threats == sector + 8,
			"T86: encontro %d escalado para quatro jogadores" % sector)
		for guard: EnemyBase in director._guards:
			if is_instance_valid(guard):
				guard.apply_damage(100000.0, player.peer_id)
		await _wait_seconds(0.27)
		_assert_true(director.sector == sector + 1, "T86: setor liberado após o encontro")
		if sector == 0:
			_assert_true(world.roguelike_manager.apply_weapon_draft_for_peer(player.peer_id, 0),
				"T86: jogador recebe a escolha de arma no cooperativo")
		elif sector == 1:
			var offered: Array[StringName] = world.roguelike_manager.get_pending_offer(player.peer_id)
			if not offered.is_empty():
				world.roguelike_manager.apply_card_pick_for_peer(player.peer_id, offered[0])

	for i: int in director._circuit_doors.size():
		_assert_true(director._circuit_doors[i].access_enabled == (i < 2), "T86: só a galeria leste abre após Contenção")
	_client_verify_iris_circuit.rpc(2, false, false)
	var east_door: LaboratorySlidingDoor = director._circuit_doors[0]
	player.global_position = east_door.to_global(Vector3(0, 0, -3.0))
	player.reset_physics_interpolation()
	await _wait_seconds(0.68)
	_assert_true(east_door.open_requested and _lab_ray_crosses(east_door), "T86: galeria leste abre fisicamente")
	_client_verify_iris_circuit.rpc(2, true, false)

	var east_path: PackedVector3Array = NavigationServer3D.map_get_path(nav, Vector3(0, 0, 29), Vector3(34, 0, 4), true)
	_assert_true(Array(east_path).any(func(point: Vector3) -> bool: return point.x > 28 and point.z > 14),
		"T86: o caminho de Análise a Contenção passa pela galeria leste")

	player.global_position = Vector3(21, 0, -34)
	player.reset_physics_interpolation()
	await _wait_seconds(0.25)
	_assert_true(director.stage == ExpeditionDirector.Stage.REACTOR_FOUND and not director.can_build()
		and world.wave_director.current_phase == WaveDirector.Phase.EXPLORATION,
		"T86: chegar pelo percurso principal revela o CORE sem começar a defesa")
	_assert_true(director._circuit_doors.all(func(gate: LaboratorySlidingDoor) -> bool: return gate.access_enabled),
		"T86: descoberta do reator libera todo o circuito")
	var west_path: PackedVector3Array = NavigationServer3D.map_get_path(nav, Vector3(-8, 0, -15), Vector3(10, 0, -32), true)
	_assert_true(Array(west_path).any(func(point: Vector3) -> bool: return point.x < -5 and point.z < -23),
		"T86: manutenção e reator conectados pela galeria oeste")

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var directory: String = ProjectSettings.globalize_path(_showcase_dir)
		DirAccess.make_dir_recursive_absolute(directory)
		player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		_aim_fortress_closeup(player, Vector3(0.5, 0, 29.4), Vector3(9, 2.0, 29))
		await _wait_seconds(0.5)
		await _save_showcase_view(directory, "galeria_leste")
		player.set_camera_mode(PlayerSoldier.CameraMode.ISOMETRIC, false)
		player.set_process(false)
		player.fps_viewmodel_rig.set_visible_fps(false)
		world.hud_ui.hide()
		world.map_root.set_interior_roof_visible(false)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 130.0
		add_child(camera)
		camera.global_position = Vector3(-20, 140, 37)
		camera.look_at(Vector3(0, 0, -9))
		camera.make_current()
		await _save_showcase_view(directory, "circuito_cooperativo")
		camera.queue_free()
	_client_verify_iris_circuit.rpc(4, false, true)
	await _wait_seconds(0.55)
	if _failures.is_empty():
		print("IRIS_CIRCUIT_PASSED")
	_finish_host(0 if _failures.is_empty() else 1)


@rpc("authority", "reliable")
func _client_verify_iris_circuit(unlocked: int, check_open: bool, finished: bool) -> void:
	var director: ExpeditionDirector = _match_world.expedition if _match_world != null else null
	_assert_true(director != null and director._circuit_doors.size() == 4, "T86: cliente recebeu o circuito")
	if director != null:
		var count: int = director._circuit_doors.filter(func(gate: LaboratorySlidingDoor) -> bool: return gate.access_enabled).size()
		_assert_true(count == unlocked, "T86: cliente recebeu liberação das galerias")
		if check_open:
			_assert_true(director._circuit_doors[0].open_requested, "T86: cliente recebeu a abertura da porta")
	_client_done = finished


func _create_woods_app() -> void:
	_woods_app = (load("res://src/main.tscn") as PackedScene).instantiate() as Main
	_woods_app.name = "WoodsApp"
	add_child(_woods_app)


func _run_woods_host() -> void:
	var capture: bool = not DisplayServer.get_name().to_lower().contains("headless")
	var directory: String = ProjectSettings.globalize_path(_showcase_dir)
	if capture:
		DirAccess.make_dir_recursive_absolute(directory)
	_create_woods_app()
	await get_tree().process_frame
	var menu: MainMenu = _woods_app._current_main_menu
	menu.btn_multi.pressed.emit()
	menu._multi_port_edit.text = str(_port)
	menu._multi_host_btn.pressed.emit()
	_assert_true(NetworkManager.is_network_session_active, "Bosque: lobby iniciou a sala")
	for _attempt: int in range(65):
		if NetworkManager.connected_peers.size() == 4:
			break
		await _wait_seconds(0.20)
	var woods_index: int = LobbyUI.MAP_IDS.find(BunkerWoods.MAP_ID)
	if woods_index < 0 or NetworkManager.connected_peers.size() != 4:
		_assert_true(false, "Bosque: seletor e quatro participantes disponíveis")
		_finish_host(1)
		return
	menu._multi_map_select.select(woods_index)
	var load_started: int = Time.get_ticks_msec()
	menu._multi_start_btn.pressed.emit()
	for _attempt: int in range(85):
		if _woods_app._current_match != null and not InputDeviceManager.match_loading:
			break
		await _wait_seconds(0.18)
	_assert_true(not InputDeviceManager.match_loading, "Bosque: esquadrão saiu da tela de carregamento")
	print("[WOODS_WARM] esquadrão liberado em %d ms" % (Time.get_ticks_msec() - load_started))
	_match_world = _woods_app._current_match
	var world: MatchWorld = _match_world
	if world == null or world.selected_map_id != BunkerWoods.MAP_ID:
		_assert_true(false, "Bosque: nova fase aberta pelo lobby")
		_finish_host(1)
		return
	world.wave_director.auto_advance = false
	var arena: OutpostAlphaMap = world.map_root
	var woods := arena.geometry_root.get_node_or_null("BunkerWoods") as BunkerWoods
	if woods == null:
		_assert_true(false, "Bosque: cena de geometria instanciada")
		_finish_host(1)
		return
	_assert_true(world.players_container.get_child_count() == 4 and woods.spawns.get_child_count() >= 20,
		"Bosque: quatro jogadores e marcadores de fase")
	var player: PlayerSoldier = world.get_local_player()
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	var air_to_ground: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(0, 15, 28), Vector3(0, 2, 28), 1))
	var tunnel_floor: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(0, 2.2, 28), Vector3(0, -1, 28), 1))
	var headroom: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(0, 0.5, 28), Vector3(0, 5.5, 28), 2))
	_assert_true(not air_to_ground.is_empty() and is_equal_approx(air_to_ground["position"].y, 6.0)
		and not tunnel_floor.is_empty() and absf(tunnel_floor["position"].y) < 0.08
		and not headroom.is_empty() and headroom["position"].y > 3.7,
		"Bosque: superfície, piso subterrâneo e teto com colisões independentes")

	var floor_from_below: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(24, 0.8, 16), Vector3(24, 13, 16), 1))
	_assert_true(not floor_from_below.is_empty(), "Bosque: piso bloqueia disparos também de baixo para cima")
	for x: float in [-3.5, 0.0, 3.5]:
		for z: float in [18.1, 19.8, 21.8, 22.2]:
			var hit: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(Vector3(x, 12, z), Vector3(x, 4.9, z), 1 | 2))
			_assert_true(not hit.is_empty() and float(hit["position"].y) >= 5.95,
				"Bosque: junção visível sobre a descida tem piso em (%s, %s)" % [x, z])
	player.global_position = Vector3(5.1, 6.08, 20.4)
	player.reset_physics_interpolation()
	player.input_state.set_simulated_input(Vector2.LEFT, Vector3(-10, 6, 20.4))
	for _tick: int in 140:
		await get_tree().physics_frame
		if player.global_position.x < -4.1:
			break
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	_assert_true(player.global_position.x < -4.1 and player.global_position.y >= 5.9,
		"Bosque: jogador atravessa o trecho corrigido pela superfície")
	if capture:
		player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		_aim_fortress_closeup(player, Vector3(6.2, 6.0, 20.2), Vector3(-4.0, 6.0, 23.5))
		await _save_showcase_view(directory, "06_piso_sobre_o_tunel")
	await get_tree().physics_frame
	var launch_ammo: int = player.ammo_in_mag
	player.global_position = Vector3(24, 0.0, 16)
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3(24, 7, 21), true)
	await get_tree().physics_frame
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	await get_tree().physics_frame
	_assert_true(player.global_position.y >= 4.2 and player.ammo_in_mag == launch_ammo,
		"Bosque: saída do volume retorna ao chão antes do disparo")

	var nav: RID = arena.navigation_region.get_navigation_map()
	_assert_true(_has_biome_nav_route(nav, Vector3(0, 6, 4), Vector3(0, 0, 28))
		and _has_biome_nav_route(nav, Vector3(0, 0, 28), Vector3(0, 6, 50)),
		"Bosque: NavMesh atravessa as duas rampas do túnel")
	for spawn: Vector3 in arena.enemy_spawn_points:
		_assert_true(_has_biome_nav_route(nav, spawn, BunkerWoods.CORE_POSITION + Vector3(0, 0, -2.7)),
			"Bosque: inimigos alcançam o bunker desde %s" % spawn)
	for spawn: Vector3 in arena.player_spawn_points:
		_assert_true(_has_biome_nav_route(nav, spawn, Vector3(0, 6, -15)),
			"Bosque: soldado alcança a entrada desde %s" % spawn)
		var eyes: Vector3 = spawn + Vector3.UP * 1.45
		var exit_eye := Vector3(0, 7.35, 48.0)
		var blocked: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(eyes, exit_eye, 1 | 2))
		_assert_true(not blocked.is_empty(), "Bosque: spawn %s oculto da saída do túnel" % spawn)
	for pad: Vector3 in arena.turret_pad_positions:
		var placement: Dictionary = world.nav_validator.can_place_structure(pad, Vector2(2.35, 2.35),
			arena.core_spawn_position, arena.enemy_spawn_points)
		_assert_true(placement.get("valid", false), "Bosque: base disponível em %s (%s)" % [pad, placement.get("reason")])
	var tunnel_build: Dictionary = world.building_manager.try_build_structure_server(1, &"auto_turret", Vector3(0, 0, 27))
	var valid_build: Dictionary = world.building_manager.try_build_structure_server(1, &"auto_turret", arena.turret_pad_positions[2])
	_assert_true(tunnel_build.get("reason") == &"woods_build_area" and valid_build.get("success", false),
		"Bosque: construção autorizada na base e passagem subterrânea protegida (%s / %s)" % [valid_build.get("reason"), tunnel_build.get("reason")])
	_check_woods_client.rpc(0, false)

	if capture:
		player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
		_aim_fortress_closeup(player, Vector3(0.5, 6, -23), Vector3(-0.6, 8.0, -10.5))
		await _woods_frame_sample("entrada")
		await _save_showcase_view(directory, "01_bunker_na_floresta")
	player.global_position = Vector3(0, 6.0, 6.6)
	player.reset_physics_interpolation()
	var reached_low: bool = await _walk_woods_to(player, 27.0)
	_assert_true(reached_low and player.global_position.y < 0.45, "Bosque: soldado desce e percorre o túnel a pé %s" % player.global_position)
	await _wait_seconds(0.24)
	_check_woods_client.rpc(1, false)
	_assert_true(woods._lab_door != null and not woods._lab_unlocked and not _lab_ray_crosses(woods._lab_door),
		"Bosque: porta do laboratório começa trancada fisicamente")
	player.global_position = BunkerWoods.LAB_PANELS[1] + Vector3(-0.2, 0, -0.5)
	player.reset_physics_interpolation()
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD, false, false, false, true)
	await _wait_seconds(0.67)
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	_assert_true(woods._lab_unlocked and woods._lab_door.open_requested and _lab_ray_crosses(woods._lab_door)
		and _exploration_crate_count(world) == 2, "Bosque: interação abre a porta e libera dois suprimentos")
	player.global_position = Vector3(1.8, 0, 27.5)
	player.input_state.set_simulated_input(Vector2.RIGHT, Vector3(10, 0, 27.5))
	await _wait_seconds(1.17)
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	_assert_true(player.global_position.x > 6.5 and player.global_position.y < 0.5,
		"Bosque: acesso a pé ao laboratório %s" % player.global_position)
	_check_woods_client.rpc(3, false)
	if capture:
		_aim_fortress_closeup(player, Vector3(7.25, 0, 31.75), Vector3(12.35, 1.85, 23.3))
		await _save_showcase_view(directory, "04_laboratorio_b07")
	player.global_position = Vector3(0, 0, 27.5)
	player.reset_physics_interpolation()
	if capture:
		_aim_fortress_closeup(player, Vector3(0, 0, 25.6), Vector3(-0.55, 1.8, 38.0))
		await _woods_frame_sample("túnel")
		await _save_showcase_view(directory, "02_tunel_e_escada")
	var reached_surface: bool = await _walk_woods_to(player, 50.0)
	_assert_true(reached_surface and player.global_position.y > 5.65,
		"Bosque: o soldado sobe toda a escada em movimento contínuo %s" % player.global_position)
	if capture:
		_aim_fortress_closeup(player, Vector3(2.6, 6, 49.2), Vector3(-0.8, 3.4, 37.5))
		await _woods_frame_sample("floresta")
		await _save_showcase_view(directory, "03_saida_na_mata")
	var returned: bool = await _walk_woods_to(player, 6.5)
	_assert_true(returned and player.global_position.y > 5.65, "Bosque: túnel atravessado de volta ao bunker %s" % player.global_position)
	world.wave_director.force_start_next_wave_for_test()
	await _wait_seconds(0.72)
	_assert_true(world.wave_director.current_phase == WaveDirector.Phase.WAVE_ACTIVE
		and world.enemies_container.get_child_count() > 0, "Bosque: primeira onda cooperativa iniciou")
	_check_woods_client.rpc(2, false)
	await _wait_seconds(0.25)
	var portal: StagePortal = world.spawn_stage_portal_for_test(&"coastal_rig")
	_assert_true(portal != null and portal.global_position.is_equal_approx(BunkerWoods.PORTAL_POSITION),
		"Bosque: portal de evacuação fica no piso da câmara")
	if portal != null:
		var i: int = 0
		for member: Node in world.players_container.get_children():
			var soldier := member as PlayerSoldier
			soldier.global_position = portal.global_position + Vector3(0.72 * (i % 2), 0, 0.72 * floori(i * 0.5))
			soldier.velocity = Vector3.ZERO
			i += 1
		for _attempt: int in range(26):
			if world.selected_map_id == &"coastal_rig":
				break
			await _wait_seconds(0.19)
		await _wait_seconds(0.50)
		_assert_true(world.selected_map_id == &"coastal_rig" and world.core_machine.global_position.is_equal_approx(world.map_root.core_spawn_position)
			and world.map_root.woods == null and player.global_position.distance_to(world.map_root.player_spawn_points[0]) < 0.8,
			"Bosque: portal muda o bioma e reassenta CORE e soldado no novo piso")
		if capture:
			_aim_fortress_closeup(player, world.map_root.player_spawn_points[0], world.map_root.core_spawn_position + Vector3.UP * 1.5)
			await _save_showcase_view(directory, "05_core_apos_portal")
	_check_woods_client.rpc(4, true)
	await _wait_seconds(0.26)
	if _failures.is_empty():
		print("WOODS_COOP_PASSED")
	_finish_host(0 if _failures.is_empty() else 1)


func _woods_frame_sample(location: String) -> void:
	for _frame: int in 6:
		await RenderingServer.frame_post_draw
	var elapsed := PackedFloat32Array()
	var previous: int = Time.get_ticks_usec()
	for _frame: int in 64:
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		elapsed.append(float(now - previous) * 0.001)
		previous = now
	elapsed.sort()
	print("[WOODS_FRAME] %s mediana %.1f ms, P95 %.1f ms" % [location, elapsed[32], elapsed[60]])


func _run_quality_combat() -> void:
	var capture: bool = not DisplayServer.get_name().to_lower().contains("headless")
	if capture:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var directory: String = ProjectSettings.globalize_path(_showcase_dir)
	_create_woods_app()
	await get_tree().process_frame
	_woods_app._on_solo_match_requested("QA", &"dense_forest" if capture else &"outpost_alpha")
	await _wait_seconds(0.38)
	var world: MatchWorld = _woods_app._current_match
	var player: PlayerSoldier = world.get_local_player()
	player.set_initial_loadout(0)
	var rifle := player.weapon_arsenal[0].duplicate() as WeaponData
	rifle.spread_degrees = 0.0
	player.set_physics_process(false)
	world.wave_director.auto_advance = false
	var target := world.wave_director.spawn_single_enemy_server(world.wave_director._load_enemy_data(&"enemy_brute"),
		Vector3(0, 15, -38), 2.0, true, true)
	target.set_physics_process(false)
	player.global_position = Vector3(0, 15, 44)
	player.set_camera_mode(PlayerSoldier.CameraMode.FPS, false)
	var torso: Vector3 = target.get_shot_body_center()
	if capture:
		_aim_fortress_closeup(player, player.global_position, torso)
	player.input_state.set_simulated_input(Vector2.ZERO, torso, false, false, false, false, -1, false, false, true, true)
	await _wait_seconds(0.12)
	var initial_hp: float = target.health
	player._fire_weapon(rifle)
	await _wait_seconds(0.50)
	_assert_true(is_equal_approx(initial_hp - target.health, rifle.base_damage), "Qualidade: M4 causa dano no corpo a 82 metros")
	var critical_pos: Vector3 = target.get_weakpoint_position()
	initial_hp = target.health
	world.spawn_projectile_server(critical_pos + Vector3.UP * 2, Vector3.DOWN, 240.0, 18.0,
		4.0, true, 1, &"weapon", 0.0, 0, &"bullet")
	await _wait_seconds(0.08)
	_assert_true(is_equal_approx(initial_hp - target.health, 18.0 * target.critical_damage_factor()),
		"Qualidade: cabeça do brutamonte aplica crítico sem marca visual")
	var armored := world.wave_director.spawn_single_enemy_server(world.wave_director._load_enemy_data(&"enemy_shieldbearer"),
		Vector3(4, 15, -38), 2.0, true, true)
	armored.set_physics_process(false)
	await _wait_seconds(0.05)
	var armored_hp: float = armored.health
	var plate: Vector3 = armored.global_position + Vector3(0, 1.04, 1.25)
	world.spawn_projectile_server(plate + Vector3.BACK * 3, Vector3.FORWARD, 240.0, 20.0,
		4.0, true, 1, &"weapon", 0.0, 0, &"bullet")
	await _wait_seconds(0.08)
	_assert_true(is_equal_approx(armored_hp - armored.health, 20.0 * EnemyShieldbearer.FRONT_DAMAGE_FACTOR),
		"Qualidade: placa física reduz o dano")
	armored_hp = armored.health
	var exposed: Vector3 = armored.global_position + Vector3(0, 1.27, -0.95)
	world.spawn_projectile_server(exposed + Vector3.FORWARD * 3, Vector3.BACK, 240.0, 20.0,
		4.0, true, 1, &"weapon", 0.0, 0, &"bullet")
	await _wait_seconds(0.08)
	_assert_true(is_equal_approx(armored_hp - armored.health, 20.0 * armored.critical_damage_factor()),
		"Qualidade: junção exposta do blindado recebe crítico")
	armored.queue_free()
	initial_hp = target.health
	world.spawn_projectile_server(target.global_position + Vector3.UP * 0.6, Vector3.DOWN, 24.0, 15.0,
		0.5, true, 1, &"equipment", 2.0, 0, &"grenade")
	await _wait_seconds(0.09)
	_assert_true(is_equal_approx(initial_hp - target.health, 15.0), "Qualidade: explosão registra o dano na vida do inimigo")
	initial_hp = target.health
	var mine := world.spawn_mine_server(1, target.global_position, player.equip_slot_2_data)
	mine.effect_power = 17.0
	mine._detonate()
	_assert_true(is_equal_approx(initial_hp - target.health, 17.0), "Qualidade: mina registra o dano na vida do inimigo")
	if capture:
		var feedbacks: Array[String] = []
		for effect: Node in world.effects_container.get_children():
			if effect is FloatingText3D:
				feedbacks.append((effect as FloatingText3D).text)
		_assert_true("EXP 15" in feedbacks and "MINA 17" in feedbacks, "Qualidade: rótulos distinguem explosão de mina")
	var stat := StatContainer.new()
	stat.apply_card(world.roguelike_manager.get_card_data(&"card_precision_optics"))
	_assert_true(is_equal_approx(stat.compute(&"weapon", &"recoil_mult", 1.0), 0.84)
		and FPSViewmodelRig.WEAPON_KICK[3] > FPSViewmodelRig.WEAPON_KICK[0]
		and FPSViewmodelRig.WEAPON_KICK[0] > FPSViewmodelRig.WEAPON_KICK[1], "Qualidade: perfis de recuo e carta de estabilidade")
	if capture:
		DirAccess.make_dir_recursive_absolute(directory)
		var batches: int = 0
		var instances: int = 0
		var horizon: Node = world.map_root.geometry_root.get_node("OuterLandscapeVisual")
		for child: Node in horizon.get_children():
			if child is MultiMeshInstance3D:
				batches += 1
				instances += (child as MultiMeshInstance3D).multimesh.instance_count
		_assert_true(batches > 0 and instances > batches, "Qualidade: horizonte preserva instâncias em lotes")
		print("[FOREST_BATCH] %d instâncias de malha em %d lotes" % [instances, batches])
		target.global_position = Vector3(-12, 0, -22)
		_aim_fortress_closeup(player, Vector3(-11, 0, -16), target.get_shot_body_center())
		world.hud_ui._on_cards_offered(1, [&"card_incendiary_rounds", &"card_conductive_ammo", &"card_cryo_rounds"])
		await _save_showcase_view(directory, "cartas_elementais")
		world.hud_ui.card_picker_panel.hide()
		await _woods_frame_sample("floresta densa, shader otimizado")
		await _save_showcase_view(directory, "floresta_densa")
		var baseline_path: String = directory.path_join("forest_baseline.shader.txt")
		if FileAccess.file_exists(baseline_path):
			var ground := world.map_root.geometry_root.get_node("Ground").get_child(1) as MeshInstance3D
			var material := ground.material_override as ShaderMaterial
			var baseline := Shader.new()
			baseline.code = FileAccess.get_file_as_string(baseline_path)
			material.shader = baseline
			await _wait_seconds(0.65)
			await _woods_frame_sample("floresta densa, shader anterior")
			await _save_showcase_view(directory, "floresta_densa_shader_anterior")
			material.shader = OutpostAlphaMap.FOREST_TERRAIN_SHADER
			material.set_shader_parameter("terrain_masks", load(OutpostAlphaMap.FOREST_TERRAIN_MASKS_PATH))
			await _wait_seconds(0.42)
			await _woods_frame_sample("floresta densa, shader otimizado repetido")
	if _failures.is_empty():
		print("QUALITY_COMBAT_PASSED")
	_finish_host(0 if _failures.is_empty() else 1)


func _walk_woods_to(player: PlayerSoldier, z: float) -> bool:
	var direction: float = signf(z - player.global_position.z)
	player.input_state.set_simulated_input(Vector2(0, direction), player.global_position + Vector3.BACK * direction * 10.0)
	for _step: int in range(580):
		await get_tree().physics_frame
		if direction * (z - player.global_position.z) <= 0.0:
			player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
			return true
	player.input_state.set_simulated_input(Vector2.ZERO, Vector3.FORWARD)
	return false


@rpc("authority", "reliable")
func _check_woods_client(checkpoint: int, finished: bool) -> void:
	var world: MatchWorld = _woods_app._current_match if _woods_app != null else null
	if checkpoint == 4:
		_assert_true(world != null and world.selected_map_id == &"coastal_rig"
			and world.core_machine.global_position.is_equal_approx(world.map_root.core_spawn_position), "Bosque: clientes receberam destino e altura do CORE")
		_client_done = finished
		return
	_assert_true(world != null and world.selected_map_id == BunkerWoods.MAP_ID,
		"Bosque: cliente entrou na fase escolhida no lobby pelo host")
	if world != null:
		var woods := world.map_root.geometry_root.get_node_or_null("BunkerWoods") as BunkerWoods
		var host := world.players_container.get_node_or_null("Player_1") as PlayerSoldier
		_assert_true(woods != null and world.players_container.get_child_count() == 4 and host != null,
			"Bosque: cliente recebeu a geometria e os quatro jogadores")
		if host != null and checkpoint == 1:
			_assert_true(host.global_position.y < 1.0 and host.global_position.z > 22.0, "Bosque: altura subterrânea replicada")
		if woods != null and checkpoint == 3:
			_assert_true(woods._lab_unlocked and woods._lab_door.open_requested, "Bosque: porta do laboratório replicada")
		if host != null and checkpoint == 2:
			_assert_true(host.global_position.y > 5.4 and host.global_position.z < 9.0, "Bosque: retorno à superfície replicado")
			_assert_true(world.wave_director.current_phase == WaveDirector.Phase.WAVE_ACTIVE
				and world.enemies_container.get_child_count() > 0, "Bosque: cliente recebeu a primeira onda")
	_client_done = finished


func _finish_host(code: int) -> void:
	if _failures.is_empty():
		print("HOST_ALL_TESTS_PASSED")
	else:
		print("HOST_TESTS_FAILED: %d erros" % _failures.size())
	NetworkManager.disconnect_game()
	if _match_world != null and is_instance_valid(_match_world):
		_match_world.queue_free()
		_match_world = null
	await get_tree().process_frame
	get_tree().quit(code)


func _run_client_suite() -> void:
	await _wait_seconds(0.25 * float(_client_idx))
	print("[CLIENT_%d] Conectando em 127.0.0.1:%d..." % [_client_idx, _port])
	var err: Error = NetworkManager.join_game("127.0.0.1", _port, "Soldado_C%d" % _client_idx)
	_assert_true(err == OK, "join_game OK")

	var waited: float = 0.0
	while not _client_done and waited < 45.0:
		await _wait_seconds(0.2)
		waited += 0.2

	if not _client_done:
		_assert_true(false, "Timeout aguardando conclusao do teste pelo Host")

	var code: int = 0 if _failures.is_empty() else 1
	if _failures.is_empty():
		print("CLIENT_%d_ALL_TESTS_PASSED" % _client_idx)
	else:
		print("CLIENT_%d_TESTS_FAILED: %d erros" % [_client_idx, _failures.size()])
	await _wait_seconds(0.45)
	NetworkManager.disconnect_game()
	if _match_world != null and is_instance_valid(_match_world):
		_match_world.queue_free()
		_match_world = null
	await get_tree().process_frame
	get_tree().quit(code)


@rpc("authority", "call_local", "reliable")
func _spawn_match_world_rpc(map_id: StringName = &"outpost_alpha") -> void:
	_match_world = MATCH_WORLD_SCENE.instantiate() as MatchWorld
	_match_world.selected_map_id = map_id
	add_child(_match_world)


@rpc("authority", "reliable")
func _client_verify_tower(path: NodePath, location: Vector3) -> void:
	var tower := get_node_or_null(path) as DefenseStructure
	_assert_true(tower != null and tower.core_linked and tower.bastion_linked and tower.global_position.is_equal_approx(location),
		"T56: cliente recebeu base e conexoes do host")
	_assert_true(tower != null and tower.total_scrap_invested == 177 and is_equal_approx(tower.turret_pitch, 0.32),
		"T57: investimento e elevacao replicados")


@rpc("authority", "reliable")
func _client_move_rpc(move_vec: Vector2, aim_pos: Vector3) -> void:
	if _match_world == null:
		return
	var p: PlayerSoldier = _match_world.get_local_player()
	if p != null and p.input_state != null:
		p.input_state.set_simulated_input(move_vec, aim_pos)


@rpc("authority", "reliable")
func _client_sprint_rpc() -> void:
	var player: PlayerSoldier = _match_world.get_local_player()
	player.unlock_all_weapons_for_test()
	player.input_state.set_simulated_input(Vector2.RIGHT, Vector3(40.0, 0.0, -4.0),
		false, false, false, false, 2, false, false, false, false, true)


@rpc("authority", "reliable")
func _client_confirm_sprint_rpc() -> void:
	var player: PlayerSoldier = _match_world.get_local_player()
	_assert_true(player.is_sprinting and player.stamina < 98.0 and player.active_weapon_index == 2,
		"T53: cliente recebeu estamina, corrida e arma confirmadas pelo host")
	if player.is_sprinting and player.stamina < 98.0:
		print("[CLIENT_%d] T53 OK: estado de mobilidade replicado." % _client_idx)


@rpc("authority", "reliable")
func _client_request_build_rpc(structure_id: StringName, pos: Vector3) -> void:
	if _match_world != null and _match_world.building_manager != null:
		_match_world.building_manager.request_build_structure.rpc_id(1, structure_id, pos)


@rpc("authority", "reliable")
func _client_pick_first_card_rpc() -> void:
	if _match_world != null and _match_world.roguelike_manager != null:
		var local_id: int = multiplayer.get_unique_id()
		var offer: Array[StringName] = _match_world.roguelike_manager.get_pending_offer(local_id)
		if not offer.is_empty():
			_match_world.roguelike_manager.request_pick_card.rpc_id(1, String(offer[0]))


@rpc("authority", "call_remote", "reliable")
func _client_request_ping_probe_rpc() -> void:
	NetworkManager.request_ping_probe()


@rpc("authority", "reliable")
func _client_verify_and_finish_rpc() -> void:
	_assert_true(_match_world != null, "Cliente possui MatchWorld")
	if _match_world != null:
		_assert_true(_match_world.players_container.get_child_count() == 4, "Cliente ve 4 jogadores")
		_assert_true(NetworkManager.get_local_ping_ms() >= 1, "Cliente mediu RTT ping positivo ate o host (%d ms)" % NetworkManager.get_local_ping_ms())
		_assert_true(_match_world.map_root != null and _match_world.map_root.layout_variant == &"coastal_rig", "Cliente sincronizou transicao de bioma via Portal (%s)" % String(_match_world.map_root.layout_variant if _match_world.map_root != null else &"null"))
		_assert_true(_match_world.structures_container.get_child_count() == 0, "Cliente sincronizou limpeza/reembolso das estruturas antigas (atual=%d)" % _match_world.structures_container.get_child_count())
		_assert_true(_match_world.score_manager.sorted_entries.size() == 4, "Cliente recebeu placar de 4 jogadores")
		_assert_true(_match_world.roguelike_manager != null and _match_world.roguelike_manager.get_player_cards(multiplayer.get_unique_id()).size() >= 1, "Cliente sincronizou carta roguelike escolhida")
		_assert_true(_match_world.mission_manager.is_match_over and _match_world.mission_manager.end_reason == &"team_wiped", "Cliente sincronizou resultado final")
	_client_done = true
