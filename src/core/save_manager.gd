extends Node
## Gerenciador de Persistência e Meta-Progressão Horizontal (Etapa 7).
## Salva preferências locais (nome, volume, tela cheia) e carreira do comandante em JSON
## sem vantagens numéricas injustas entre iniciantes e veteranos (GDD Seção 12).

signal profile_updated

const RANK_TITLES: Array[String] = [
	"Recruta",
	"Soldado de Linha",
	"Cabo Tático",
	"Sargento de Cerco",
	"Subtenente Frontline",
	"Tenente Frontline",
	"Capitão de Posto",
	"Major de Operações",
	"Comandante Alfa",
	"Marechal Orbital",
]

var save_path: String = "user://frontline_profile.json"
var profile: Dictionary = {}


func _ready() -> void:
	_reset_defaults()
	if not _is_headless():
		load_profile()
		_apply_loaded_settings_to_engine()


func set_save_path_for_test(custom_path: String) -> void:
	save_path = custom_path
	_reset_defaults()


func _reset_defaults() -> void:
	profile = {
		"version": 1,
		"settings": {
			"player_name": "Soldado",
			"master_volume": 0.80,
			"music_volume": 0.65,
			"sfx_volume": 0.85,
			"is_muted": false,
			"fullscreen": false,
			"gamepad_aim_sensitivity": 1.0,
			"gamepad_move_sensitivity": 1.0,
			"gamepad_deadzone": 0.22,
			"aim_assist_enabled": true,
			"aim_assist_strength": 0.55,
			"camera_zoom": 1.0,
			"camera_mode": "isometric",
			"fps_mouse_sensitivity": 1.0,
			"fps_fov": 82.0,
			"fps_gamepad_sensitivity": 1.0,
			"fps_head_bob_enabled": true,
			"show_perf_telemetry": true,
			"primary_weapon_index": 0,
			"arsenal_progression_mode": true,
		},
		"career": {
			"matches_played": 0,
			"victories": 0,
			"defeats": 0,
			"total_kills": 0,
			"total_structures_built": 0,
			"best_score": 0,
			"command_xp": 0,
			"commander_rank": 1,
			"story_mission_unlocked": 1,
			"story_missions_completed": [],
		},
	}


func load_profile() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var f: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var raw: String = f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false

	var data: Dictionary = parsed
	if data.has("settings") and data["settings"] is Dictionary:
		var s: Dictionary = profile["settings"]
		for k: String in (data["settings"] as Dictionary).keys():
			s[k] = (data["settings"] as Dictionary)[k]
	if data.has("career") and data["career"] is Dictionary:
		var c: Dictionary = profile["career"]
		for k: String in (data["career"] as Dictionary).keys():
			c[k] = (data["career"] as Dictionary)[k]
	profile_updated.emit()
	return true


func save_profile() -> bool:
	var f: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(profile, "\t"))
	f.close()
	return true


func get_player_name() -> String:
	var s: Dictionary = profile.get("settings", {})
	var n: String = str(s.get("player_name", "Soldado")).strip_edges()
	return n if not n.is_empty() else "Soldado"


func get_career() -> Dictionary:
	return (profile.get("career", {}) as Dictionary).duplicate()


func get_rank_title(rank_val: int = -1) -> String:
	var r: int = rank_val if rank_val > 0 else int((profile.get("career", {}) as Dictionary).get("commander_rank", 1))
	var idx: int = clampi(r - 1, 0, RANK_TITLES.size() - 1)
	return RANK_TITLES[idx]


func update_settings(p_name: String, volume: float, muted: bool, fullscreen: bool) -> void:
	var s: Dictionary = profile["settings"]
	var clean_name: String = p_name.strip_edges()
	if not clean_name.is_empty():
		s["player_name"] = clean_name
	s["master_volume"] = clampf(volume, 0.0, 1.0)
	s["is_muted"] = muted
	s["fullscreen"] = fullscreen
	if not _is_headless():
		save_profile()
	profile_updated.emit()


func save_audio_settings() -> void:
	var s: Dictionary = profile["settings"]
	s["master_volume"] = AudioManager.master_volume_linear
	s["music_volume"] = AudioManager.music_volume_linear
	s["sfx_volume"] = AudioManager.sfx_volume_linear
	s["is_muted"] = AudioManager.is_muted
	if not _is_headless():
		save_profile()
	profile_updated.emit()


func get_music_volume() -> float:
	return clampf(float(get_setting("music_volume", 0.65)), 0.0, 1.0)


func get_unlocked_story_mission() -> int:
	var c: Dictionary = profile.get("career", {})
	return maxi(1, int(c.get("story_mission_unlocked", 1)))


func is_story_mission_completed(mission_idx: int) -> bool:
	var c: Dictionary = profile.get("career", {})
	var done: Array = c.get("story_missions_completed", [])
	return done.has(mission_idx) or done.has(float(mission_idx))


func record_story_mission_victory(mission_idx: int, persist_to_disk: bool = true) -> void:
	if mission_idx <= 0:
		return
	var c: Dictionary = profile["career"]
	var done: Array = c.get("story_missions_completed", [])
	if not is_story_mission_completed(mission_idx):
		done.append(mission_idx)
	c["story_missions_completed"] = done
	c["story_mission_unlocked"] = clampi(maxi(get_unlocked_story_mission(), mission_idx + 1), 1, 3)
	if persist_to_disk:
		save_profile()
	profile_updated.emit()


func get_setting(key: String, default_val: Variant = null) -> Variant:
	var s: Dictionary = profile.get("settings", {})
	return s.get(key, default_val)


func get_sfx_volume() -> float:
	return clampf(float(get_setting("sfx_volume", 0.85)), 0.0, 1.0)


func get_gamepad_aim_sensitivity() -> float:
	return clampf(float(get_setting("gamepad_aim_sensitivity", 1.0)), 0.4, 2.0)


func get_gamepad_move_sensitivity() -> float:
	return clampf(float(get_setting("gamepad_move_sensitivity", 1.0)), 0.6, 1.4)


func get_gamepad_deadzone() -> float:
	return clampf(float(get_setting("gamepad_deadzone", 0.22)), 0.10, 0.35)


func is_aim_assist_enabled() -> bool:
	return bool(get_setting("aim_assist_enabled", true))


func get_aim_assist_strength() -> float:
	return clampf(float(get_setting("aim_assist_strength", 0.55)), 0.0, 1.0)


func get_camera_zoom() -> float:
	return clampf(float(get_setting("camera_zoom", 1.0)), 0.55, 1.40)


func get_camera_mode() -> String:
	var mode_s: String = str(get_setting("camera_mode", "isometric")).to_lower()
	return "fps" if mode_s == "fps" else "isometric"


func is_fps_camera_mode() -> bool:
	return get_camera_mode() == "fps"


func get_fps_mouse_sensitivity() -> float:
	return clampf(float(get_setting("fps_mouse_sensitivity", 1.0)), 0.4, 2.0)


func get_fps_fov() -> float:
	return clampf(float(get_setting("fps_fov", 82.0)), 70.0, 105.0)


func get_fps_gamepad_sensitivity() -> float:
	return clampf(float(get_setting("fps_gamepad_sensitivity", 1.0)), 0.4, 2.0)


func is_fps_head_bob_enabled() -> bool:
	return bool(get_setting("fps_head_bob_enabled", true))


func is_perf_telemetry_enabled() -> bool:
	return bool(get_setting("show_perf_telemetry", true))


func get_primary_weapon_index() -> int:
	return clampi(int(get_setting("primary_weapon_index", 0)), 0, 3)


func is_arsenal_progression_enabled() -> bool:
	return bool(get_setting("arsenal_progression_mode", true))


func set_setting(key: String, value: Variant, persist: bool = true) -> void:
	var s: Dictionary = profile["settings"]
	s[key] = value
	_apply_loaded_settings_to_engine()
	if persist and not _is_headless():
		save_profile()
	profile_updated.emit()


func reset_settings_to_default(persist: bool = true) -> void:
	var prev_career: Dictionary = (profile.get("career", {}) as Dictionary).duplicate()
	var prev_name: String = get_player_name()
	_reset_defaults()
	profile["career"] = prev_career
	(profile["settings"] as Dictionary)["player_name"] = prev_name
	_apply_loaded_settings_to_engine()
	if persist and not _is_headless():
		save_profile()
	profile_updated.emit()


func record_match_result(victory: bool, local_entry: Dictionary, persist_to_disk: bool = true) -> Dictionary:
	var c: Dictionary = profile["career"]
	var prev_rank: int = int(c.get("commander_rank", 1))
	var match_score: int = int(local_entry.get("score", 0))
	var match_kills: int = int(local_entry.get("kills", 0))
	var match_built: int = int(local_entry.get("structures_built", 0))

	c["matches_played"] = int(c.get("matches_played", 0)) + 1
	if victory:
		c["victories"] = int(c.get("victories", 0)) + 1
	else:
		c["defeats"] = int(c.get("defeats", 0)) + 1

	c["total_kills"] = int(c.get("total_kills", 0)) + match_kills
	c["total_structures_built"] = int(c.get("total_structures_built", 0)) + match_built
	c["best_score"] = maxi(int(c.get("best_score", 0)), match_score)

	var xp_gained: int = 150 + (250 if victory else 0) + int(match_score / 25)
	c["command_xp"] = int(c.get("command_xp", 0)) + xp_gained
	var new_rank: int = clampi(1 + int(int(c["command_xp"]) / 500), 1, RANK_TITLES.size())
	c["commander_rank"] = new_rank

	if persist_to_disk:
		save_profile()
	profile_updated.emit()

	return {
		"xp_gained": xp_gained,
		"total_xp": int(c["command_xp"]),
		"new_rank": new_rank,
		"rank_title": get_rank_title(new_rank),
		"rank_up": new_rank > prev_rank,
	}


func _apply_loaded_settings_to_engine() -> void:
	var s: Dictionary = profile.get("settings", {})
	AudioManager.set_master_volume(float(s.get("master_volume", 0.80)))
	AudioManager.set_music_volume(float(s.get("music_volume", 0.65)))
	AudioManager.set_sfx_volume(float(s.get("sfx_volume", 0.85)))
	if bool(s.get("is_muted", false)) != AudioManager.is_muted:
		AudioManager.toggle_mute()
	if not _is_headless():
		var want_fs: bool = bool(s.get("fullscreen", false))
		if want_fs != InputDeviceManager.is_fullscreen():
			InputDeviceManager.toggle_fullscreen()


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")
