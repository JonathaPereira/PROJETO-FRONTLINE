class_name ChronoWarpOverlay
extends Control
## Animação cinematográfica em tela cheia de viagem no tempo / salto dimensional (SP20).
## Combina túnel de dobra GLSL (`chrono_warp.gdshader`), telemetria cronológica e stretch de FOV.

const WARP_TOTAL_DURATION: float = 2.15

var is_warping: bool = false
var warp_progress: float = 0.0

var _elapsed: float = 0.0
var _target_name: String = ""
var _stage_num: int = 2
var _shader_rect: ColorRect = null
var _shader_mat: ShaderMaterial = null
var _title_lbl: Label = null
var _clock_lbl: Label = null
var _sub_lbl: Label = null
var _center_box: VBoxContainer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 120
	visible = false

	_shader_rect = ColorRect.new()
	_shader_rect.name = "ChronoWarpShaderRect"
	_shader_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_rect.color = Color.WHITE
	var sh := load("res://assets/shaders/chrono_warp.gdshader") as Shader
	if sh != null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh
		_shader_rect.material = _shader_mat
	add_child(_shader_rect)

	var center := CenterContainer.new()
	center.name = "ChronoCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.03, 0.06, 0.12, 0.72)
	pstyle.border_color = Color(0.28, 0.90, 1.0, 0.85)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(8)
	pstyle.content_margin_left = 28
	pstyle.content_margin_right = 28
	pstyle.content_margin_top = 16
	pstyle.content_margin_bottom = 16
	plate.add_theme_stylebox_override("panel", pstyle)
	center.add_child(plate)

	_center_box = VBoxContainer.new()
	_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_box.add_theme_constant_override("separation", 6)
	_center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_center_box)

	var disp_f: Font = FrontlineTheme.get_display_font()
	var sub_f: Font = FrontlineTheme.get_subheader_font()

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 30)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	_title_lbl.modulate = Color(0.86, 0.98, 1.0)
	_center_box.add_child(_title_lbl)

	_clock_lbl = Label.new()
	_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_lbl.add_theme_font_size_override("font_size", 18)
	if disp_f != null:
		_clock_lbl.add_theme_font_override("font", disp_f)
	_clock_lbl.modulate = Color(1.0, 0.84, 0.34)
	_center_box.add_child(_clock_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	if sub_f != null:
		_sub_lbl.add_theme_font_override("font", sub_f)
	_sub_lbl.modulate = Color(0.45, 0.92, 1.0)
	_center_box.add_child(_sub_lbl)


func play_time_warp(target_sector_name: String, stage_num: int = 2) -> void:
	_target_name = target_sector_name
	_stage_num = stage_num
	_elapsed = 0.0
	warp_progress = 0.0
	is_warping = true
	visible = true
	_apply_visual_state(0.0)


func set_preview_progress(p: float, target_sector_name: String = "ESTAÇÃO OCEÂNICA", stage_num: int = 2) -> void:
	_target_name = target_sector_name
	_stage_num = stage_num
	warp_progress = clampf(p, 0.0, 1.0)
	_elapsed = warp_progress * WARP_TOTAL_DURATION
	is_warping = true
	visible = true
	_apply_visual_state(warp_progress)


func stop_warp() -> void:
	is_warping = false
	warp_progress = 0.0
	visible = false
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("intensity", 0.0)
		_shader_mat.set_shader_parameter("flash_amount", 0.0)


func _process(delta: float) -> void:
	if not is_warping:
		return
	_elapsed += delta
	warp_progress = clampf(_elapsed / WARP_TOTAL_DURATION, 0.0, 1.0)
	_apply_visual_state(warp_progress)
	if warp_progress >= 1.0:
		stop_warp()


func _apply_visual_state(p: float) -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x > 1.0 and vp_size.y > 1.0:
		position = Vector2.ZERO
		size = vp_size
		if _shader_rect != null:
			_shader_rect.position = Vector2.ZERO
			_shader_rect.size = vp_size
		var center_node := get_node_or_null("ChronoCenter") as Control
		if center_node != null:
			center_node.position = Vector2.ZERO
			center_node.size = vp_size

	# Curva de 3 fases: 0..0.55 aceleração no túnel -> 0.55..0.72 clarão de singularidade -> 0.72..1.0 materialização
	var ramp_in: float = smoothstep(0.0, 0.24, p)
	var ramp_out: float = 1.0 - smoothstep(0.76, 1.0, p)
	var tunnel_intensity: float = clampf(minf(ramp_in, ramp_out), 0.0, 1.0)

	var flash: float = 0.0
	if p >= 0.48 and p <= 0.78:
		var ft: float = (p - 0.48) / 0.30
		flash = pow(sin(PI * clampf(ft, 0.0, 1.0)), 1.7) * 0.92

	if _shader_mat != null:
		_shader_mat.set_shader_parameter("progress", p)
		_shader_mat.set_shader_parameter("intensity", tunnel_intensity)
		_shader_mat.set_shader_parameter("flash_amount", flash)
		_shader_mat.set_shader_parameter("time_sec", _elapsed + 1.2)

	if _center_box != null and _center_box.get_parent() is Control:
		(_center_box.get_parent() as Control).modulate.a = clampf(minf(smoothstep(0.05, 0.22, p), 1.0 - smoothstep(0.80, 0.98, p)), 0.0, 1.0)

	if _title_lbl != null and _clock_lbl != null and _sub_lbl != null:
		if p < 0.62:
			var delta_yr: float = p * p * 142.8
			_title_lbl.text = "SALTO CRONOLÓGICO  //  ESTÁGIO %02d" % _stage_num
			_clock_lbl.text = "Δt  +%06.2f s   •   SINGULARIDADE ATIVA" % delta_yr
			_sub_lbl.text = "TRAVESSIA DIMENSIONAL EM CURSO  →  %s" % _target_name.to_upper()
		else:
			_title_lbl.text = "SETOR MATERIALIZADO: %s" % _target_name.to_upper()
			_clock_lbl.text = "LINHA TEMPORAL SINCRONIZADA  •  ESTÁGIO %02d" % _stage_num
			_sub_lbl.text = "ESTRUTURAS REEMBOLSADAS (100%)  •  DEFESA PRONTA"
