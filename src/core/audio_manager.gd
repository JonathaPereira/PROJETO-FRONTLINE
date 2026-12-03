extends Node
## Gerenciador central de áudio tático procedural (Etapa 6).
## Sintetiza AudioStreamWAV leves em tempo de inicialização (sem arquivos externos)
## e mantém pools 2D/3D sem overhead em execução --headless.

const MIX_RATE: int = 22050
const POOL_2D_SIZE: int = 8
const POOL_3D_SIZE: int = 8

var master_volume_linear: float = 0.80
var music_volume_linear: float = 0.65
var sfx_volume_linear: float = 0.85
var is_muted: bool = false

var _streams: Dictionary = {} # StringName -> AudioStreamWAV
var _music_streams: Dictionary = {} # StringName -> AudioStream
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _music_players: Array[AudioStreamPlayer] = []
var _music_active_idx: int = 0
var _current_music_id: StringName = &""
var _music_tween: Tween = null
var _cursor_2d: int = 0
var _cursor_3d: int = 0
var _core_alarm_cd: float = 0.0
var _hit_marker_cd: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if _is_headless():
		return

	_build_pools()
	_build_music_players()
	_synthesize_all_sfx()
	_load_music_tracks()
	_connect_bus_events()
	_apply_volume_to_pools()


func _process(delta: float) -> void:
	_core_alarm_cd = maxf(0.0, _core_alarm_cd - delta)
	_hit_marker_cd = maxf(0.0, _hit_marker_cd - delta)


func set_master_volume(val: float) -> void:
	master_volume_linear = clampf(val, 0.0, 1.0)
	_apply_volume_to_pools()


func set_music_volume(val: float) -> void:
	music_volume_linear = clampf(val, 0.0, 1.0)
	_apply_volume_to_pools()


func set_sfx_volume(val: float) -> void:
	sfx_volume_linear = clampf(val, 0.0, 1.0)
	_apply_volume_to_pools()


func get_effective_volume_linear() -> float:
	return clampf(master_volume_linear * sfx_volume_linear, 0.0, 1.0)


func get_effective_music_linear() -> float:
	return clampf(master_volume_linear * music_volume_linear, 0.0, 1.0)


func play_music(track_id: StringName, fade_time: float = 1.2) -> void:
	if _is_headless() or track_id == _current_music_id:
		return
	var stream: AudioStream = _music_streams.get(track_id, null) as AudioStream
	if stream == null or _music_players.size() < 2:
		return
	_current_music_id = track_id
	var next_idx: int = 1 - _music_active_idx
	var old_p: AudioStreamPlayer = _music_players[_music_active_idx]
	var new_p: AudioStreamPlayer = _music_players[next_idx]
	_music_active_idx = next_idx

	var target_db: float = -80.0 if (is_muted or get_effective_music_linear() <= 0.01) else linear_to_db(get_effective_music_linear())
	new_p.stream = stream
	new_p.volume_db = -48.0
	new_p.play()

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(new_p, "volume_db", target_db, fade_time)
	if old_p.playing:
		_music_tween.tween_property(old_p, "volume_db", -50.0, fade_time)
		_music_tween.chain().tween_callback(func() -> void: old_p.stop())


func stop_music() -> void:
	_current_music_id = &""
	for mp: AudioStreamPlayer in _music_players:
		mp.stop()


func toggle_mute() -> bool:
	is_muted = not is_muted
	_apply_volume_to_pools()
	return is_muted


func play_sfx(sfx_id: StringName, pitch_jitter: float = 0.06) -> void:
	var eff: float = get_effective_volume_linear()
	if _is_headless() or is_muted or eff <= 0.01:
		return
	var stream: AudioStreamWAV = _streams.get(sfx_id, null) as AudioStreamWAV
	if stream == null or _pool_2d.is_empty():
		return
	if sfx_id == &"hit_marker":
		if _hit_marker_cd > 0.0:
			return
		_hit_marker_cd = 0.055

	var player: AudioStreamPlayer = _pool_2d[_cursor_2d]
	_cursor_2d = (_cursor_2d + 1) % _pool_2d.size()
	player.stream = stream
	player.pitch_scale = clampf(1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.7, 1.4)
	player.volume_db = linear_to_db(eff)
	player.play()


func play_sfx_3d(sfx_id: StringName, world_pos: Vector3, pitch_jitter: float = 0.08) -> void:
	var eff: float = get_effective_volume_linear()
	if _is_headless() or is_muted or eff <= 0.01:
		return
	var stream: AudioStreamWAV = _streams.get(sfx_id, null) as AudioStreamWAV
	if stream == null or _pool_3d.is_empty():
		return

	var player: AudioStreamPlayer3D = _pool_3d[_cursor_3d]
	_cursor_3d = (_cursor_3d + 1) % _pool_3d.size()
	player.global_position = world_pos
	player.stream = stream
	player.pitch_scale = clampf(1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.7, 1.4)
	player.volume_db = linear_to_db(eff)
	player.play()


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _build_pools() -> void:
	for i: int in range(POOL_2D_SIZE):
		var p2 := AudioStreamPlayer.new()
		p2.name = "Sfx2D_%d" % i
		add_child(p2)
		_pool_2d.append(p2)

	for i: int in range(POOL_3D_SIZE):
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Sfx3D_%d" % i
		p3.unit_size = 12.0
		p3.max_distance = 55.0
		add_child(p3)
		_pool_3d.append(p3)


func _build_music_players() -> void:
	for i: int in range(2):
		var mp := AudioStreamPlayer.new()
		mp.name = "MusicPlayer_%d" % i
		add_child(mp)
		_music_players.append(mp)


func _load_music_tracks() -> void:
	var paths: Dictionary = {
		&"menu": "res://assets/audio/music/menu_frontline.ogg",
		&"combat": "res://assets/audio/music/combat_tactical.ogg",
		&"boss": "res://assets/audio/music/boss_suspense.mp3",
	}
	for k: StringName in paths.keys():
		var p: String = str(paths[k])
		if ResourceLoader.exists(p):
			var st := load(p) as AudioStream
			if st != null:
				if st is AudioStreamOggVorbis:
					(st as AudioStreamOggVorbis).loop = true
				elif st is AudioStreamMP3:
					(st as AudioStreamMP3).loop = true
				_music_streams[k] = st


func _apply_volume_to_pools() -> void:
	var eff: float = get_effective_volume_linear()
	var db: float = -80.0 if (is_muted or eff <= 0.01) else linear_to_db(eff)
	for p2: AudioStreamPlayer in _pool_2d:
		p2.volume_db = db
	for p3: AudioStreamPlayer3D in _pool_3d:
		p3.volume_db = db

	var m_eff: float = get_effective_music_linear()
	var m_db: float = -80.0 if (is_muted or m_eff <= 0.01) else linear_to_db(m_eff)
	if not _music_players.is_empty() and _music_active_idx < _music_players.size():
		var active_mp: AudioStreamPlayer = _music_players[_music_active_idx]
		if active_mp != null and active_mp.playing:
			active_mp.volume_db = m_db


func _connect_bus_events() -> void:
	EventBus.core_under_attack.connect(func(_pos: Vector3) -> void:
		if _core_alarm_cd <= 0.0:
			_core_alarm_cd = 1.6
			play_sfx(&"core_alarm", 0.02)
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
		play_music(&"boss", 1.4)
	)
	EventBus.stage_portal_spawned.connect(func(_pos: Vector3, _biome: String) -> void:
		play_sfx(&"portal_open", 0.0)
	)
	EventBus.stage_transition_started.connect(func(_id: StringName, _name: String, _stage: int) -> void:
		play_sfx(&"portal_warp", 0.0)
	)


static func get_required_sfx_ids() -> Array[StringName]:
	return [
		&"weapon_assault", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper",
		&"explosion", &"hit_marker", &"build_placed", &"upgrade_done",
		&"card_pick", &"core_alarm", &"boss_warning", &"pickup_scrap",
		&"dash", &"shield_break", &"boss_stomp", &"ui_hover", &"ui_click",
		&"portal_open", &"portal_warp",
	]


func _synthesize_all_sfx() -> void:
	_streams[&"weapon_assault"] = _synth_tone(0.11, 210.0, 95.0, 0.35, 0.40)
	_streams[&"weapon_plasma"] = _synth_tone(0.14, 780.0, 320.0, 0.12, 0.34)
	_streams[&"weapon_grenade"] = _synth_tone(0.22, 160.0, 55.0, 0.45, 0.45)
	_streams[&"weapon_sniper"] = _synth_tone(0.18, 920.0, 140.0, 0.38, 0.46)
	_streams[&"explosion"] = _synth_tone(0.36, 130.0, 38.0, 0.85, 0.55)
	_streams[&"hit_marker"] = _synth_tone(0.055, 1180.0, 1480.0, 0.08, 0.25)
	_streams[&"build_placed"] = _synth_chime([330.0, 495.0], 0.14, 0.32)
	_streams[&"upgrade_done"] = _synth_chime([440.0, 660.0, 880.0], 0.20, 0.36)
	_streams[&"card_pick"] = _synth_chime([523.25, 659.25, 783.99], 0.24, 0.36)
	_streams[&"core_alarm"] = _synth_chime([620.0, 460.0], 0.26, 0.34)
	_streams[&"boss_warning"] = _synth_tone(0.55, 180.0, 85.0, 0.20, 0.52)
	_streams[&"pickup_scrap"] = _synth_chime([587.3, 880.0], 0.18, 0.35)
	_streams[&"dash"] = _synth_tone(0.13, 360.0, 170.0, 0.55, 0.28)
	_streams[&"shield_break"] = _synth_tone(0.32, 680.0, 110.0, 0.40, 0.45)
	_streams[&"boss_stomp"] = _synth_tone(0.28, 92.0, 30.0, 0.65, 0.52)
	_streams[&"ui_hover"] = _synth_tone(0.04, 660.0, 740.0, 0.05, 0.14)
	_streams[&"ui_click"] = _synth_chime([520.0, 820.0], 0.08, 0.22)
	_streams[&"portal_open"] = _synth_chime([392.0, 587.3, 783.99, 1046.5], 0.42, 0.36)
	_streams[&"portal_warp"] = _synth_tone(0.55, 190.0, 960.0, 0.24, 0.42)


func _synth_tone(
	duration: float,
	freq_start: float,
	freq_end: float,
	noise_mix: float,
	gain: float
) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(duration * float(MIX_RATE)))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	for i: int in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var env: float = pow(1.0 - t, 1.7)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += (TAU * freq) / float(MIX_RATE)
		var osc: float = sin(phase)
		var n: float = _rng.randf_range(-1.0, 1.0)
		var sample_f: float = clampf((osc * (1.0 - noise_mix) + n * noise_mix) * env * gain, -1.0, 1.0)
		var sample_i: int = clampi(int(sample_f * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_i)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _synth_chime(freqs: Array[float], duration: float, gain: float) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(duration * float(MIX_RATE)))
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var notes: int = maxi(1, freqs.size())
	var phase: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var note_idx: int = clampi(int(t * float(notes)), 0, notes - 1)
		var freq: float = freqs[note_idx]
		var local_t: float = fmod(t * float(notes), 1.0)
		var env: float = sin(PI * clampf(local_t, 0.0, 1.0)) * (1.0 - t * 0.35)
		phase += (TAU * freq) / float(MIX_RATE)
		var sample_f: float = clampf(sin(phase) * env * gain, -1.0, 1.0)
		var sample_i: int = clampi(int(sample_f * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_i)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
