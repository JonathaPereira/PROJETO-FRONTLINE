class_name EncounterAudioMix
extends RefCounted
## Curvas de pressão e transição musical usadas pelo mixer local.

const MIN_TRACK_SECONDS: float = 4.5
const BOSS_ENTER_SECONDS: float = 0.40
const BOSS_EXIT_SECONDS: float = 1.30
const DUCK_ATTACK: float = 0.075
const DUCK_RELEASE: float = 1.15
const CORE_ALARM_DUCK_DB: float = -8.0
const BOSS_WARNING_DUCK_DB: float = -6.5
const EXPLOSION_DUCK_DB: float = -4.5

var _boss_confirmed: bool = false
var _boss_change_time: float = 0.0


func reset() -> void:
	_boss_confirmed = false
	_boss_change_time = 0.0


func observe_boss(boss_present: bool, delta: float) -> bool:
	if boss_present == _boss_confirmed:
		_boss_change_time = 0.0
		return _boss_confirmed
	_boss_change_time += delta
	var hold: float = BOSS_ENTER_SECONDS if boss_present else BOSS_EXIT_SECONDS
	if _boss_change_time >= hold:
		_boss_confirmed = boss_present
		_boss_change_time = 0.0
	return _boss_confirmed


static func wanted_track(in_encounter: bool, match_over: bool, boss_confirmed: bool, current: StringName, track_age: float) -> StringName:
	if not in_encounter or match_over:
		return &"menu"
	if boss_confirmed:
		return &"boss"
	if current == &"boss" and track_age < MIN_TRACK_SECONDS:
		return current
	return &"combat"


static func pressure(active_wave: bool, living_enemies: int, players: int, shield_ratio: float, hull_ratio: float, core_state: int) -> float:
	var expected: float = 14.0 + 5.0 * float(maxi(0, players - 1))
	var enemy_pressure: float = clampf(float(living_enemies) / expected, 0.0, 1.0)
	var core_pressure: float = maxf(0.48 * (1.0 - shield_ratio) + 0.68 * (1.0 - hull_ratio), core_state_pressure(core_state))
	if not active_wave:
		return clampf(0.10 + core_pressure * 0.18, 0.0, 1.0)
	return clampf(0.28 + enemy_pressure * 0.45 + core_pressure * 0.36, 0.0, 1.0)


static func core_state_pressure(core_state: int) -> float:
	match core_state:
		CoreMachine.CoreState.UNDER_ATTACK:
			return 0.20
		CoreMachine.CoreState.SHIELD_COMPROMISED:
			return 0.46
		CoreMachine.CoreState.CRITICAL, CoreMachine.CoreState.DESTROYED:
			return 0.86
	return 0.0


static func music_gain_db(track: StringName, intensity: float, debrief: bool) -> float:
	if debrief:
		return -13.0
	match track:
		&"combat":
			return lerpf(-15.0, -4.4, clampf(intensity, 0.0, 1.0))
		&"boss":
			return lerpf(-10.0, -4.8, clampf(intensity, 0.0, 1.0))
	return -7.0


static func super_horde_pressure(base_pressure: float) -> float:
	return minf(1.0, base_pressure + 0.18)


static func pressure_layer_weight(intensity: float, in_fight: bool) -> float:
	return smoothstep(0.32, 0.91, clampf(intensity, 0.0, 1.0)) if in_fight else 0.0


static func duck_step(current: float, target: float, delta: float) -> float:
	var response: float = DUCK_ATTACK if target < current else DUCK_RELEASE
	return lerpf(current, target, 1.0 - exp(-maxf(delta, 0.0) / response))
