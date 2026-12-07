extends Node
## Detecta em tempo real o dispositivo de entrada ativo (Teclado+Mouse ou Controle Xbox)
## e centraliza alternância de modo de janela / fullscreen (`F11`) (DEC-010).

enum InputMode {
	KEYBOARD_MOUSE,
	GAMEPAD,
}

signal input_mode_changed(new_mode: InputMode)
signal fullscreen_changed(is_fullscreen: bool)

const JOY_AXIS_DEADZONE: float = 0.25
const MOUSE_MOTION_THRESHOLD: float = 2.0

var current_mode: InputMode = InputMode.KEYBOARD_MOUSE
var active_joypad_device: int = 0
var ui_modal_open: bool = false
var match_loading: bool = false
var weapon_wheel_open: bool = false


func is_gameplay_input_blocked() -> bool:
	return ui_modal_open or weapon_wheel_open or match_loading


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		return

	if event is InputEventJoypadButton:
		var joy_button: InputEventJoypadButton = event
		if joy_button.pressed:
			active_joypad_device = joy_button.device
			_set_input_mode(InputMode.GAMEPAD)
		return

	if event is InputEventJoypadMotion:
		var joy_motion: InputEventJoypadMotion = event
		if absf(joy_motion.axis_value) >= JOY_AXIS_DEADZONE:
			active_joypad_device = joy_motion.device
			_set_input_mode(InputMode.GAMEPAD)
		return

	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			_set_input_mode(InputMode.KEYBOARD_MOUSE)
		return

	if event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event
		if mouse_motion.relative.length_squared() >= MOUSE_MOTION_THRESHOLD * MOUSE_MOTION_THRESHOLD:
			_set_input_mode(InputMode.KEYBOARD_MOUSE)


func is_using_gamepad() -> bool:
	return current_mode == InputMode.GAMEPAD


func is_fullscreen() -> bool:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func toggle_fullscreen() -> bool:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	var target_fullscreen: bool = not is_fullscreen()
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if target_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	fullscreen_changed.emit(target_fullscreen)
	return target_fullscreen


func _set_input_mode(new_mode: InputMode) -> void:
	if current_mode == new_mode:
		return
	current_mode = new_mode
	input_mode_changed.emit(current_mode)
