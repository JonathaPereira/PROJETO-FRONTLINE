extends Node
## Bateria automatizada de testes multiplayer — Etapa 4 (1 Host + 3 Clientes = 4 jogadores simultâneos).
## Executado via: Godot_console --headless tests/multiplayer_test_runner.tscn -- --role=host|client ...

const MATCH_WORLD_SCENE: PackedScene = preload("res://src/systems/multiplayer/match_world.tscn")

var _role: String = "host"
var _client_idx: int = 1
var _port: int = 7792
var _match_world: MatchWorld = null
var _failures: Array[String] = []
var _client_done: bool = false


func _ready() -> void:
	_parse_args()
	if _role == "solo":
		_run_solo_ui_suite()
	elif _role == "showcase":
		_run_showcase_capture()
	elif _role == "host":
		_run_host_suite()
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
		_assert_true(lobby.map_select != null and lobby.map_select.item_count == 5, "LobbyUI exibe os 5 biomas jogaveis")
		lobby.solo_btn.pressed.emit()
	await _wait_seconds(0.5)
	_assert_true(main_node._current_match != null, "Jogar Solo abriu MatchWorld")
	if main_node._current_match != null:
		var mw: MatchWorld = main_node._current_match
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
	main_node.queue_free()
	await get_tree().process_frame
	if _failures.is_empty():
		print("SOLO_UI_TEST_PASSED")
		get_tree().quit(0)
	else:
		print("SOLO_UI_TEST_FAILED")
		get_tree().quit(1)


func _run_showcase_capture() -> void:
	var shot_dir := "C:/Users/Jonatha/.gemini/antigravity/brain/25835bef-81a6-48e5-a03d-c9bb4160c8aa/scratch"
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

	main_node.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)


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
	_assert_true(rogue != null and rogue.card_catalog.size() == 24, "T13: Catalogo com 24 cartas carregadas (atual=%d)" % (rogue.card_catalog.size() if rogue != null else 0))
	rogue.offer_cards_for_wave([1, c1_id, c2_id, c3_id], 1)
	await _wait_seconds(0.35)
	_assert_true(not rogue.apply_card_pick_for_peer(1, &"carta_inexistente"), "T13: Carta fora da oferta rejeitada")
	var host_offer: Array[StringName] = rogue.get_pending_offer(1)
	_assert_true(host_offer.size() == 3, "T13: Host recebeu exatamente 3 opcoes de carta")
	if not host_offer.is_empty():
		_assert_true(rogue.apply_card_pick_for_peer(1, host_offer[0]), "T13: Host escolheu 1 carta valida")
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

	_assert_true(_match_world.hud_ui._weapon_slot_cards.size() == 4, "T28: HUD exibe 4 slots visuais de arma ativa")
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
	_assert_true(is_equal_approx(_match_world.wave_director.get_wave_hp_multiplier(5, true), 1.0), "T29: Onda 5 mantem escala 1.0x")
	_assert_true(_match_world.wave_director.get_wave_hp_multiplier(10, true) >= 3.0, "T29: Onda 10 Boss escala >= 3.0x HP")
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
	_assert_true(_match_world.wave_director.get_wave_hp_multiplier(1, false) >= 1.80, "T31: Escala exponencial Estagio 2 ativo (>=1.80x)")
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
	_assert_true(h_ui.core_panel.get_node_or_null("VBox/HPBarRow") != null, "T38: Pilha unificada HP + CORE no topo esquerdo")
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
	while not _client_done and waited < 30.0:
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
func _spawn_match_world_rpc() -> void:
	_match_world = MATCH_WORLD_SCENE.instantiate() as MatchWorld
	add_child(_match_world)


@rpc("authority", "reliable")
func _client_move_rpc(move_vec: Vector2, aim_pos: Vector3) -> void:
	if _match_world == null:
		return
	var p: PlayerSoldier = _match_world.get_local_player()
	if p != null and p.input_state != null:
		p.input_state.set_simulated_input(move_vec, aim_pos)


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


@rpc("authority", "reliable")
func _client_verify_and_finish_rpc() -> void:
	_assert_true(_match_world != null, "Cliente possui MatchWorld")
	if _match_world != null:
		_assert_true(_match_world.players_container.get_child_count() == 4, "Cliente ve 4 jogadores")
		_assert_true(_match_world.map_root != null and _match_world.map_root.layout_variant == &"coastal_rig", "Cliente sincronizou transicao de bioma via Portal (%s)" % String(_match_world.map_root.layout_variant if _match_world.map_root != null else &"null"))
		_assert_true(_match_world.structures_container.get_child_count() == 0, "Cliente sincronizou limpeza/reembolso das estruturas antigas (atual=%d)" % _match_world.structures_container.get_child_count())
		_assert_true(_match_world.score_manager.sorted_entries.size() == 4, "Cliente recebeu placar de 4 jogadores")
		_assert_true(_match_world.roguelike_manager != null and _match_world.roguelike_manager.get_player_cards(multiplayer.get_unique_id()).size() >= 1, "Cliente sincronizou carta roguelike escolhida")
		_assert_true(_match_world.mission_manager.is_match_over and _match_world.mission_manager.end_reason == &"team_wiped", "Cliente sincronizou resultado final")
	_client_done = true
