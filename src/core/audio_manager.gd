extends Node
## Centraliza o mixer local, as gravações e os pools de áudio 2D e 3D.

const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const SFX_HEADROOM_DB: float = -2.0
const CINEMATIC_SFX_PATH: String = "res://assets/audio/sfx"
const CINEMATIC_CUES: Dictionary = {
	&"shield_deflect": Vector2(0.11, -4.5),
	&"emp_sabotage": Vector2(0.34, -2.0),
	&"leaper_pounce": Vector2(0.20, -4.0),
	&"marksman_tier_up": Vector2(0.45, -10.0),
	&"act_stinger": Vector2(1.8, -8.5),
	&"super_horde_horn": Vector2(2.2, -6.0),
	&"field_objective_complete": Vector2(1.5, -7.0),
}
const STINGER_DUCKS: Dictionary = {
	&"act_stinger": Vector2(-6.8, 0.82),
	&"super_horde_horn": Vector2(-8.0, 1.12),
	&"field_objective_complete": Vector2(-5.5, 0.75),
}
const RECORDED_SFX_IDS: Array[StringName] = [
	&"build_placed", &"upgrade_done", &"card_pick", &"core_alarm", &"boss_warning", &"pickup_scrap",
	&"shield_break", &"boss_stomp", &"portal_open", &"portal_warp", &"turret_overload", &"loadout_unlock",
]
const MUSIC_INBOX: String = "assets/inbox/audio/music"
const BIOME_MUSIC_PATH: String = "res://assets/audio/music/biomes"
const BIOME_AMBIENCE_PATH: String = "res://assets/audio/ambience"
const AMBIENCE_GAIN_DB: float = -22.0
const BIOME_MUSIC_TRACKS: Dictionary = {
	&"outpost_alpha": &"biome_outpost_alpha",
	&"coastal_rig": &"biome_coastal_rig",
	&"dense_forest": &"biome_dense_forest",
	&"canyon_depot": &"biome_canyon_depot",
	&"lava_caldera": &"biome_lava_caldera",
}
const BIOME_AUDIO_ALIASES: Dictionary = {
	&"frontier_valley": &"canyon_depot",
	&"subterranean_bunker": &"outpost_alpha",
	&"circular_laboratory": &"outpost_alpha",
	&"iris_expedition": &"outpost_alpha",
	&"bunker_woods": &"biome_dense_forest",
}
const MUSIC_GAIN_OFFSETS_DB: Dictionary = {
	&"biome_outpost_alpha": -0.2,
	&"biome_dense_forest": -0.1,
	&"biome_canyon_depot": 0.1,
	&"biome_lava_caldera": 0.1,
}
const POOL_2D_SIZE: int = 16
const POOL_3D_SIZE: int = 16
const FOLEY_VOICE_LIMIT: int = 5
const FOLEY_CATEGORY_LIMITS := {&"steps": 3, &"impacts": 4, &"casings": 2, &"enemy_motion": 3, &"turrets": 3}
const CASING_LIMIT: int = 8
const FOLEY_PATH: String = "res://assets/audio/foley/"
const FOLEY_GAIN_DB := {
	&"steps": -11.0, &"impacts": -10.0, &"casings": -16.0, &"enemy_motion": -12.0, &"turrets": -8.5,
}
const ENEMY_AUDIO_PATH: String = "res://assets/audio/encounters/"
const MUFFLED_BUS: StringName = &"Frontline Occluded"
const REAR_BUS: StringName = &"Frontline Rear"
const ENEMY_MOVE_SPACING := {
	&"enemy_horde": 1.18, &"enemy_runner": 1.38, &"enemy_brute": 1.72,
	&"enemy_artillery": 1.48, &"enemy_support": 2.35, &"enemy_boss": 2.68,
}
const ENEMY_CUE_PROFILES := {
	&"enemy_saboteur": [&"enemy_artillery", &"enemy_support", &"enemy_support"],
	&"enemy_leaper": [&"enemy_runner", &"enemy_runner", &"enemy_horde"],
	&"enemy_shieldbearer": [&"enemy_brute", &"enemy_brute", &"enemy_brute"],
}
const TURRET_CUES: Array[StringName] = [&"turret_auto", &"turret_cannon", &"turret_cryo"]
const SPATIAL_MASK: int = 1 | 2
const OCCLUSION_INTERVAL: float = 0.055
const OCCLUSION_CHECKS_PER_TICK: int = 4
const ENCOUNTER_SAMPLE_INTERVAL: float = 0.20
const PRESSURE_TEXTURE_PATH: String = "res://assets/audio/music/pressure_texture.wav"
const NEW_CUES: Array[StringName] = [
	&"dry_fire", &"casing_drop", &"explosion", &"hit", &"hit_marker", &"critical_marker",
	&"dash", &"ui_click", &"ui_hover",
]

var master_volume_linear: float = 0.80
var music_volume_linear: float = 0.65
var sfx_volume_linear: float = 0.85
var is_muted: bool = false

var _streams: Dictionary = {} # StringName -> AudioStreamWAV
var _music_streams: Dictionary = {} # StringName -> AudioStream
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _music_players: Array[AudioStreamPlayer] = []
var _active_biome_track: StringName = &"combat"
var _active_ambience_id: StringName = &""
var _ambience_streams: Dictionary = {}
var _ambience_player: AudioStreamPlayer
var _ambience_outgoing: AudioStreamPlayer
var _ambience_tween: Tween
var _music_track_ids: Array[StringName] = [&"", &""]
var _music_weights: Array[float] = [0.0, 0.0]
var _encounter_mix := EncounterAudioMix.new()
var _encounter_sample_left: float = 0.0
var _music_track_age: float = 0.0
var _music_pressure_target: float = 0.0
var _pressure_texture: AudioStreamPlayer
var _pressure_weight: float = 0.0
var _music_intensity: float = 0.0
var _music_debrief: bool = false
var _duck_sources: Dictionary = {}
var _cinematic_next_play_msec: Dictionary = {}
var _duck_db: float = 0.0
var _spatial_listener: AudioListener3D
var _spatial_camera: Camera3D
var _spatial_focus: Node3D
var _occlusion_time_left: float = 0.0
var _occlusion_cursor: int = 0
var _occlusion_query: PhysicsRayQueryParameters3D
var _music_active_idx: int = 0
var _current_music_id: StringName = &""
var _music_tween: Tween = null
var _core_alarm_cd: float = 0.0
var _underwater_active: bool = false
var _underwater_sfx_fx_idx: int = -1
var _underwater_music_fx_idx: int = -1
var _water_splash_cd: float = 0.0
var _hit_marker_cd: float = 0.0
var _damage_audio_cd: float = 0.0
var _assault_last_shot_msec: Dictionary = {}
var _casings: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if _is_headless():
		set_physics_process(false)
		set_process(false)
		return

	process_priority = 20
	_build_audio_buses()
	_build_spatial_listener()
	_build_pools()
	_build_music_players()
	_load_sfx()
	_load_music_tracks()
	_connect_bus_events()
	_apply_bus_levels()


func _process(delta: float) -> void:
	_core_alarm_cd = maxf(0.0, _core_alarm_cd - delta)
	_hit_marker_cd = maxf(0.0, _hit_marker_cd - delta)
	_damage_audio_cd = maxf(0.0, _damage_audio_cd - delta)
	_water_splash_cd = maxf(0.0, _water_splash_cd - delta)
	_update_listener()
	_tick_encounter_music(delta)


func set_master_volume(val: float) -> void:
	master_volume_linear = clampf(val, 0.0, 1.0)
	_apply_bus_levels()


func set_music_volume(val: float) -> void:
	music_volume_linear = clampf(val, 0.0, 1.0)
	_apply_bus_levels()


func set_sfx_volume(val: float) -> void:
	sfx_volume_linear = clampf(val, 0.0, 1.0)
	_apply_bus_levels()


func get_effective_volume_linear() -> float:
	return clampf(master_volume_linear * sfx_volume_linear, 0.0, 1.0)


func get_effective_music_linear() -> float:
	return clampf(master_volume_linear * music_volume_linear, 0.0, 1.0)


static func get_music_track_for_biome(map_id: StringName) -> StringName:
	var resolved: StringName = BIOME_AUDIO_ALIASES.get(map_id, map_id)
	return BIOME_MUSIC_TRACKS.get(resolved, &"combat")


func set_active_biome_music(map_id: StringName, fade_time: float = 1.4) -> void:
	var resolved: StringName = BIOME_AUDIO_ALIASES.get(map_id, map_id)
	_active_biome_track = get_music_track_for_biome(resolved)
	if _is_headless():
		return
	if not _music_streams.has(_active_biome_track):
		_active_biome_track = &"combat"
	_play_biome_ambience(resolved, fade_time)
	if _current_music_id != &"boss":
		play_music(_active_biome_track, fade_time)


static func get_music_gain_offset_db(track_id: StringName) -> float:
	return MUSIC_GAIN_OFFSETS_DB.get(track_id, 0.0)


func play_music(track_id: StringName, fade_time: float = 1.2) -> void:
	if _is_headless():
		return
	if track_id == &"menu":
		_play_biome_ambience(&"", fade_time)
	if track_id == _current_music_id:
		return
	var stream := _music_streams.get(track_id) as AudioStream
	if stream == null or _music_players.size() < 2:
		return

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	var old_idx: int = _music_active_idx
	var next_idx: int = 1 - old_idx
	var new_player: AudioStreamPlayer = _music_players[next_idx]
	if _music_track_ids[next_idx] != track_id or not new_player.playing:
		new_player.stream = stream
		_music_weights[next_idx] = 0.0
		new_player.volume_db = -80.0
		new_player.play()
	_music_track_ids[next_idx] = track_id
	_current_music_id = track_id
	_music_active_idx = next_idx
	_music_track_age = 0.0

	var fade: float = maxf(0.06, fade_time)
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_method(_set_music_weight.bind(next_idx), _music_weights[next_idx], 1.0, fade)
	_music_tween.tween_method(_set_music_weight.bind(old_idx), _music_weights[old_idx], 0.0, fade)
	_music_tween.chain().tween_callback(_music_players[old_idx].stop)


func _set_music_weight(value: float, slot: int) -> void:
	_music_weights[slot] = value


func stop_music() -> void:
	_current_music_id = &""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	for i: int in _music_players.size():
		_music_weights[i] = 0.0
		_music_players[i].stop()
	if _pressure_texture != null:
		_pressure_texture.stop()
	_pressure_weight = 0.0
	_active_ambience_id = &""
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	if _ambience_player != null:
		_ambience_player.stop()
		_ambience_outgoing.stop()
		_ambience_player.set_meta(&"weight", 0.0)
		_ambience_outgoing.set_meta(&"weight", 0.0)


func _tick_encounter_music(delta: float) -> void:
	_music_track_age += delta
	_encounter_sample_left -= delta
	if _encounter_sample_left <= 0.0:
		_sample_encounter(ENCOUNTER_SAMPLE_INTERVAL - _encounter_sample_left)
		_encounter_sample_left = ENCOUNTER_SAMPLE_INTERVAL
	var target_duck_db: float = 0.0
	for cue: StringName in _duck_sources.keys():
		var source: Vector2 = _duck_sources[cue]
		source.y -= delta
		if source.y > 0.0:
			_duck_sources[cue] = source
			target_duck_db = minf(target_duck_db, source.x)
		else:
			_duck_sources.erase(cue)
	_duck_db = EncounterAudioMix.duck_step(_duck_db, target_duck_db, delta)
	_music_intensity = lerpf(_music_intensity, _music_pressure_target, 1.0 - exp(-delta / 0.8))
	var in_fight: bool = _current_music_id not in [&"", &"menu"] and not _music_debrief
	var pressure_target: float = EncounterAudioMix.pressure_layer_weight(_music_intensity, in_fight)
	_pressure_weight = lerpf(_pressure_weight, pressure_target, 1.0 - exp(-delta / 0.48))
	_apply_music_mix()


func _sample_encounter(elapsed: float) -> void:
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world == null or not is_instance_valid(world.wave_director):
		_encounter_mix.reset()
		_music_pressure_target = 0.0
		_music_debrief = false
		play_music(&"menu", 1.2)
		return
	var finished: bool = world.mission_manager.is_match_over or world.wave_director.current_phase == WaveDirector.Phase.COMPLETED
	_music_debrief = finished
	var living_enemies: int = 0
	var boss_present: bool = false
	for unit: Node in world.enemies_container.get_children():
		var enemy := unit as EnemyBase
		if enemy == null or enemy.health <= 0.0:
			continue
		living_enemies += 1
		boss_present = boss_present or enemy is EnemyBoss
	var boss_confirmed: bool = _encounter_mix.observe_boss(boss_present and not finished, elapsed)
	var wanted: StringName = EncounterAudioMix.wanted_track(true, finished, boss_confirmed, _current_music_id, _music_track_age)
	if wanted == &"combat":
		wanted = _active_biome_track
	if wanted != _current_music_id:
		play_music(wanted, 1.45 if wanted == &"boss" else 1.8)
	var core: CoreMachine = world.core_machine
	if core != null:
		var active_wave: bool = world.wave_director.current_phase == WaveDirector.Phase.WAVE_ACTIVE
		_music_pressure_target = EncounterAudioMix.pressure(
			active_wave, living_enemies, world.players_container.get_child_count(),
			core.shield / maxf(core.max_shield, 1.0), core.hull / maxf(core.max_hull, 1.0), core.core_state
		)
		if active_wave and world.wave_director.act_structure_enabled() and WaveDirector.is_super_horde_wave(world.wave_director.current_wave_index):
			_music_pressure_target = EncounterAudioMix.super_horde_pressure(_music_pressure_target)


func _apply_music_mix() -> void:
	for i: int in _music_players.size():
		var envelope: float = sqrt(_music_weights[i])
		var track_id: StringName = _music_track_ids[i]
		var mix_id: StringName = &"combat" if BIOME_MUSIC_TRACKS.values().has(track_id) else track_id
		var gain: float = EncounterAudioMix.music_gain_db(mix_id, _music_intensity, _music_debrief) + get_music_gain_offset_db(track_id)
		_music_players[i].volume_db = linear_to_db(maxf(0.0001, envelope)) + gain + _duck_db
	if _ambience_player != null:
		for deck: AudioStreamPlayer in [_ambience_player, _ambience_outgoing]:
			var weight: float = sqrt(float(deck.get_meta(&"weight", 0.0)))
			deck.volume_db = linear_to_db(maxf(0.0001, weight)) + AMBIENCE_GAIN_DB
	if _pressure_texture == null or _pressure_texture.stream == null:
		return
	_pressure_texture.volume_db = linear_to_db(maxf(0.0001, _pressure_weight)) - 14.5 + _duck_db
	if _pressure_weight > 0.045 and not _pressure_texture.playing:
		_pressure_texture.play()
	elif _pressure_weight < 0.018 and _pressure_texture.playing:
		_pressure_texture.stop()


func request_music_duck(cue: StringName, depth_db: float, duration: float) -> void:
	if _is_headless():
		return
	var held: Vector2 = _duck_sources.get(cue, Vector2.ZERO)
	_duck_sources[cue] = Vector2(minf(held.x, depth_db), maxf(held.y, duration))


func play_explosion_at(world_position: Vector3, radius: float) -> void:
	play_sfx_3d(&"explosion", world_position, 0.08, -1.5)
	if radius >= 3.5 and _spatial_listener != null and _spatial_listener.global_position.distance_squared_to(world_position) <= 23.0 * 23.0:
		request_music_duck(&"explosion", EncounterAudioMix.EXPLOSION_DUCK_DB, 0.32)


func toggle_mute() -> bool:
	is_muted = not is_muted
	_apply_bus_levels()
	return is_muted


static func uses_assault_burst_variant(previous_ms: int, now_ms: int) -> bool:
	var gap: int = now_ms - previous_ms
	return previous_ms >= 0 and gap > 0 and gap <= 220


func _resolve_assault_fire_playback(sfx_id: StringName, pitch_jitter: float, shooter_id: int) -> Dictionary:
	if sfx_id != &"weapon_assault":
		return {"id": sfx_id, "jitter": pitch_jitter, "gain_db": 0.0}
	var now_ms: int = Time.get_ticks_msec()
	var previous_ms: int = _assault_last_shot_msec.get(shooter_id, -1)
	_assault_last_shot_msec[shooter_id] = now_ms
	if uses_assault_burst_variant(previous_ms, now_ms) and _streams.has(&"weapon_assault_auto"):
		return {"id": &"weapon_assault_auto", "jitter": 0.038, "gain_db": -1.4}
	return {"id": &"weapon_assault", "jitter": 0.022, "gain_db": 0.0}


static func foley_category(sfx_id: StringName) -> StringName:
	if String(sfx_id).begins_with("enemy_move_"):
		return &"enemy_motion"
	if TURRET_CUES.has(sfx_id):
		return &"turrets"
	if String(sfx_id).begins_with("step_"):
		return &"steps"
	if String(sfx_id).begins_with("impact_"):
		return &"impacts"
	return &"casings" if sfx_id == &"casing_drop" else &""


static func cue_priority(sfx_id: StringName) -> int:
	if foley_category(sfx_id) != &"":
		return 0
	if STINGER_DUCKS.has(sfx_id):
		return 3
	if String(sfx_id).begins_with("weapon_") or sfx_id in [
		&"hit_marker", &"critical_marker", &"hit", &"core_alarm", &"boss_warning", &"shield_break",
		&"enemy_warn_boss", &"enemy_strike_boss", &"near_enemy_warning",
		&"emp_sabotage", &"leaper_pounce",
	]:
		return 2
	return 1


static func select_voice(slots: Array[StringName], cue: StringName) -> int:
	var priority: int = cue_priority(cue)
	var category: StringName = foley_category(cue)
	var room: int = -1
	var replace: int = -1
	var replace_priority: int = priority
	var foley_count: int = 0
	var category_count: int = 0
	for i: int in slots.size():
		var active: StringName = slots[i]
		if active == &"":
			if room < 0:
				room = i
			continue
		var active_priority: int = cue_priority(active)
		if active_priority < replace_priority:
			replace_priority = active_priority
			replace = i
		if category != &"" and active_priority == 0:
			foley_count += 1
			if category == foley_category(active):
				category_count += 1
	if category != &"" and (foley_count >= FOLEY_VOICE_LIMIT or category_count >= int(FOLEY_CATEGORY_LIMITS[category])):
		return -1
	return room if room >= 0 else replace


func play_sfx(sfx_id: StringName, pitch_jitter: float = 0.06, accent_db: float = 0.0, shooter_id: int = 0) -> void:
	_play_cue(sfx_id, pitch_jitter, accent_db, shooter_id, Vector3.INF)


func play_sfx_3d(sfx_id: StringName, world_pos: Vector3, pitch_jitter: float = 0.08, accent_db: float = 0.0, shooter_id: int = 0) -> void:
	_play_cue(sfx_id, pitch_jitter, accent_db, shooter_id, world_pos)


func play_cinematic_cue(cue: StringName, position_3d: Vector3 = Vector3.INF) -> void:
	if not CINEMATIC_CUES.has(cue) or _is_headless():
		return
	var now: int = Time.get_ticks_msec()
	if now < int(_cinematic_next_play_msec.get(cue, 0)):
		return
	var profile: Vector2 = CINEMATIC_CUES[cue]
	if not _play_cue(cue, 0.025 if position_3d.is_finite() else 0.0, profile.y, 0, position_3d):
		return
	_cinematic_next_play_msec[cue] = now + roundi(profile.x * 1000.0)
	var duck: Vector2 = STINGER_DUCKS.get(cue, Vector2.ZERO)
	if duck.y > 0.0:
		request_music_duck(cue, duck.x, duck.y)


func _play_cue(sfx_id: StringName, jitter: float, accent_db: float, shooter_id: int, position_3d: Vector3) -> bool:
	var effective_volume: float = get_effective_volume_linear()
	if _is_headless() or is_muted or effective_volume <= 0.01:
		return false
	if position_3d.is_finite() and _spatial_camera != null:
		var reach: float = spatial_profile(sfx_id).y
		if _spatial_listener.global_position.distance_squared_to(position_3d) > reach * reach:
			return false
	var resolved: Dictionary = _resolve_assault_fire_playback(sfx_id, jitter, shooter_id)
	var play_id: StringName = resolved["id"]
	var stream := _streams.get(play_id) as AudioStreamWAV
	if stream == null:
		return false
	if (play_id == &"hit_marker" and _hit_marker_cd > 0.0) or (play_id == &"hit" and _damage_audio_cd > 0.0):
		return false
	var pool: Array = _pool_3d if position_3d.is_finite() else _pool_2d
	var pool_cue: StringName = play_id
	if position_3d.is_finite() and String(play_id).begins_with("enemy_warn_"):
		if _spatial_listener.global_position.distance_squared_to(position_3d) < 12.0 * 12.0:
			pool_cue = &"near_enemy_warning"
	var slots: Array[StringName] = []
	for voice in pool:
		slots.append(voice.get_meta(&"pool_cue", &"") if voice.playing else &"")
	var slot: int = select_voice(slots, pool_cue)
	if slot < 0:
		return false
	if play_id in [&"hit_marker", &"critical_marker"]:
		_hit_marker_cd = 0.055
	elif play_id == &"hit":
		_damage_audio_cd = 0.18
	var player = pool[slot]
	var category: StringName = foley_category(play_id)
	var category_gain: float = FOLEY_GAIN_DB.get(category, 0.0)
	var cue_gain: float = float(resolved["gain_db"]) + category_gain + accent_db
	var use_jitter: float = resolved["jitter"]
	if player is AudioStreamPlayer3D:
		player.global_position = position_3d
		_configure_spatial_voice(player, play_id, position_3d)
	player.set_meta(&"pool_cue", pool_cue)
	player.set_meta(&"cue", play_id)
	player.set_meta(&"cue_gain", cue_gain)
	player.stream = stream
	player.pitch_scale = clampf(1.0 + _rng.randf_range(-use_jitter, use_jitter), 0.7, 1.4)
	player.volume_db = cue_gain + float(player.get_meta(&"space_gain", 0.0))
	player.play()
	return true


func play_player_foley(cue: StringName, at: Vector3, local: bool, accent_db: float = 0.0) -> void:
	if local:
		play_sfx(cue, 0.10, accent_db)
	else:
		play_sfx_3d(cue, at, 0.10, accent_db)


func schedule_casing(shooter: Node3D, position: Vector3, eject_direction: Vector3, local: bool) -> void:
	if _is_headless() or is_muted or _casings.size() >= CASING_LIMIT:
		return
	_casings.append({
		"shooter": weakref(shooter), "position": position, "local": local, "remaining": 1.05,
		"velocity": eject_direction * _rng.randf_range(1.4, 2.2) + Vector3.UP * 0.9,
	})


func _physics_process(delta: float) -> void:
	_update_spatial_voices(delta)
	if _casings.is_empty():
		return
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	for i: int in range(_casings.size() - 1, -1, -1):
		var casing: Dictionary = _casings[i]
		var shooter: WeakRef = casing["shooter"]
		if shooter.get_ref() == null or float(casing["remaining"]) <= 0.0:
			_casings.remove_at(i)
			continue
		var origin: Vector3 = casing["position"]
		var speed: Vector3 = casing["velocity"]
		speed.y -= 12.0 * delta
		var destination: Vector3 = origin + speed * delta
		var hit: Dictionary = SurfaceAudio.raycast_ground(space, origin, destination)
		if not hit.is_empty() and speed.y < 0.0 and (hit["normal"] as Vector3).y > 0.4:
			var contact: Vector3 = hit["position"]
			var material: StringName = SurfaceAudio.material_at(hit.get("collider") as Node, contact)
			var accent_db: float = -5.0 if material in [&"dirt", &"water", &"wood"] else 0.0
			play_player_foley(&"casing_drop", contact, casing["local"], accent_db)
			_casings.remove_at(i)
			continue
		if not hit.is_empty():
			var normal: Vector3 = hit["normal"]
			var contact: Vector3 = hit["position"]
			speed = speed.bounce(normal) * 0.48
			destination = contact + normal * 0.025
		casing["position"] = destination
		casing["velocity"] = speed
		casing["remaining"] = float(casing["remaining"]) - delta


func _build_audio_buses() -> void:
	var mus_idx: int = _ensure_audio_bus(MUSIC_BUS, &"Master")
	var sfx_idx: int = _ensure_audio_bus(SFX_BUS, &"Master")
	_underwater_sfx_fx_idx = _ensure_underwater_lowpass(sfx_idx)
	_underwater_music_fx_idx = _ensure_underwater_lowpass(mus_idx)
	var master: int = AudioServer.get_bus_index(&"Master")
	for i: int in AudioServer.get_bus_effect_count(master):
		var existing: AudioEffect = AudioServer.get_bus_effect(master, i)
		if existing is AudioEffectHardLimiter:
			existing.ceiling_db = -1.0
			AudioServer.set_bus_effect_enabled(master, i, true)
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.release = 0.12
	AudioServer.add_bus_effect(master, limiter)


func _ensure_underwater_lowpass(bus_idx: int) -> int:
	if bus_idx < 0:
		return -1
	for i: int in AudioServer.get_bus_effect_count(bus_idx):
		if AudioServer.get_bus_effect(bus_idx, i) is AudioEffectLowPassFilter:
			AudioServer.set_bus_effect_enabled(bus_idx, i, false)
			return i
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 540.0
	lp.resonance = 0.82
	AudioServer.add_bus_effect(bus_idx, lp)
	var idx: int = AudioServer.get_bus_effect_count(bus_idx) - 1
	AudioServer.set_bus_effect_enabled(bus_idx, idx, false)
	return idx


func set_underwater_filter(active: bool) -> void:
	if _underwater_active == active:
		return
	_underwater_active = active
	if _is_headless():
		return
	var sfx_idx: int = AudioServer.get_bus_index(SFX_BUS)
	if sfx_idx >= 0 and _underwater_sfx_fx_idx >= 0:
		AudioServer.set_bus_effect_enabled(sfx_idx, _underwater_sfx_fx_idx, active)
	var mus_idx: int = AudioServer.get_bus_index(MUSIC_BUS)
	if mus_idx >= 0 and _underwater_music_fx_idx >= 0:
		AudioServer.set_bus_effect_enabled(mus_idx, _underwater_music_fx_idx, active)


func is_underwater_filter_active() -> bool:
	return _underwater_active


func play_water_splash(world_pos: Vector3, entering: bool = true) -> void:
	if _is_headless() or _water_splash_cd > 0.0:
		return
	_water_splash_cd = 0.18
	var cue: StringName = &"impact_water" if entering else &"step_water_1"
	if not _streams.has(cue):
		cue = &"step_water_0"
	play_sfx_3d(cue, world_pos, 0.12, -2.5 if entering else -6.0)


func play_swim_stroke(world_pos: Vector3) -> void:
	if _is_headless():
		return
	var variant: int = _rng.randi_range(0, 2)
	var cue: StringName = SurfaceAudio.footstep_id(&"water", variant)
	play_sfx_3d(cue, world_pos, 0.14, -7.5)


func _ensure_audio_bus(bus_name: StringName, send: StringName) -> int:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, send)
	return index


func _build_spatial_listener() -> void:
	_spatial_listener = AudioListener3D.new()
	_spatial_listener.name = "FrontlineListener"
	add_child(_spatial_listener)
	_spatial_listener.make_current()
	_occlusion_query = PhysicsRayQueryParameters3D.new()
	_occlusion_query.collision_mask = SPATIAL_MASK
	_build_low_pass_bus(MUFFLED_BUS, 1950.0)
	_build_low_pass_bus(REAR_BUS, 4750.0)


func _build_low_pass_bus(bus_name: StringName, cutoff: float) -> void:
	var index: int = _ensure_audio_bus(bus_name, SFX_BUS)
	for i: int in AudioServer.get_bus_effect_count(index):
		if AudioServer.get_bus_effect(index, i) is AudioEffectLowPassFilter:
			return
	var filter := AudioEffectLowPassFilter.new()
	filter.cutoff_hz = cutoff
	filter.resonance = 0.71
	AudioServer.add_bus_effect(index, filter)


func _update_listener() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if camera != _spatial_camera:
		_spatial_camera = camera
		var rig := camera.get_parent() as Node3D
		var soldier := rig.get_parent() as PlayerSoldier if rig != null else null
		_spatial_focus = rig if soldier != null and soldier.camera_3d == camera else null
	var pose: Transform3D = camera.global_transform
	if is_instance_valid(_spatial_focus):
		var back := Vector3(pose.basis.z.x, 0.0, pose.basis.z.z)
		pose.origin = _spatial_focus.global_position + Vector3.UP * 2.45 + back.normalized() * 2.2
	_spatial_listener.global_transform = pose


static func spatial_profile(cue: StringName) -> Vector2:
	var category: StringName = foley_category(cue)
	match category:
		&"steps", &"casings":
			return Vector2(3.4, 19.0)
		&"enemy_motion":
			return Vector2(5.4, 29.0)
		&"impacts":
			return Vector2(5.0, 28.0)
		&"turrets":
			return Vector2(7.0, 41.0)
	match cue:
		&"explosion":
			return Vector2(12.0, 58.0)
		&"shield_deflect":
			return Vector2(6.4, 31.0)
		&"emp_sabotage", &"leaper_pounce":
			return Vector2(8.0, 39.0)
	if String(cue).begins_with("enemy_"):
		return Vector2(7.5, 41.0)
	return Vector2(8.8, 48.0)


static func relative_auditory_dot(listener_forward: Vector3, offset: Vector3) -> float:
	var flat_forward := Vector3(listener_forward.x, 0.0, listener_forward.z)
	var flat_source := Vector3(offset.x, 0.0, offset.z)
	if flat_forward.length_squared() < 0.001 or flat_source.length_squared() < 0.001:
		return 0.0
	return flat_forward.normalized().dot(flat_source.normalized())


static func space_gain_db(blocked: bool, behind: bool) -> float:
	return (-7.5 if blocked else 0.0) + (-2.0 if behind else 0.0)


func _configure_spatial_voice(player: AudioStreamPlayer3D, cue: StringName, position: Vector3) -> void:
	var profile: Vector2 = spatial_profile(cue)
	player.unit_size = profile.x
	player.max_distance = profile.y
	player.attenuation_filter_cutoff_hz = 12000.0
	player.attenuation_filter_db = -8.0
	player.panning_strength = 1.35 if not is_instance_valid(_spatial_focus) else 1.10
	var offset: Vector3 = position - _spatial_listener.global_position
	var behind: bool = _spatial_camera != null and relative_auditory_dot(-_spatial_listener.global_basis.z, offset) < -0.42
	player.bus = REAR_BUS if behind else SFX_BUS
	player.set_meta(&"behind", behind)
	player.set_meta(&"occluded", false)
	player.set_meta(&"space_gain", space_gain_db(false, behind))


func _update_spatial_voices(delta: float) -> void:
	if _pool_3d.is_empty() or not is_instance_valid(_spatial_camera):
		return
	_occlusion_time_left -= delta
	if _occlusion_time_left > 0.0:
		return
	_occlusion_time_left = OCCLUSION_INTERVAL
	var listener_pos: Vector3 = _spatial_listener.global_position
	var listener_forward: Vector3 = -_spatial_listener.global_basis.z
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var checked: int = 0
	for _slot: int in _pool_3d.size():
		var voice: AudioStreamPlayer3D = _pool_3d[_occlusion_cursor]
		_occlusion_cursor = (_occlusion_cursor + 1) % _pool_3d.size()
		if not voice.playing:
			continue
		var offset: Vector3 = voice.global_position - listener_pos
		var distance: float = offset.length()
		var blocked: bool = false
		if distance > 1.05 and distance < voice.max_distance:
			var ray_dir: Vector3 = offset / distance
			_occlusion_query.from = listener_pos + ray_dir * 0.12
			_occlusion_query.to = voice.global_position - ray_dir * 0.38
			blocked = not space.intersect_ray(_occlusion_query).is_empty()
		var heading: float = relative_auditory_dot(listener_forward, offset)
		var behind: bool = heading < (-0.25 if voice.get_meta(&"behind", false) else -0.42)
		var route: StringName = MUFFLED_BUS if blocked else (REAR_BUS if behind else SFX_BUS)
		if voice.bus != route:
			voice.bus = route
		voice.panning_strength = 1.35 if not is_instance_valid(_spatial_focus) else 1.10
		voice.set_meta(&"behind", behind)
		voice.set_meta(&"occluded", blocked)
		var gain: float = space_gain_db(blocked, behind)
		voice.set_meta(&"space_gain", gain)
		voice.volume_db = float(voice.get_meta(&"cue_gain", 0.0)) + gain
		checked += 1
		if checked >= OCCLUSION_CHECKS_PER_TICK:
			break


static func enemy_cue_id(enemy_id: StringName, event: StringName) -> StringName:
	var index: int = [&"move", &"warn", &"strike"].find(event)
	if index < 0:
		return &""
	var profile: StringName = enemy_id
	if ENEMY_CUE_PROFILES.has(enemy_id):
		profile = ENEMY_CUE_PROFILES[enemy_id][index]
	if not ENEMY_MOVE_SPACING.has(profile):
		return &""
	return StringName("enemy_%s_%s" % [event, String(profile).trim_prefix("enemy_")])


static func get_encounter_sfx_ids() -> Array[StringName]:
	var ids: Array[StringName] = TURRET_CUES.duplicate()
	for enemy_id: StringName in ENEMY_MOVE_SPACING:
		for event: StringName in [&"move", &"warn", &"strike"]:
			ids.append(enemy_cue_id(enemy_id, event))
	return ids


func play_enemy_cue(enemy_id: StringName, event: StringName, source: Vector3) -> void:
	if _is_headless():
		return
	if enemy_id == &"enemy_leaper" and event == &"strike":
		play_cinematic_cue(&"leaper_pounce", source)
		return
	var cue: StringName = enemy_cue_id(enemy_id, event)
	if cue.is_empty():
		return
	var accent: float = -8.0 if event == &"warn" else -6.0
	var distance_sq: float = _spatial_listener.global_position.distance_squared_to(source)
	if distance_sq <= 12.0 * 12.0:
		accent += 2.5
	if enemy_id == &"enemy_boss" and event == &"warn" and distance_sq <= 22.0 * 22.0:
		request_music_duck(&"boss_warning", EncounterAudioMix.BOSS_WARNING_DUCK_DB, 0.55)
	play_sfx_3d(cue, source, 0.07, 0.0 if event == &"move" else accent)


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _build_pools() -> void:
	for i: int in range(POOL_2D_SIZE):
		var p2 := AudioStreamPlayer.new()
		p2.name = "Sfx2D_%d" % i
		p2.bus = SFX_BUS
		add_child(p2)
		_pool_2d.append(p2)

	for i: int in range(POOL_3D_SIZE):
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Sfx3D_%d" % i
		p3.bus = SFX_BUS
		p3.unit_size = 12.0
		p3.max_distance = 55.0
		add_child(p3)
		_pool_3d.append(p3)


func _build_music_players() -> void:
	for i: int in range(2):
		var mp := AudioStreamPlayer.new()
		mp.name = "MusicPlayer_%d" % i
		mp.bus = MUSIC_BUS
		add_child(mp)
		_music_players.append(mp)
	_pressure_texture = AudioStreamPlayer.new()
	_pressure_texture.name = "PressureTexture"
	_pressure_texture.bus = MUSIC_BUS
	_pressure_texture.volume_db = -80.0
	add_child(_pressure_texture)
	_ambience_player = _create_ambience_deck("Ambience")
	_ambience_outgoing = _create_ambience_deck("AmbienceCrossfade")


func _create_ambience_deck(node_name: String) -> AudioStreamPlayer:
	var deck := AudioStreamPlayer.new()
	deck.name = node_name
	deck.bus = SFX_BUS
	deck.volume_db = -80.0
	deck.set_meta(&"weight", 0.0)
	add_child(deck)
	return deck


func _play_biome_ambience(map_id: StringName, fade_time: float) -> void:
	if _ambience_player == null or map_id == _active_ambience_id:
		return
	_active_ambience_id = map_id
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	var stream := _ambience_streams.get(map_id) as AudioStreamWAV
	if stream != null:
		var previous: AudioStreamPlayer = _ambience_player
		_ambience_player = _ambience_outgoing
		_ambience_outgoing = previous
		if _ambience_player.stream != stream or not _ambience_player.playing:
			_ambience_player.stream = stream
			_ambience_player.volume_db = -80.0
			_ambience_player.set_meta(&"weight", 0.0)
			_ambience_player.play()
	var fade: float = maxf(0.06, fade_time)
	_ambience_tween = create_tween().set_parallel(true)
	_ambience_tween.tween_method(_set_ambience_weight.bind(_ambience_player), float(_ambience_player.get_meta(&"weight")), 1.0 if stream != null else 0.0, fade)
	_ambience_tween.tween_method(_set_ambience_weight.bind(_ambience_outgoing), float(_ambience_outgoing.get_meta(&"weight")), 0.0, fade)
	var cleanup: Tween = _ambience_tween.chain()
	cleanup.tween_callback(_ambience_outgoing.stop)
	if stream == null:
		cleanup.tween_callback(_ambience_player.stop)


func _set_ambience_weight(weight: float, deck: AudioStreamPlayer) -> void:
	deck.set_meta(&"weight", weight)


func _load_music_tracks() -> void:
	var paths: Dictionary = {
		&"menu": "res://assets/audio/music/menu_frontline.ogg",
		&"combat": "res://assets/audio/music/combat_tactical.ogg",
		&"boss": "res://assets/audio/music/boss_suspense.mp3",
	}
	for map_id: StringName in BIOME_MUSIC_TRACKS:
		var track_id: StringName = BIOME_MUSIC_TRACKS[map_id]
		paths[track_id] = BIOME_MUSIC_PATH.path_join("%s.ogg" % track_id)
		var ambience_path: String = BIOME_AMBIENCE_PATH.path_join("ambience_%s.wav" % map_id)
		if ResourceLoader.exists(ambience_path):
			var ambience := load(ambience_path) as AudioStreamWAV
			if ambience != null:
				_set_wav_loop(ambience)
				_ambience_streams[map_id] = ambience
	for track_id: StringName in paths:
		var path: String = paths[track_id]
		var stream: AudioStream = _load_music_override(path.get_file().get_basename())
		if stream == null and ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
			stream.loop = true
			_music_streams[track_id] = stream
	var texture := load(PRESSURE_TEXTURE_PATH) as AudioStreamWAV
	if texture != null:
		_set_wav_loop(texture)
		_pressure_texture.stream = texture


static func _set_wav_loop(stream: AudioStreamWAV) -> void:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)


static func _load_music_override(stem: String, folders: PackedStringArray = PackedStringArray()) -> AudioStream:
	if folders.is_empty():
		folders = PackedStringArray(["res://" + MUSIC_INBOX])
		if not OS.has_feature("editor"):
			folders.insert(0, OS.get_executable_path().get_base_dir().path_join(MUSIC_INBOX))
	for folder: String in folders:
		for extension: String in ["ogg", "mp3"]:
			var path: String = folder.path_join("%s.%s" % [stem, extension])
			var stream: AudioStream
			if ResourceLoader.exists(path):
				stream = load(path) as AudioStream
			elif FileAccess.file_exists(path):
				stream = AudioStreamOggVorbis.load_from_file(path) if extension == "ogg" else AudioStreamMP3.load_from_file(path)
			if stream != null and stream.get_length() > 0.0:
				return stream
	return null


func _apply_bus_levels() -> void:
	if _is_headless():
		return
	var master: int = AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(master, is_muted)
	AudioServer.set_bus_volume_db(master, linear_to_db(maxf(master_volume_linear, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC_BUS), linear_to_db(maxf(music_volume_linear, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(SFX_BUS), linear_to_db(maxf(sfx_volume_linear, 0.0001)) + SFX_HEADROOM_DB)


func _connect_bus_events() -> void:
	EventBus.local_player_damaged.connect(func(_amount: float) -> void: play_sfx(&"hit", 0.07, -3.0))
	EventBus.core_under_attack.connect(func(_pos: Vector3) -> void:
		if _core_alarm_cd <= 0.0:
			_core_alarm_cd = 1.6
			play_sfx(&"core_alarm", 0.02)
			request_music_duck(&"core_alarm", EncounterAudioMix.CORE_ALARM_DUCK_DB, 0.78)
	)
	EventBus.structure_event.connect(func(ev_type: StringName, pos: Vector3, _pid: int) -> void:
		if ev_type == &"built":
			play_sfx_3d(&"build_placed", pos, 0.04)
		elif ev_type == &"upgraded":
			play_sfx_3d(&"upgrade_done", pos, 0.03)
		elif ev_type == &"dismantled":
			play_sfx_3d(&"build_placed", pos, 0.06)
		elif ev_type == &"destroyed":
			play_sfx_3d(&"explosion", pos, 0.06)
	)
	EventBus.card_selected.connect(func(pid: int, _cid: StringName) -> void:
		if pid == NetworkManager.get_local_peer_id():
			play_sfx(&"card_pick", 0.02)
	)
	EventBus.boss_warning_triggered.connect(func(_bid: StringName) -> void:
		play_sfx(&"boss_warning", 0.0)
		request_music_duck(&"boss_warning", EncounterAudioMix.BOSS_WARNING_DUCK_DB, 0.85)
	)
	EventBus.stage_portal_spawned.connect(func(_pos: Vector3, _biome: String) -> void:
		play_sfx(&"portal_open", 0.0)
	)
	EventBus.stage_transition_started.connect(func(_id: StringName, _name: String, _stage: int) -> void:
		play_sfx(&"portal_warp", 0.0)
	)
	EventBus.act_changed.connect(func(act: int, _title: String, _subtitle: String) -> void:
		if act > 1:
			play_cinematic_cue(&"act_stinger")
	)
	EventBus.super_horde_started.connect(func(_wave_index: int) -> void:
		play_cinematic_cue(&"super_horde_horn")
	)
	EventBus.field_objective_resolved.connect(func(success: bool, _title: String, _reward: String) -> void:
		if success:
			play_cinematic_cue(&"field_objective_complete")
	)
	EventBus.loadout_feedback.connect(func(peer_id: int, success: bool, _message: String) -> void:
		if peer_id == NetworkManager.get_local_peer_id():
			play_sfx(&"loadout_unlock" if success else &"empty_click", 0.0)
	)


static func get_weapon_fire_sfx_id(weapon_idx: int) -> StringName:
	var sfx_ids: Array[StringName] = [&"weapon_assault", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper"]
	return sfx_ids[clampi(weapon_idx, 0, sfx_ids.size() - 1)]


static func get_foley_sfx_ids() -> Array[StringName]:
	var ids: Array[StringName] = NEW_CUES.duplicate()
	for material: StringName in SurfaceAudio.FOOTSTEPS:
		for variant: int in range(3):
			ids.append(SurfaceAudio.footstep_id(material, variant))
	for material: StringName in SurfaceAudio.IMPACTS:
		ids.append(SurfaceAudio.impact_id(material))
	return ids


static func get_required_sfx_ids() -> Array[StringName]:
	return [
		&"weapon_assault", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper",
		&"explosion", &"hit", &"hit_marker", &"critical_marker", &"dry_fire", &"casing_drop",
		&"build_placed", &"upgrade_done",
		&"card_pick", &"core_alarm", &"boss_warning", &"pickup_scrap",
		&"dash", &"shield_break", &"boss_stomp", &"ui_hover", &"ui_click",
		&"portal_open", &"portal_warp",
		&"reload_mag_out", &"reload_mag_in", &"reload_bolt_rack",
		&"reload_plasma_cell", &"reload_drum_spin",
	]


func _load_sfx() -> void:
	_streams[&"weapon_assault"] = load("res://assets/audio/weapons/weapon_assault.wav")
	_streams[&"weapon_assault_auto"] = load("res://assets/audio/weapons/weapon_assault_auto.wav")
	_streams[&"weapon_plasma"] = load("res://assets/audio/weapons/weapon_plasma.wav")
	_streams[&"weapon_grenade"] = load("res://assets/audio/weapons/weapon_grenade.wav")
	_streams[&"weapon_sniper"] = load("res://assets/audio/weapons/weapon_sniper.wav")
	_streams[&"reload_mag_out"] = load("res://assets/audio/weapons/reload_mag_out.wav")
	_streams[&"reload_mag_in"] = load("res://assets/audio/weapons/reload_mag_in.wav")
	_streams[&"reload_bolt_rack"] = load("res://assets/audio/weapons/reload_bolt_rack.wav")
	_streams[&"reload_plasma_cell"] = load("res://assets/audio/weapons/reload_plasma_cell.wav")
	_streams[&"reload_drum_spin"] = load("res://assets/audio/weapons/reload_drum_spin.wav")
	for id: StringName in RECORDED_SFX_IDS:
		_streams[id] = load(CINEMATIC_SFX_PATH.path_join("%s.wav" % id))
	for id: StringName in CINEMATIC_CUES:
		_streams[id] = load(CINEMATIC_SFX_PATH.path_join("%s.wav" % id))
	for id: StringName in get_foley_sfx_ids():
		_streams[id] = load(FOLEY_PATH.path_join("%s.wav" % id))
	for id: StringName in get_encounter_sfx_ids():
		_streams[id] = load(ENEMY_AUDIO_PATH.path_join("%s.wav" % id))
