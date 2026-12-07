class_name FPSViewmodelBuilder
extends RefCounted
## Construtor PBR de alta definição para o Viewmodel FPS (braços blindados verde-oliva + 4 armas + EOTech ADS).
## Utiliza texturas PBR 1K reais CC0 (metal_plate_02, blue_metal_plate e texturas Mixamo Vanguard)
## e isola todos os meshes na camada 20 (VIEWMODEL_RENDER_LAYER_BIT) para renderização anti-clipping.

const VIEWMODEL_RENDER_LAYER_BIT: int = 1 << 19
const RECEIVER_TOP_Y: float = 0.082
const RAIL_BASE_Y: float = 0.085
const RAIL_TOOTH_Y: float = 0.0905
const OPTIC_AXIS_Y: float = 0.122
const M4A1_RAIL_TOP_Y: float = 0.0772
const M4A1_MUZZLE_LOCAL := Vector3(-0.0009, 0.047, -0.689)

const HIP_POSITIONS: Array[Vector3] = [
	Vector3(0.20, -0.172, -0.41),
	Vector3(0.21, -0.178, -0.42),
	Vector3(0.22, -0.190, -0.41),
	Vector3(0.20, -0.172, -0.44),
	Vector3(0.15, -0.115, -0.32),
]
const ADS_POSITIONS: Array[Vector3] = [
	Vector3(0.0, -OPTIC_AXIS_Y, -0.34),
	Vector3(0.0, -OPTIC_AXIS_Y, -0.34),
	Vector3(0.0, -OPTIC_AXIS_Y, -0.34),
	Vector3(0.0, -OPTIC_AXIS_Y, -0.25),
	Vector3(0.0, -OPTIC_AXIS_Y, -0.30),
]
const ADS_FOV_MULTIPLIERS: Array[float] = [0.76, 0.78, 0.82, 0.34, 0.86]


static func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


static func _make_micro_knurl_normal() -> NoiseTexture2D:
	if _is_headless():
		return null
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.22
	noise.fractal_octaves = 2
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 4.2
	nt.noise = noise
	return nt


static func _make_gunmetal_pbr() -> StandardMaterial3D:
	var mat := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.24, 0.26, 0.29),
		0.86,
		0.34,
		Vector3(3.2, 3.2, 3.2)
	)
	mat.normal_scale = 0.85
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.28
	mat.clearcoat_roughness = 0.32
	return mat


static func _make_metal(albedo: Color, metallic: float = 0.88, roughness: float = 0.28, use_anodized_grain: bool = false, grain_tex: Texture2D = null) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	if use_anodized_grain and grain_tex != null and not _is_headless():
		mat.normal_enabled = true
		mat.normal_texture = grain_tex
		mat.normal_scale = 0.38
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.22
		mat.clearcoat_roughness = 0.36
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(6.0, 6.0, 6.0)
	return mat


static func _make_emissive(color: Color, energy: float = 2.1, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.22
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _make_optic_glass(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.05)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.04
	mat.metallic = 0.12
	mat.rim_enabled = true
	mat.rim = 0.55
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func _st_add_tri_outward(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ref_out: Vector3) -> void:
	var p1: Vector3 = b
	var p2: Vector3 = c
	if (p1 - a).cross(p2 - a).dot(ref_out) > 0.0:
		p1 = c
		p2 = b
	var n: Vector3 = (p2 - a).cross(p1 - a)
	if n.length_squared() < 1e-10:
		n = ref_out.normalized()
	else:
		n = n.normalized()
	var abs_n := Vector3(absf(n.x), absf(n.y), absf(n.z))
	st.set_normal(n)
	for v: Vector3 in [a, p1, p2]:
		var uv: Vector2
		if abs_n.x >= abs_n.y and abs_n.x >= abs_n.z:
			uv = Vector2(v.z, v.y) * 3.0
		elif abs_n.y >= abs_n.z:
			uv = Vector2(v.x, v.z) * 3.0
		else:
			uv = Vector2(v.x, v.y) * 3.0
		st.set_uv(uv)
		st.add_vertex(v)


static func _st_add_quad_outward(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, ref_out: Vector3) -> void:
	_st_add_tri_outward(st, p0, p1, p2, ref_out)
	_st_add_tri_outward(st, p0, p2, p3, ref_out)


static func _st_add_smooth_tri(
	st: SurfaceTool,
	a: Vector3,
	na: Vector3,
	uva: Vector2,
	b: Vector3,
	nb: Vector3,
	uvb: Vector2,
	c: Vector3,
	nc: Vector3,
	uvc: Vector2,
	ref_out: Vector3
) -> void:
	var p1: Vector3 = b
	var n1: Vector3 = nb
	var u1: Vector2 = uvb
	var p2: Vector3 = c
	var n2: Vector3 = nc
	var u2: Vector2 = uvc
	if (p1 - a).cross(p2 - a).dot(ref_out) > 0.0:
		p1 = c
		n1 = nc
		u1 = uvc
		p2 = b
		n2 = nb
		u2 = uvb
	st.set_normal(na.normalized())
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_normal(n1.normalized())
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_normal(n2.normalized())
	st.set_uv(u2)
	st.add_vertex(p2)


static func _st_add_smooth_quad(
	st: SurfaceTool,
	p0: Vector3,
	n0: Vector3,
	uv0: Vector2,
	p1: Vector3,
	n1: Vector3,
	uv1: Vector2,
	p2: Vector3,
	n2: Vector3,
	uv2: Vector2,
	p3: Vector3,
	n3: Vector3,
	uv3: Vector2,
	ref_out: Vector3
) -> void:
	_st_add_smooth_tri(st, p0, n0, uv0, p1, n1, uv1, p2, n2, uv2, ref_out)
	_st_add_smooth_tri(st, p0, n0, uv0, p2, n2, uv2, p3, n3, uv3, ref_out)


static func make_beveled_box_mesh(size: Vector3, bevel: float = 0.008) -> ArrayMesh:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var b: float = clampf(bevel, 0.001, minf(hx, minf(hy, hz)) * 0.45)
	var ix: float = hx - b
	var iy: float = hy - b
	var iz: float = hz - b

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 6 faces principais chanfradas
	_st_add_quad_outward(st, Vector3(-ix, -iy, -hz), Vector3(ix, -iy, -hz), Vector3(ix, iy, -hz), Vector3(-ix, iy, -hz), Vector3.FORWARD)
	_st_add_quad_outward(st, Vector3(-ix, -iy, hz), Vector3(ix, -iy, hz), Vector3(ix, iy, hz), Vector3(-ix, iy, hz), Vector3.BACK)
	_st_add_quad_outward(st, Vector3(-hx, -iy, -iz), Vector3(-hx, iy, -iz), Vector3(-hx, iy, iz), Vector3(-hx, -iy, iz), Vector3.LEFT)
	_st_add_quad_outward(st, Vector3(hx, -iy, -iz), Vector3(hx, iy, -iz), Vector3(hx, iy, iz), Vector3(hx, -iy, iz), Vector3.RIGHT)
	_st_add_quad_outward(st, Vector3(-ix, hy, -iz), Vector3(ix, hy, -iz), Vector3(ix, hy, iz), Vector3(-ix, hy, iz), Vector3.UP)
	_st_add_quad_outward(st, Vector3(-ix, -hy, -iz), Vector3(ix, -hy, -iz), Vector3(ix, -hy, iz), Vector3(-ix, -hy, iz), Vector3.DOWN)

	# 12 arestas a 45 graus
	_st_add_quad_outward(st, Vector3(-ix, hy, -iz), Vector3(ix, hy, -iz), Vector3(ix, iy, -hz), Vector3(-ix, iy, -hz), Vector3(0.0, 1.0, -1.0))
	_st_add_quad_outward(st, Vector3(-ix, hy, iz), Vector3(ix, hy, iz), Vector3(ix, iy, hz), Vector3(-ix, iy, hz), Vector3(0.0, 1.0, 1.0))
	_st_add_quad_outward(st, Vector3(-ix, hy, -iz), Vector3(-ix, hy, iz), Vector3(-hx, iy, iz), Vector3(-hx, iy, -iz), Vector3(-1.0, 1.0, 0.0))
	_st_add_quad_outward(st, Vector3(ix, hy, -iz), Vector3(ix, hy, iz), Vector3(hx, iy, iz), Vector3(hx, iy, -iz), Vector3(1.0, 1.0, 0.0))

	_st_add_quad_outward(st, Vector3(-ix, -hy, -iz), Vector3(ix, -hy, -iz), Vector3(ix, -iy, -hz), Vector3(-ix, -iy, -hz), Vector3(0.0, -1.0, -1.0))
	_st_add_quad_outward(st, Vector3(-ix, -hy, iz), Vector3(ix, -hy, iz), Vector3(ix, -iy, hz), Vector3(-ix, -iy, hz), Vector3(0.0, -1.0, 1.0))
	_st_add_quad_outward(st, Vector3(-ix, -hy, -iz), Vector3(-ix, -hy, iz), Vector3(-hx, -iy, iz), Vector3(-hx, -iy, -iz), Vector3(-1.0, -1.0, 0.0))
	_st_add_quad_outward(st, Vector3(ix, -hy, -iz), Vector3(ix, -hy, iz), Vector3(hx, -iy, iz), Vector3(hx, -iy, -iz), Vector3(1.0, -1.0, 0.0))

	_st_add_quad_outward(st, Vector3(-ix, -iy, -hz), Vector3(-ix, iy, -hz), Vector3(-hx, iy, -iz), Vector3(-hx, -iy, -iz), Vector3(-1.0, 0.0, -1.0))
	_st_add_quad_outward(st, Vector3(ix, -iy, -hz), Vector3(ix, iy, -hz), Vector3(hx, iy, -iz), Vector3(hx, -iy, -iz), Vector3(1.0, 0.0, -1.0))
	_st_add_quad_outward(st, Vector3(-ix, -iy, hz), Vector3(-ix, iy, hz), Vector3(-hx, iy, iz), Vector3(-hx, -iy, iz), Vector3(-1.0, 0.0, 1.0))
	_st_add_quad_outward(st, Vector3(ix, -iy, hz), Vector3(ix, iy, hz), Vector3(hx, iy, iz), Vector3(hx, -iy, iz), Vector3(1.0, 0.0, 1.0))

	# 8 cantos chanfrados
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var vx := Vector3(sx * hx, sy * iy, sz * iz)
				var vy := Vector3(sx * ix, sy * hy, sz * iz)
				var vz := Vector3(sx * ix, sy * iy, sz * hz)
				_st_add_tri_outward(st, vx, vy, vz, Vector3(sx, sy, sz))

	return st.commit()


static func make_hollow_tube_mesh(
	r_out_front: float,
	r_out_back: float,
	r_in_front: float,
	r_in_back: float,
	length: float,
	segments: int = 48
) -> ArrayMesh:
	var segs: int = maxi(12, segments)
	var zf: float = -length * 0.5
	var zb: float = length * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = TAU * u0
		var a1: float = TAU * u1
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var d_mid := ((d0 + d1) * 0.5).normalized()
		var out_dir := Vector3(d_mid.x, d_mid.y, 0.0)
		var n0_out := Vector3(d0.x, d0.y, 0.0)
		var n1_out := Vector3(d1.x, d1.y, 0.0)

		var of0 := Vector3(d0.x * r_out_front, d0.y * r_out_front, zf)
		var of1 := Vector3(d1.x * r_out_front, d1.y * r_out_front, zf)
		var ob0 := Vector3(d0.x * r_out_back, d0.y * r_out_back, zb)
		var ob1 := Vector3(d1.x * r_out_back, d1.y * r_out_back, zb)

		var if0 := Vector3(d0.x * r_in_front, d0.y * r_in_front, zf)
		var if1 := Vector3(d1.x * r_in_front, d1.y * r_in_front, zf)
		var ib0 := Vector3(d0.x * r_in_back, d0.y * r_in_back, zb)
		var ib1 := Vector3(d1.x * r_in_back, d1.y * r_in_back, zb)

		_st_add_smooth_quad(st, of0, n0_out, Vector2(u0, 0.0), of1, n1_out, Vector2(u1, 0.0), ob1, n1_out, Vector2(u1, 1.0), ob0, n0_out, Vector2(u0, 1.0), out_dir)
		_st_add_smooth_quad(st, if0, -n0_out, Vector2(u0, 0.0), if1, -n1_out, Vector2(u1, 0.0), ib1, -n1_out, Vector2(u1, 1.0), ib0, -n0_out, Vector2(u0, 1.0), -out_dir)
		_st_add_quad_outward(st, if0, of0, of1, if1, Vector3.FORWARD)
		_st_add_quad_outward(st, ib0, ob0, ob1, ib1, Vector3.BACK)

	return st.commit()


static func make_lathe_hollow_mesh(
	outer_rz: Array[Vector2],
	inner_rz: Array[Vector2],
	segments: int = 48
) -> ArrayMesh:
	var segs: int = maxi(16, segments)
	var n_pts: int = mini(outer_rz.size(), inner_rz.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if n_pts < 2:
		return st.commit()

	var out_norms_2d: Array[Vector2] = []
	var in_norms_2d: Array[Vector2] = []
	for j: int in range(n_pts):
		var j_prev: int = maxi(0, j - 1)
		var j_next: int = mini(n_pts - 1, j + 1)
		var to_v: Vector2 = outer_rz[j_next] - outer_rz[j_prev]
		var no_v := Vector2(to_v.y, -to_v.x).normalized()
		if no_v.length_squared() < 0.01:
			no_v = Vector2(1.0, 0.0)
		out_norms_2d.append(no_v)

		var ti_v: Vector2 = inner_rz[j_next] - inner_rz[j_prev]
		var ni_v := Vector2(-ti_v.y, ti_v.x).normalized()
		if ni_v.length_squared() < 0.01:
			ni_v = Vector2(-1.0, 0.0)
		in_norms_2d.append(ni_v)

	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = TAU * u0
		var a1: float = TAU * u1
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var d_mid := ((d0 + d1) * 0.5).normalized()

		for j: int in range(n_pts - 1):
			var v0: float = float(j) / float(n_pts - 1)
			var v1: float = float(j + 1) / float(n_pts - 1)

			var r0: float = outer_rz[j].x
			var z0: float = outer_rz[j].y
			var r1: float = outer_rz[j + 1].x
			var z1: float = outer_rz[j + 1].y
			var p0 := Vector3(d0.x * r0, d0.y * r0, z0)
			var p1 := Vector3(d1.x * r0, d1.y * r0, z0)
			var p2 := Vector3(d1.x * r1, d1.y * r1, z1)
			var p3 := Vector3(d0.x * r1, d0.y * r1, z1)
			var n_o0 := out_norms_2d[j]
			var n_o1 := out_norms_2d[j + 1]
			var np0 := Vector3(d0.x * n_o0.x, d0.y * n_o0.x, n_o0.y)
			var np1 := Vector3(d1.x * n_o0.x, d1.y * n_o0.x, n_o0.y)
			var np2 := Vector3(d1.x * n_o1.x, d1.y * n_o1.x, n_o1.y)
			var np3 := Vector3(d0.x * n_o1.x, d0.y * n_o1.x, n_o1.y)
			var n_omid := ((n_o0 + n_o1) * 0.5).normalized()
			var ref_o := Vector3(d_mid.x * n_omid.x, d_mid.y * n_omid.x, n_omid.y)
			_st_add_smooth_quad(st, p0, np0, Vector2(u0, v0), p1, np1, Vector2(u1, v0), p2, np2, Vector2(u1, v1), p3, np3, Vector2(u0, v1), ref_o)

			var ir0: float = inner_rz[j].x
			var iz0: float = inner_rz[j].y
			var ir1: float = inner_rz[j + 1].x
			var iz1: float = inner_rz[j + 1].y
			var q0 := Vector3(d0.x * ir0, d0.y * ir0, iz0)
			var q1 := Vector3(d1.x * ir0, d1.y * ir0, iz0)
			var q2 := Vector3(d1.x * ir1, d1.y * ir1, iz1)
			var q3 := Vector3(d0.x * ir1, d0.y * ir1, iz1)
			var n_i0 := in_norms_2d[j]
			var n_i1 := in_norms_2d[j + 1]
			var nq0 := Vector3(d0.x * n_i0.x, d0.y * n_i0.x, n_i0.y)
			var nq1 := Vector3(d1.x * n_i0.x, d1.y * n_i0.x, n_i0.y)
			var nq2 := Vector3(d1.x * n_i1.x, d1.y * n_i1.x, n_i1.y)
			var nq3 := Vector3(d0.x * n_i1.x, d0.y * n_i1.x, n_i1.y)
			var n_imid := ((n_i0 + n_i1) * 0.5).normalized()
			var ref_i := Vector3(d_mid.x * n_imid.x, d_mid.y * n_imid.x, n_imid.y)
			_st_add_smooth_quad(st, q0, nq0, Vector2(u0, v0), q1, nq1, Vector2(u1, v0), q2, nq2, Vector2(u1, v1), q3, nq3, Vector2(u0, v1), ref_i)

		# Anéis frontal (-Z) e traseiro (+Z)
		var rf_o: float = outer_rz[0].x
		var zf_o: float = outer_rz[0].y
		var rf_i: float = inner_rz[0].x
		var zf_i: float = inner_rz[0].y
		_st_add_quad_outward(
			st,
			Vector3(d0.x * rf_i, d0.y * rf_i, zf_i),
			Vector3(d0.x * rf_o, d0.y * rf_o, zf_o),
			Vector3(d1.x * rf_o, d1.y * rf_o, zf_o),
			Vector3(d1.x * rf_i, d1.y * rf_i, zf_i),
			Vector3.FORWARD
		)
		var last: int = n_pts - 1
		var rb_o: float = outer_rz[last].x
		var zb_o: float = outer_rz[last].y
		var rb_i: float = inner_rz[last].x
		var zb_i: float = inner_rz[last].y
		_st_add_quad_outward(
			st,
			Vector3(d0.x * rb_i, d0.y * rb_i, zb_i),
			Vector3(d0.x * rb_o, d0.y * rb_o, zb_o),
			Vector3(d1.x * rb_o, d1.y * rb_o, zb_o),
			Vector3(d1.x * rb_i, d1.y * rb_i, zb_i),
			Vector3.BACK
		)

	return st.commit()


static func make_curved_optic_hood_mesh(
	inner_w: float,
	inner_h: float,
	thickness: float,
	depth: float,
	arc_segs: int = 28
) -> ArrayMesh:
	var hw: float = maxf(0.01, inner_w * 0.5)
	var y_bot: float = -0.021
	var y_arch: float = inner_h * 0.08
	var r_arch: float = maxf(0.008, inner_h * 0.5 - y_arch)
	var segs: int = maxi(10, arc_segs)

	var pts_in: Array[Vector2] = []
	var norms_out: Array[Vector2] = []
	pts_in.append(Vector2(-hw, y_bot))
	norms_out.append(Vector2(-1.0, 0.0))

	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var ang: float = PI * (1.0 - t)
		var px: float = cos(ang) * hw
		var py: float = y_arch + sin(ang) * r_arch
		pts_in.append(Vector2(px, py))
		var n2 := Vector2(cos(ang) / hw, sin(ang) / r_arch).normalized()
		norms_out.append(n2)

	pts_in.append(Vector2(hw, y_bot))
	norms_out.append(Vector2(1.0, 0.0))

	var pts_out: Array[Vector2] = []
	for k: int in range(pts_in.size()):
		pts_out.append(pts_in[k] + norms_out[k] * thickness)

	var zf: float = -depth * 0.5
	var zb: float = depth * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for k: int in range(pts_in.size() - 1):
		var n0 := Vector3(norms_out[k].x, norms_out[k].y, 0.0)
		var n1 := Vector3(norms_out[k + 1].x, norms_out[k + 1].y, 0.0)
		var n_mid := ((norms_out[k] + norms_out[k + 1]) * 0.5).normalized()
		var out_v := Vector3(n_mid.x, n_mid.y, 0.0)
		var u0: float = float(k) / float(pts_in.size() - 1)
		var u1: float = float(k + 1) / float(pts_in.size() - 1)

		var of0 := Vector3(pts_out[k].x, pts_out[k].y, zf)
		var of1 := Vector3(pts_out[k + 1].x, pts_out[k + 1].y, zf)
		var ob0 := Vector3(pts_out[k].x, pts_out[k].y, zb)
		var ob1 := Vector3(pts_out[k + 1].x, pts_out[k + 1].y, zb)

		var if0 := Vector3(pts_in[k].x, pts_in[k].y, zf)
		var if1 := Vector3(pts_in[k + 1].x, pts_in[k + 1].y, zf)
		var ib0 := Vector3(pts_in[k].x, pts_in[k].y, zb)
		var ib1 := Vector3(pts_in[k + 1].x, pts_in[k + 1].y, zb)

		_st_add_smooth_quad(st, of0, n0, Vector2(u0, 0.0), of1, n1, Vector2(u1, 0.0), ob1, n1, Vector2(u1, 1.0), ob0, n0, Vector2(u0, 1.0), out_v)
		_st_add_smooth_quad(st, if0, -n0, Vector2(u0, 0.0), if1, -n1, Vector2(u1, 0.0), ib1, -n1, Vector2(u1, 1.0), ib0, -n0, Vector2(u0, 1.0), -out_v)
		_st_add_quad_outward(st, if0, of0, of1, if1, Vector3.FORWARD)
		_st_add_quad_outward(st, ib0, ob0, ob1, ib1, Vector3.BACK)

	# Fechamentos inferiores esquerdo e direito
	for end_idx: int in [0, pts_in.size() - 1]:
		var i_pt: Vector2 = pts_in[end_idx]
		var o_pt: Vector2 = pts_out[end_idx]
		_st_add_quad_outward(
			st,
			Vector3(i_pt.x, i_pt.y, zf),
			Vector3(o_pt.x, o_pt.y, zf),
			Vector3(o_pt.x, o_pt.y, zb),
			Vector3(i_pt.x, i_pt.y, zb),
			Vector3.DOWN
		)

	return st.commit()


static func _add_part(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	pos: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	node_name: String = ""
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func apply_viewmodel_layer(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is VisualInstance3D:
			(cur as VisualInstance3D).layers = VIEWMODEL_RENDER_LAYER_BIT
		if cur is GeometryInstance3D:
			(cur as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch: Node in cur.get_children():
			stack.append(ch)


static func _make_titanium_blue_pbr() -> StandardMaterial3D:
	var mat := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.28, 0.34, 0.42),
		0.84,
		0.30,
		Vector3(2.8, 2.8, 2.8)
	)
	mat.normal_scale = 0.78
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.34
	mat.clearcoat_roughness = 0.26
	return mat


static func _make_cerakote_olive_pbr() -> StandardMaterial3D:
	var mat := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/container_side",
		"container_side",
		Color(0.32, 0.37, 0.29),
		0.34,
		0.56,
		Vector3(1.8, 1.8, 1.8)
	)
	mat.normal_scale = 0.65
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.14
	mat.clearcoat_roughness = 0.48
	return mat


static func _make_heat_barrel_mat(base_color: Color, hot_emission: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_color
	mat.metallic = 0.88
	mat.roughness = 0.28
	mat.emission_enabled = true
	mat.emission = hot_emission
	mat.emission_energy_multiplier = 0.0
	return mat


static func _make_muzzle_heat_smoke(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "MuzzleHeatSmoke"
	p.position = pos + Vector3(0.0, 0.012, 0.02)
	p.emitting = false
	p.amount = 10
	p.lifetime = 0.55
	p.one_shot = false
	p.preprocess = 0.0
	p.local_coords = false
	p.direction = Vector3(0.0, 1.0, -0.15)
	p.spread = 22.0
	p.gravity = Vector3(0.0, 0.25, 0.0)
	p.initial_velocity_min = 0.14
	p.initial_velocity_max = 0.28
	var sm := SphereMesh.new()
	sm.radius = 0.014
	sm.height = 0.028
	sm.radial_segments = 8
	sm.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.76, 0.80, 0.86, 0.22)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.material = mat
	p.mesh = sm
	parent.add_child(p)
	return p


static func build_viewmodel_arsenal(mount_root: Node3D) -> Dictionary:
	if mount_root == null or _is_headless():
		return {
			"weapons": [] as Array[Node3D],
			"muzzles": [] as Array[Node3D],
			"bolts": [] as Array[Node3D],
			"mags": [] as Array[Node3D],
			"evo_modules": [] as Array[Dictionary],
			"heat_mats": [] as Array[StandardMaterial3D],
			"smoke_emitters": [] as Array[CPUParticles3D],
			"drum": null,
			"arms_rig": null,
		}

	var grain_tex: Texture2D = _make_micro_knurl_normal()
	var mats: Dictionary = {
		"gunmetal": _make_gunmetal_pbr(),
		"titanium_blue": _make_titanium_blue_pbr(),
		"cerakote_olive": _make_cerakote_olive_pbr(),
		"steel_brushed": _make_metal(Color(0.54, 0.58, 0.64), 0.86, 0.30, true, grain_tex),
		"polymer": _make_metal(Color(0.10, 0.11, 0.13), 0.18, 0.58, true, grain_tex),
		"polymer_grip": _make_metal(Color(0.075, 0.085, 0.10), 0.10, 0.78, true, grain_tex),
		"matte_bore": _make_metal(Color(0.03, 0.035, 0.04), 0.10, 0.92),
		"brass_warhead": _make_metal(Color(0.86, 0.65, 0.24), 0.90, 0.22, true, grain_tex),
		"copper_coil": _make_metal(Color(0.78, 0.44, 0.22), 0.90, 0.26, true, grain_tex),
		"amber_glow": _make_emissive(Color(1.0, 0.62, 0.18), 2.1),
		"red_reticle": _make_emissive(Color(1.0, 0.26, 0.18), 2.6),
		"cyan_glow": _make_emissive(Color(0.20, 0.90, 1.0), 2.3),
		"optic_glass": _make_optic_glass(Color(0.45, 0.78, 0.92)),
		"plasma_glass": _make_optic_glass(Color(0.28, 0.92, 1.0)),
	}

	var arms_rig := _build_arms_rig(mount_root, grain_tex)
	var weapons: Array[Node3D] = []
	var muzzles: Array[Node3D] = []
	var bolts: Array[Node3D] = []
	var mags: Array[Node3D] = []
	var heat_mats: Array[StandardMaterial3D] = []
	var smoke_emitters: Array[CPUParticles3D] = []

	var w0: Dictionary = _build_assault_m41(mount_root, mats)
	var w1: Dictionary = _build_plasma_rifle(mount_root, mats)
	var w2: Dictionary = _build_grenade_launcher(mount_root, mats)
	var w3: Dictionary = _build_sniper_railgun(mount_root, mats)
	var w4: Dictionary = _build_tactical_pistol(mount_root, mats)

	var evo_modules: Array[Dictionary] = []
	var w_idx_cursor: int = 0
	for wd: Dictionary in [w0, w1, w2, w3, w4]:
		var wn := wd["root"] as Node3D
		evo_modules.append(attach_weapon_evolution_modules(wn, w_idx_cursor, mats))
		weapons.append(wn)
		muzzles.append(wd["muzzle"] as Node3D)
		bolts.append(wd.get("bolt") as Node3D)
		mags.append(wd.get("mag") as Node3D)
		heat_mats.append(wd.get("heat_mat") as StandardMaterial3D)
		smoke_emitters.append(wd.get("smoke") as CPUParticles3D)
		w_idx_cursor += 1

	apply_viewmodel_layer(mount_root)
	return {
		"weapons": weapons,
		"muzzles": muzzles,
		"bolts": bolts,
		"mags": mags,
		"evo_modules": evo_modules,
		"heat_mats": heat_mats,
		"smoke_emitters": smoke_emitters,
		"drum": w2.get("drum"),
		"arms_rig": arms_rig,
	}


static func attach_weapon_evolution_modules(weapon_root: Node3D, weapon_idx: int, mats: Dictionary) -> Dictionary:
	var mat_elem := _make_emissive(Color(1.0, 0.72, 0.24), 2.4)
	var mat_gun: Material = mats.get("gunmetal", mat_elem) as Material
	var mat_poly: Material = mats.get("polymer", mat_gun) as Material
	var mat_steel: Material = mats.get("steel_brushed", mat_gun) as Material

	var specs: Array[Dictionary] = [
		{"side_x": 0.031, "peq_z": -0.34, "comp_z": -0.648, "muzzle_y": 0.047, "shroud_z": -0.22},
		{"side_x": 0.041, "peq_z": -0.30, "comp_z": -0.538, "muzzle_y": 0.048, "shroud_z": -0.15},
		{"side_x": 0.043, "peq_z": -0.31, "comp_z": -0.520, "muzzle_y": 0.046, "shroud_z": -0.16},
		{"side_x": 0.036, "peq_z": -0.40, "comp_z": -0.735, "muzzle_y": 0.050, "shroud_z": -0.21},
		{"side_x": 0.022, "peq_z": -0.17, "comp_z": -0.255, "muzzle_y": 0.068, "shroud_z": -0.11},
	]
	var sp: Dictionary = specs[clampi(weapon_idx, 0, specs.size() - 1)]
	var side_x: float = float(sp["side_x"])
	var peq_z: float = float(sp["peq_z"])
	var comp_z: float = float(sp["comp_z"])
	var muzzle_y: float = float(sp["muzzle_y"])
	var shroud_z: float = float(sp["shroud_z"])

	# MK.II+: Módulo tático laser/PEQ montado no guarda-mão direito
	var t1 := Node3D.new()
	t1.name = "EvoTier1_PEQ"
	t1.visible = false
	weapon_root.add_child(t1)
	_add_part(t1, make_beveled_box_mesh(Vector3(0.022, 0.020, 0.068), 0.004), mat_poly, Vector3(side_x, 0.046, peq_z))
	var peq_lens := CylinderMesh.new()
	peq_lens.top_radius = 0.0055
	peq_lens.bottom_radius = 0.0055
	peq_lens.height = 0.012
	peq_lens.radial_segments = 16
	_add_part(t1, peq_lens, mat_steel, Vector3(side_x + 0.002, 0.047, peq_z - 0.034), Vector3(90.0, 0.0, 0.0))
	_add_part(t1, make_beveled_box_mesh(Vector3(0.004, 0.006, 0.024), 0.001), mat_elem, Vector3(side_x + 0.010, 0.048, peq_z - 0.004))

	# MK.III+: Compensador/freio CNC atrás da boca do cano
	var t2 := Node3D.new()
	t2.name = "EvoTier2_MuzzleMod"
	t2.visible = false
	weapon_root.add_child(t2)
	var collar := CylinderMesh.new()
	collar.top_radius = 0.0145
	collar.bottom_radius = 0.0165
	collar.height = 0.056
	collar.radial_segments = 18
	_add_part(t2, collar, mat_gun, Vector3(0.0, muzzle_y, comp_z), Vector3(90.0, 0.0, 0.0))
	for side_s: float in [-1.0, 1.0]:
		_add_part(t2, make_beveled_box_mesh(Vector3(0.007, 0.024, 0.046), 0.002), mat_steel, Vector3(side_s * 0.016, muzzle_y, comp_z + 0.002))

	# MK.IV: Dissipadores laterais de sobrecarga e abraçadeiras CNC
	var t3 := Node3D.new()
	t3.name = "EvoTier3_Overclock"
	t3.visible = false
	weapon_root.add_child(t3)
	for side_s: float in [-1.0, 1.0]:
		_add_part(t3, make_beveled_box_mesh(Vector3(0.011, 0.022, 0.145), 0.003), mat_steel, Vector3(side_s * (side_x + 0.002), 0.052, shroud_z))
		_add_part(t3, make_beveled_box_mesh(Vector3(0.005, 0.007, 0.118), 0.001), mat_elem, Vector3(side_s * (side_x + 0.007), 0.054, shroud_z))

	# Conduto elemental dinâmico lateral
	var elem := Node3D.new()
	elem.name = "EvoElementConduit"
	elem.visible = false
	weapon_root.add_child(elem)
	_add_part(elem, make_beveled_box_mesh(Vector3(0.008, 0.010, 0.18), 0.002), mat_elem, Vector3(side_x + 0.001, 0.036, shroud_z - 0.05))
	_add_part(elem, make_beveled_box_mesh(Vector3(0.008, 0.010, 0.18), 0.002), mat_elem, Vector3(-side_x - 0.001, 0.036, shroud_z - 0.05))

	return {
		"t1": t1,
		"t2": t2,
		"t3": t3,
		"elem": elem,
		"mat": mat_elem,
	}


static func _build_arms_rig(parent: Node3D, grain_tex: Texture2D = null) -> Node3D:
	var arms_path: String = InboxAssetLoader.find_model_override(&"soldier", ["fps_arms", "arms_fps"], false)
	if not arms_path.is_empty():
		var custom := Node3D.new()
		custom.name = "FPSArmsRig"
		parent.add_child(custom)
		var fitted := AssetSwapHelper.attach_fitted_model(custom, arms_path, Vector3(0.68, 0.42, 0.65), true, PI, -0.22, false)
		if fitted != null:
			IndustrialRigBuilder.tint_tactical_vanguard_pbr(fitted)
			return custom
		custom.queue_free()

	var model := load("res://assets/models/characters/vanguard_fps_arms.glb") as PackedScene
	var arms := model.instantiate() as Node3D
	arms.name = "FPSArmsRig"
	parent.add_child(arms)
	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_texture = load("res://assets/inbox/soldier/soldier_vanguard_vanguard_diffuse_tga.jpg") as Texture2D
	sleeve_mat.albedo_color = Color(0.62, 0.70, 0.62)
	sleeve_mat.roughness = 0.84
	sleeve_mat.metallic = 0.08
	sleeve_mat.normal_enabled = true
	sleeve_mat.normal_texture = load("res://assets/inbox/soldier/soldier_file2.jpg") as Texture2D
	sleeve_mat.normal_scale = 0.88

	# Luvas táticas carbono/kevlar estilo militar Mechanix (acabamento fosco realista sem brilho plástico)
	var glove_mat := StandardMaterial3D.new()
	glove_mat.albedo_texture = sleeve_mat.albedo_texture
	glove_mat.albedo_color = Color(0.24, 0.27, 0.25)
	glove_mat.roughness = 0.74
	glove_mat.metallic = 0.10
	glove_mat.clearcoat_enabled = true
	glove_mat.clearcoat = 0.05
	glove_mat.clearcoat_roughness = 0.62
	if grain_tex != null:
		glove_mat.normal_enabled = true
		glove_mat.normal_texture = grain_tex
		glove_mat.normal_scale = 0.55
	else:
		glove_mat.normal_enabled = true
		glove_mat.normal_texture = sleeve_mat.normal_texture
		glove_mat.normal_scale = 0.78

	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.14, 0.16, 0.15)
	cuff_mat.roughness = 0.68
	cuff_mat.metallic = 0.18

	for piece: Node in arms.get_children():
		var mi := piece as MeshInstance3D
		if mi == null:
			continue
		if mi.name.contains("Glove"):
			mi.material_override = glove_mat
			# Cinta tática de velcro no pulso para transição anatômica sem fresta entre luva e manga
			var wrist_cuff := CylinderMesh.new()
			wrist_cuff.top_radius = 0.036
			wrist_cuff.bottom_radius = 0.039
			wrist_cuff.height = 0.034
			wrist_cuff.radial_segments = 18
			var cuff_mi := MeshInstance3D.new()
			cuff_mi.name = "WristCuff"
			cuff_mi.mesh = wrist_cuff
			cuff_mi.material_override = cuff_mat
			cuff_mi.position = Vector3(0.0, 0.002, 0.044)
			cuff_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			cuff_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(cuff_mi)
		else:
			mi.material_override = sleeve_mat

	var left := arms.get_node("LeftGlove") as Node3D
	var right := arms.get_node("RightGlove") as Node3D
	left.position = Vector3(-0.020, -0.028, -0.355)
	right.position = Vector3(0.008, -0.088, -0.050)
	return arms


static func _build_muzzle_star(parent: Node3D, pos: Vector3, core_col: Color, flare_col: Color) -> Node3D:
	var star := Node3D.new()
	star.name = "ViewmodelMuzzleFlash"
	star.position = pos
	star.visible = false
	parent.add_child(star)

	var shader := load("res://assets/shaders/muzzle_flash.gdshader") as Shader
	if shader != null:
		var mat_radial := ShaderMaterial.new()
		mat_radial.shader = shader
		mat_radial.set_shader_parameter("core_color", core_col * 1.25)
		mat_radial.set_shader_parameter("flare_color", flare_col)
		mat_radial.set_shader_parameter("mode", 0.0)
		mat_radial.set_shader_parameter("intensity", 1.15)

		var radial_q := QuadMesh.new()
		radial_q.size = Vector2(0.30, 0.30)
		_add_part(star, radial_q, mat_radial, Vector3(0.0, 0.0, -0.015))

		var mat_axial := ShaderMaterial.new()
		mat_axial.shader = shader
		mat_axial.set_shader_parameter("core_color", core_col * 1.35)
		mat_axial.set_shader_parameter("flare_color", flare_col)
		mat_axial.set_shader_parameter("mode", 1.0)
		mat_axial.set_shader_parameter("intensity", 1.25)

		var jet_q := QuadMesh.new()
		jet_q.size = Vector2(0.15, 0.32)
		for ang_deg: float in [0.0, 60.0, 120.0]:
			var jet_holder := Node3D.new()
			jet_holder.rotation_degrees = Vector3(0.0, 0.0, ang_deg)
			star.add_child(jet_holder)
			_add_part(jet_holder, jet_q, mat_axial, Vector3(0.0, 0.0, -0.14), Vector3(90.0, 0.0, 0.0))
	return star


static func _attach_picatinny_rail(parent: Node3D, z_front: float, z_back: float, mats: Dictionary) -> void:
	var len_z: float = maxf(0.08, absf(z_back - z_front))
	var mid_z: float = (z_front + z_back) * 0.5
	var mat_gun := mats["gunmetal"] as Material
	var mat_poly := mats["polymer"] as Material

	var rail_base: ArrayMesh = make_beveled_box_mesh(Vector3(0.024, 0.008, len_z), 0.002)
	_add_part(parent, rail_base, mat_gun, Vector3(0.0, RAIL_BASE_Y, mid_z))

	var tooth: ArrayMesh = make_beveled_box_mesh(Vector3(0.026, 0.004, 0.009), 0.001)
	var step_z: float = 0.022
	var cur_z: float = z_back - 0.012
	while cur_z >= z_front + 0.012:
		_add_part(parent, tooth, mat_poly, Vector3(0.0, RAIL_TOOTH_Y, cur_z))
		cur_z -= step_z


static func _attach_curved_holosight(
	parent: Node3D,
	z_pos: float,
	mats: Dictionary,
	reticle_mat: Material,
	rail_top_y: float = RAIL_BASE_Y + 0.004
) -> void:
	var mat_gunmetal := mats["gunmetal"] as Material
	var mat_steel := mats["steel_brushed"] as Material
	var mat_polymer := mats["polymer"] as Material
	var mat_glass := mats["optic_glass"] as Material

	var optic := Node3D.new()
	optic.name = "HoloSight"
	optic.position = Vector3(0.0, OPTIC_AXIS_Y, z_pos)
	parent.add_child(optic)

	# Base QD / riser clamp encaixada sem fresta diretamente sobre o trilho real da arma
	var hood_bottom_y: float = OPTIC_AXIS_Y - 0.020
	var clamp_bottom_y: float = minf(rail_top_y - 0.002, hood_bottom_y - 0.014)
	var base_h: float = maxf(0.016, hood_bottom_y - clamp_bottom_y)
	var base_mid_local_y: float = (clamp_bottom_y + hood_bottom_y) * 0.5 - OPTIC_AXIS_Y
	var qd_base: ArrayMesh = make_beveled_box_mesh(Vector3(0.055, base_h, 0.075), 0.004)
	_add_part(optic, qd_base, mat_polymer, Vector3(0.0, base_mid_local_y, 0.0), Vector3.ZERO, "HoloMountBase")

	# Capuz metálico curvo estilo EOTech EXPS3 com normais suaves (zero quinas retas)
	var curved_hood: ArrayMesh = make_curved_optic_hood_mesh(0.046, 0.043, 0.0068, 0.071, 36)
	_add_part(optic, curved_hood, mat_gunmetal, Vector3(0.0, 0.0, 0.0))

	# Compartimento frontal simétrico abaixo da lente + parafuso QD lateral discreto
	var bat_box: ArrayMesh = make_beveled_box_mesh(Vector3(0.036, 0.014, 0.032), 0.004)
	_add_part(optic, bat_box, mat_polymer, Vector3(0.0, -0.024, -0.028))

	var turret_dial := CylinderMesh.new()
	turret_dial.top_radius = 0.0042
	turret_dial.bottom_radius = 0.0042
	turret_dial.height = 0.007
	turret_dial.radial_segments = 20
	_add_part(optic, turret_dial, mat_steel, Vector3(0.024, -0.012, 0.006), Vector3(0.0, 0.0, 90.0))
	_add_part(optic, turret_dial, mat_steel, Vector3(0.024, -0.012, -0.009), Vector3(0.0, 0.0, 90.0))

	var lens := BoxMesh.new()
	lens.size = Vector3(0.043, 0.037, 0.0015)
	_add_part(optic, lens, mat_glass, Vector3(0.0, 0.0, -0.006))

	# Retícula holográfica EOTech exatamente no centro (0, 0, 0)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.0062
	ring.outer_radius = 0.0070
	ring.rings = 36
	ring.ring_segments = 14
	_add_part(optic, ring, reticle_mat, Vector3(0.0, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), "HoloRing")

	var dot := SphereMesh.new()
	dot.radius = 0.0009
	dot.height = 0.0018
	_add_part(optic, dot, reticle_mat, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, "HoloDot")

	var tick_h := BoxMesh.new()
	tick_h.size = Vector3(0.0032, 0.0008, 0.001)
	var tick_v := BoxMesh.new()
	tick_v.size = Vector3(0.0008, 0.0032, 0.001)
	_add_part(optic, tick_h, reticle_mat, Vector3(-0.0082, 0.0, 0.0))
	_add_part(optic, tick_h, reticle_mat, Vector3(0.0082, 0.0, 0.0))
	_add_part(optic, tick_v, reticle_mat, Vector3(0.0, 0.0082, 0.0))
	_add_part(optic, tick_v, reticle_mat, Vector3(0.0, -0.0082, 0.0))


static func _attach_open_reflex_sight(parent: Node3D, z_pos: float, mats: Dictionary, reticle_mat: Material) -> void:
	var mat_gunmetal := mats["gunmetal"] as Material
	var mat_polymer := mats["polymer"] as Material
	var mat_glass := mats["plasma_glass"] as Material

	var optic := Node3D.new()
	optic.name = "HoloSight"
	optic.position = Vector3(0.0, OPTIC_AXIS_Y, z_pos)
	parent.add_child(optic)

	# Base QD flush no trilho (0.087..0.103), encaixando diretamente no anel (0.098)
	var base: ArrayMesh = make_beveled_box_mesh(Vector3(0.036, 0.016, 0.056), 0.004)
	_add_part(optic, base, mat_polymer, Vector3(0.0, -0.027, 0.0))

	var shroud_ring: ArrayMesh = make_hollow_tube_mesh(0.024, 0.023, 0.020, 0.019, 0.036, 48)
	_add_part(optic, shroud_ring, mat_gunmetal, Vector3(0.0, 0.0, 0.0))

	var lens := CylinderMesh.new()
	lens.top_radius = 0.0195
	lens.bottom_radius = 0.0195
	lens.height = 0.0015
	lens.radial_segments = 36
	_add_part(optic, lens, mat_glass, Vector3(0.0, 0.0, -0.004), Vector3(90.0, 0.0, 0.0))

	# Retícula Chevron (^) ciano centrada exatamente em (0, 0, 0)
	var leg := BoxMesh.new()
	leg.size = Vector3(0.0009, 0.0062, 0.001)
	_add_part(optic, leg, reticle_mat, Vector3(-0.0021, -0.0022, 0.0), Vector3(0.0, 0.0, -40.0), "HoloChevronL")
	_add_part(optic, leg, reticle_mat, Vector3(0.0021, -0.0022, 0.0), Vector3(0.0, 0.0, 40.0), "HoloChevronR")
	var dot := SphereMesh.new()
	dot.radius = 0.0008
	dot.height = 0.0016
	_add_part(optic, dot, reticle_mat, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, "HoloDot")


static func _attach_launcher_reflex_sight(parent: Node3D, z_pos: float, mats: Dictionary, reticle_mat: Material) -> void:
	var mat_gunmetal := mats["gunmetal"] as Material
	var mat_polymer := mats["polymer"] as Material
	var mat_glass := mats["optic_glass"] as Material

	var optic := Node3D.new()
	optic.name = "HoloSight"
	optic.position = Vector3(0.0, OPTIC_AXIS_Y, z_pos)
	parent.add_child(optic)

	# Base QD flush no trilho (0.087..0.103), colada no capuz largo (0.101)
	var base: ArrayMesh = make_beveled_box_mesh(Vector3(0.044, 0.016, 0.064), 0.004)
	_add_part(optic, base, mat_polymer, Vector3(0.0, -0.027, 0.0))

	var curved_hood: ArrayMesh = make_curved_optic_hood_mesh(0.048, 0.044, 0.0045, 0.056, 28)
	_add_part(optic, curved_hood, mat_gunmetal, Vector3(0.0, 0.0, 0.0))

	var lens := BoxMesh.new()
	lens.size = Vector3(0.044, 0.038, 0.0015)
	_add_part(optic, lens, mat_glass, Vector3(0.0, 0.0, -0.005))

	# Retícula balística âmbar com ponto principal exatamente em (0, 0, 0)
	var dot := SphereMesh.new()
	dot.radius = 0.0010
	dot.height = 0.0020
	_add_part(optic, dot, reticle_mat, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, "HoloDot")

	for step_i: int in range(3):
		var w_step: float = 0.013 - float(step_i) * 0.0030
		var bar := BoxMesh.new()
		bar.size = Vector3(w_step, 0.0009, 0.001)
		_add_part(optic, bar, reticle_mat, Vector3(0.0, -0.0038 - float(step_i) * 0.0036, 0.0))
	var v_spine := BoxMesh.new()
	v_spine.size = Vector3(0.0008, 0.012, 0.001)
	_add_part(optic, v_spine, reticle_mat, Vector3(0.0, -0.0065, 0.0))


static func _build_assault_m41(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VM_AssaultM41"
	parent.add_child(root)

	var inbox_w: String = InboxAssetLoader.find_model_override(&"weapons", ["fps_assault", "fps_m4"], false)
	var bolt_node: Node3D = null
	var mag_node: Node3D = null
	if not inbox_w.is_empty():
		AssetSwapHelper.attach_fitted_model(root, inbox_w, Vector3(0.14, 0.24, 0.85), true, PI, -0.08, false)
	else:
		var m4_scene := load("res://assets/models/weapons/m4a1_textured.glb") as PackedScene
		var rifle := m4_scene.instantiate() as Node3D
		rifle.position = Vector3(0.0, 0.026, -0.153)
		root.add_child(rifle)
		var rear_sight := rifle.find_child("Sight", true, false) as Node3D
		if rear_sight != null:
			rear_sight.hide()
		mag_node = rifle.find_child("Magazine", true, false) as Node3D
		bolt_node = rifle.find_child("Charging_Handle", true, false) as Node3D
		_attach_curved_holosight(root, -0.118, mats, mats["red_reticle"] as Material, M4A1_RAIL_TOP_Y)

	var heat_mat := _make_heat_barrel_mat(Color(0.24, 0.25, 0.27), Color(1.0, 0.34, 0.06))
	var heat_collar: ArrayMesh = make_hollow_tube_mesh(0.0128, 0.0128, 0.0102, 0.0102, 0.095, 24)
	_add_part(root, heat_collar, heat_mat, Vector3(M4A1_MUZZLE_LOCAL.x, M4A1_MUZZLE_LOCAL.y, M4A1_MUZZLE_LOCAL.z + 0.085), Vector3.ZERO, "HeatBarrel")
	var muzzle := _build_muzzle_star(root, M4A1_MUZZLE_LOCAL, Color(1.95, 1.58, 0.72, 1.0), Color(1.65, 1.02, 0.24, 0.88))
	var smoke := _make_muzzle_heat_smoke(root, M4A1_MUZZLE_LOCAL)
	return {"root": root, "muzzle": muzzle, "bolt": bolt_node, "mag": mag_node, "heat_mat": heat_mat, "smoke": smoke}


static func _build_plasma_rifle(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VM_PlasmaRifle"
	root.visible = false
	parent.add_child(root)

	var mat_gun := mats["gunmetal"] as Material
	var mat_ti := mats["titanium_blue"] as Material
	var mat_olive := mats["cerakote_olive"] as Material
	var mat_steel := mats["steel_brushed"] as Material
	var mat_copper := mats["copper_coil"] as Material
	var mat_poly := mats["polymer"] as Material
	var mat_grip := mats["polymer_grip"] as Material
	var mat_cyan := mats["cyan_glow"] as Material
	var mat_glass := mats["plasma_glass"] as Material
	var heat_mat := _make_heat_barrel_mat(Color(0.28, 0.36, 0.44), Color(0.45, 0.92, 1.0))

	var inbox_w: String = InboxAssetLoader.find_model_override(&"weapons", ["fps_plasma"], false)
	var bolt_node: Node3D = null
	var mag_node: Node3D = null
	if not inbox_w.is_empty():
		AssetSwapHelper.attach_fitted_model(root, inbox_w, Vector3(0.16, 0.24, 0.86), true, PI, -0.08, false)
	else:
		# Receptor CNC multi-camada: chassi superior titânio + base gunmetal + painéis laterais cerakote
		_add_part(root, make_beveled_box_mesh(Vector3(0.068, 0.056, 0.40), 0.009), mat_ti, Vector3(0.0, 0.054, -0.04))
		_add_part(root, make_beveled_box_mesh(Vector3(0.060, 0.048, 0.48), 0.008), mat_gun, Vector3(0.0, 0.012, -0.10))
		for s: float in [-1.0, 1.0]:
			_add_part(root, make_beveled_box_mesh(Vector3(0.012, 0.046, 0.24), 0.004), mat_olive, Vector3(s * 0.034, 0.036, -0.02))
			# Aletas de dissipação térmica fresadas ao longo do guarda-mão
			for fi: int in range(6):
				_add_part(root, make_beveled_box_mesh(Vector3(0.010, 0.034, 0.016), 0.002), mat_steel, Vector3(s * 0.036, 0.046, -0.18 - float(fi) * 0.050))
			# Trilho lateral inferior
			_add_part(root, make_beveled_box_mesh(Vector3(0.010, 0.014, 0.30), 0.002), mat_poly, Vector3(s * 0.033, 0.012, -0.28))

		# Coronha tática ergonômica em polímero + apoio de bochecha
		_add_part(root, make_beveled_box_mesh(Vector3(0.044, 0.068, 0.20), 0.009), mat_poly, Vector3(0.0, 0.024, 0.21))
		_add_part(root, make_beveled_box_mesh(Vector3(0.048, 0.020, 0.14), 0.006), mat_grip, Vector3(0.0, 0.064, 0.20))

		_attach_picatinny_rail(root, -0.15, 0.09, mats)

		# Câmara de contenção de plasma: núcleo ionizado + bobinas de cobre + vidro blindado + anéis CNC
		var core_rod := CylinderMesh.new()
		core_rod.top_radius = 0.015
		core_rod.bottom_radius = 0.015
		core_rod.height = 0.35
		core_rod.radial_segments = 32
		_add_part(root, core_rod, mat_cyan, Vector3(0.0, 0.048, -0.31), Vector3(90.0, 0.0, 0.0))

		var copper_winding: ArrayMesh = make_hollow_tube_mesh(0.025, 0.025, 0.018, 0.018, 0.016, 28)
		for wi: int in range(5):
			_add_part(root, copper_winding, mat_copper, Vector3(0.0, 0.048, -0.18 - float(wi) * 0.066))

		var glass_tube := CylinderMesh.new()
		glass_tube.top_radius = 0.030
		glass_tube.bottom_radius = 0.030
		glass_tube.height = 0.33
		glass_tube.radial_segments = 32
		_add_part(root, glass_tube, mat_glass, Vector3(0.0, 0.048, -0.31), Vector3(90.0, 0.0, 0.0))

		var coil: ArrayMesh = make_hollow_tube_mesh(0.040, 0.040, 0.031, 0.031, 0.020, 36)
		for ci: int in range(4):
			_add_part(root, coil, mat_steel, Vector3(0.0, 0.048, -0.17 - float(ci) * 0.092))

		# Bocal acelerador torneado CNC (lathe 48 segs) + camisa térmica aquecível
		var tip_outer: Array[Vector2] = [Vector2(0.026, -0.045), Vector2(0.032, -0.018), Vector2(0.028, 0.018), Vector2(0.034, 0.045)]
		var tip_inner: Array[Vector2] = [Vector2(0.017, -0.045), Vector2(0.019, -0.018), Vector2(0.019, 0.018), Vector2(0.022, 0.045)]
		_add_part(root, make_lathe_hollow_mesh(tip_outer, tip_inner, 40), mat_steel, Vector3(0.0, 0.048, -0.515))
		_add_part(root, make_hollow_tube_mesh(0.033, 0.033, 0.026, 0.026, 0.08, 32), heat_mat, Vector3(0.0, 0.048, -0.46), Vector3.ZERO, "HeatBarrel")

		# Telemetria diegética traseira esquerda (3 barras de carga visíveis em hipfire)
		_add_part(root, make_beveled_box_mesh(Vector3(0.008, 0.026, 0.056), 0.002), mat_poly, Vector3(-0.035, 0.058, 0.06))
		for bi: int in range(3):
			_add_part(root, make_beveled_box_mesh(Vector3(0.004, 0.005, 0.011), 0.001), mat_cyan, Vector3(-0.0385, 0.058, 0.044 + float(bi) * 0.015))

		# Dissipador móvel (bolt_node) + célula de plasma destacável (mag_node)
		bolt_node = Node3D.new()
		bolt_node.name = "BoltPiece"
		bolt_node.position = Vector3(0.0, 0.072, -0.26)
		root.add_child(bolt_node)
		_add_part(bolt_node, make_beveled_box_mesh(Vector3(0.062, 0.014, 0.16), 0.004), mat_ti)
		_add_part(bolt_node, make_beveled_box_mesh(Vector3(0.068, 0.007, 0.13), 0.002), mat_cyan, Vector3(0.0, -0.001, 0.0))

		mag_node = Node3D.new()
		mag_node.name = "MagPiece"
		mag_node.position = Vector3(0.0, -0.068, -0.08)
		root.add_child(mag_node)
		var cell := CylinderMesh.new()
		cell.top_radius = 0.027
		cell.bottom_radius = 0.027
		cell.height = 0.132
		cell.radial_segments = 28
		_add_part(mag_node, cell, mat_poly)
		_add_part(mag_node, make_hollow_tube_mesh(0.029, 0.029, 0.026, 0.026, 0.018, 28), mat_copper, Vector3(0.0, 0.044, 0.0), Vector3(90.0, 0.0, 0.0))
		_add_part(mag_node, make_beveled_box_mesh(Vector3(0.056, 0.076, 0.014), 0.003), mat_cyan)

		# Guarda-mato, empunhadura ergonômica e foregrip angular frontal
		_add_part(root, make_beveled_box_mesh(Vector3(0.038, 0.112, 0.050), 0.008), mat_grip, Vector3(0.0, -0.072, 0.085), Vector3(-20.0, 0.0, 0.0))
		_add_part(root, make_beveled_box_mesh(Vector3(0.012, 0.006, 0.068), 0.002), mat_gun, Vector3(0.0, -0.036, 0.025))
		_add_part(root, make_beveled_box_mesh(Vector3(0.034, 0.036, 0.105), 0.007), mat_grip, Vector3(0.0, -0.020, -0.275), Vector3(14.0, 0.0, 0.0))

		_attach_open_reflex_sight(root, -0.02, mats, mat_cyan)

	var muzzle_pos := Vector3(0.0, 0.048, -0.58)
	var muzzle := _build_muzzle_star(root, muzzle_pos, Color(0.55, 1.85, 2.2, 1.0), Color(0.22, 0.88, 1.65, 0.88))
	var smoke := _make_muzzle_heat_smoke(root, muzzle_pos)
	return {"root": root, "muzzle": muzzle, "bolt": bolt_node, "mag": mag_node, "heat_mat": heat_mat, "smoke": smoke}


static func _build_grenade_launcher(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VM_GrenadeLauncher"
	root.visible = false
	parent.add_child(root)

	var mat_gun := mats["gunmetal"] as Material
	var mat_olive := mats["cerakote_olive"] as Material
	var mat_steel := mats["steel_brushed"] as Material
	var mat_poly := mats["polymer"] as Material
	var mat_grip := mats["polymer_grip"] as Material
	var mat_amber := mats["amber_glow"] as Material
	var mat_brass := mats["brass_warhead"] as Material
	var heat_mat := _make_heat_barrel_mat(Color(0.24, 0.25, 0.26), Color(1.0, 0.36, 0.08))

	var inbox_w: String = InboxAssetLoader.find_model_override(&"weapons", ["fps_grenade"], false)
	var drum_node: Node3D = null
	var mag_node: Node3D = null
	if not inbox_w.is_empty():
		AssetSwapHelper.attach_fitted_model(root, inbox_w, Vector3(0.18, 0.25, 0.80), true, PI, -0.08, false)
	else:
		# Chassi tático MGL-6: ponte superior cerakote oliva + bloco traseiro gunmetal + coronha tubular
		_add_part(root, make_beveled_box_mesh(Vector3(0.076, 0.044, 0.36), 0.009), mat_olive, Vector3(0.0, 0.062, -0.02))
		_add_part(root, make_beveled_box_mesh(Vector3(0.072, 0.078, 0.16), 0.010), mat_gun, Vector3(0.0, 0.020, 0.06))
		_add_part(root, make_beveled_box_mesh(Vector3(0.056, 0.024, 0.22), 0.006), mat_gun, Vector3(0.0, -0.042, -0.16))
		# Coronha tubular rebatível dupla
		var stock_rod := CylinderMesh.new()
		stock_rod.top_radius = 0.008
		stock_rod.bottom_radius = 0.008
		stock_rod.height = 0.20
		stock_rod.radial_segments = 16
		for s: float in [-1.0, 1.0]:
			_add_part(root, stock_rod, mat_steel, Vector3(s * 0.022, 0.036, 0.22), Vector3(90.0, 0.0, 0.0))
		_add_part(root, make_beveled_box_mesh(Vector3(0.048, 0.105, 0.028), 0.006), mat_grip, Vector3(0.0, 0.010, 0.32))

		_attach_picatinny_rail(root, -0.16, 0.12, mats)

		# Tambor rotativo de 6 câmaras 40mm com eixo central, nervuras CNC e granadas HEDP de latão/oliva
		drum_node = Node3D.new()
		drum_node.name = "CylinderDrum"
		drum_node.position = Vector3(0.0, 0.026, -0.14)
		root.add_child(drum_node)

		var drum_core := CylinderMesh.new()
		drum_core.top_radius = 0.066
		drum_core.bottom_radius = 0.066
		drum_core.height = 0.132
		drum_core.radial_segments = 36
		_add_part(drum_node, drum_core, mat_poly, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))

		var spindle := CylinderMesh.new()
		spindle.top_radius = 0.014
		spindle.bottom_radius = 0.014
		spindle.height = 0.154
		spindle.radial_segments = 20
		_add_part(drum_node, spindle, mat_steel, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))

		var chamber := CylinderMesh.new()
		chamber.top_radius = 0.0215
		chamber.bottom_radius = 0.0215
		chamber.height = 0.142
		chamber.radial_segments = 22
		var warhead := SphereMesh.new()
		warhead.radius = 0.0165
		warhead.height = 0.034
		warhead.radial_segments = 18
		for ch_i: int in range(6):
			var a: float = TAU * float(ch_i) / 6.0
			var c_pos := Vector3(cos(a) * 0.044, sin(a) * 0.044, 0.0)
			_add_part(drum_node, chamber, mat_steel, c_pos, Vector3(90.0, 0.0, 0.0))
			_add_part(drum_node, warhead, mat_brass, c_pos + Vector3(0.0, 0.0, -0.064))
			# Base do cartucho 40mm visível atrás
			_add_part(drum_node, make_hollow_tube_mesh(0.019, 0.019, 0.011, 0.011, 0.012, 18), mat_brass, c_pos + Vector3(0.0, 0.0, 0.068))
		mag_node = drum_node

		# Cano 40mm oco torneado com coroa de boca + anéis de reforço + escudo térmico ventilado
		var gl_outer: Array[Vector2] = [Vector2(0.039, -0.18), Vector2(0.035, -0.15), Vector2(0.036, 0.02), Vector2(0.041, 0.17)]
		var gl_inner: Array[Vector2] = [Vector2(0.024, -0.18), Vector2(0.024, -0.15), Vector2(0.024, 0.02), Vector2(0.025, 0.17)]
		_add_part(root, make_lathe_hollow_mesh(gl_outer, gl_inner, 44), mat_steel, Vector3(0.0, 0.046, -0.37))
		_add_part(root, make_hollow_tube_mesh(0.0385, 0.0385, 0.034, 0.034, 0.085, 32), heat_mat, Vector3(0.0, 0.046, -0.475), Vector3.ZERO, "HeatBarrel")

		# Guarda-mão ventilado cerakote + trilho lateral + foregrip vertical tático
		_add_part(root, make_beveled_box_mesh(Vector3(0.072, 0.062, 0.23), 0.010), mat_olive, Vector3(0.0, 0.046, -0.32))
		for vi: int in range(4):
			_add_part(root, make_beveled_box_mesh(Vector3(0.076, 0.014, 0.022), 0.003), mat_gun, Vector3(0.0, 0.056, -0.24 - float(vi) * 0.050))
		# Foregrip vertical tático para a mão de apoio
		var vgrip := CylinderMesh.new()
		vgrip.top_radius = 0.017
		vgrip.bottom_radius = 0.019
		vgrip.height = 0.095
		vgrip.radial_segments = 20
		_add_part(root, vgrip, mat_grip, Vector3(0.0, -0.044, -0.28))

		# Indicador lateral âmbar de câmara armada
		_add_part(root, make_beveled_box_mesh(Vector3(0.008, 0.016, 0.042), 0.002), mat_amber, Vector3(-0.039, 0.062, 0.02))

		_add_part(root, make_beveled_box_mesh(Vector3(0.038, 0.115, 0.050), 0.008), mat_grip, Vector3(0.0, -0.072, 0.09), Vector3(-20.0, 0.0, 0.0))
		_add_part(root, make_beveled_box_mesh(Vector3(0.012, 0.006, 0.064), 0.002), mat_gun, Vector3(0.0, -0.038, 0.03))

		_attach_launcher_reflex_sight(root, -0.02, mats, mat_amber)

	var muzzle_pos := Vector3(0.0, 0.046, -0.56)
	var muzzle := _build_muzzle_star(root, muzzle_pos, Color(1.95, 1.35, 0.45, 1.0), Color(1.65, 0.72, 0.18, 0.88))
	var smoke := _make_muzzle_heat_smoke(root, muzzle_pos)
	return {"root": root, "muzzle": muzzle, "drum": drum_node, "mag": mag_node, "heat_mat": heat_mat, "smoke": smoke}


static func _build_sniper_railgun(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VM_SniperRailgun"
	root.visible = false
	parent.add_child(root)

	var mat_gun := mats["gunmetal"] as Material
	var mat_ti := mats["titanium_blue"] as Material
	var mat_olive := mats["cerakote_olive"] as Material
	var mat_steel := mats["steel_brushed"] as Material
	var mat_copper := mats["copper_coil"] as Material
	var mat_poly := mats["polymer"] as Material
	var mat_grip := mats["polymer_grip"] as Material
	var mat_cyan := mats["cyan_glow"] as Material
	var heat_mat := _make_heat_barrel_mat(Color(0.32, 0.38, 0.46), Color(0.55, 0.90, 1.0))

	var inbox_w: String = InboxAssetLoader.find_model_override(&"weapons", ["fps_sniper"], false)
	var bolt_node: Node3D = null
	var mag_node: Node3D = null
	if not inbox_w.is_empty():
		AssetSwapHelper.attach_fitted_model(root, inbox_w, Vector3(0.14, 0.24, 1.05), true, PI, -0.08, false)
	else:
		# Chassi modular anti-material em duas cores (titânio superior + cerakote oliva inferior)
		_add_part(root, make_beveled_box_mesh(Vector3(0.058, 0.046, 0.50), 0.008), mat_ti, Vector3(0.0, 0.058, -0.06))
		_add_part(root, make_beveled_box_mesh(Vector3(0.054, 0.044, 0.46), 0.008), mat_olive, Vector3(0.0, 0.016, -0.08))
		# Coronha esqueletizada de precisão com apoio ajustável e soleira emborrachada
		_add_part(root, make_beveled_box_mesh(Vector3(0.040, 0.022, 0.22), 0.005), mat_gun, Vector3(0.0, 0.052, 0.24))
		_add_part(root, make_beveled_box_mesh(Vector3(0.036, 0.018, 0.20), 0.005), mat_gun, Vector3(0.0, -0.012, 0.23))
		_add_part(root, make_beveled_box_mesh(Vector3(0.044, 0.095, 0.026), 0.006), mat_grip, Vector3(0.0, 0.020, 0.34))
		_add_part(root, make_beveled_box_mesh(Vector3(0.046, 0.028, 0.14), 0.007), mat_grip, Vector3(0.0, 0.075, 0.20))

		_attach_picatinny_rail(root, -0.28, 0.12, mats)

		# Trilhos magnéticos chanfrados paralelos + 6 blocos indutores de cobre + braçadeiras CNC
		var rail_beam: ArrayMesh = make_beveled_box_mesh(Vector3(0.017, 0.028, 0.56), 0.004)
		_add_part(root, rail_beam, mat_steel, Vector3(-0.023, 0.050, -0.48))
		_add_part(root, rail_beam, mat_steel, Vector3(0.023, 0.050, -0.48))

		var inductor: ArrayMesh = make_beveled_box_mesh(Vector3(0.034, 0.018, 0.026), 0.003)
		for ind_i: int in range(6):
			_add_part(root, inductor, mat_copper, Vector3(0.0, 0.050, -0.24 - float(ind_i) * 0.082))

		var clamp_ring: ArrayMesh = make_beveled_box_mesh(Vector3(0.068, 0.042, 0.030), 0.005)
		for cl_z: float in [-0.30, -0.48, -0.65]:
			_add_part(root, clamp_ring, mat_gun, Vector3(0.0, 0.050, cl_z))

		var glow_strip: ArrayMesh = make_beveled_box_mesh(Vector3(0.010, 0.010, 0.52), 0.002)
		_add_part(root, glow_strip, mat_cyan, Vector3(0.0, 0.050, -0.47))
		_add_part(root, make_beveled_box_mesh(Vector3(0.016, 0.014, 0.34), 0.003), heat_mat, Vector3(0.0, 0.050, -0.56), Vector3.ZERO, "HeatBarrel")

		# Freio de boca anti-material 3 câmaras CNC na ponta do cano
		_add_part(root, make_beveled_box_mesh(Vector3(0.046, 0.034, 0.078), 0.005), mat_gun, Vector3(0.0, 0.050, -0.745))
		for s: float in [-1.0, 1.0]:
			for b_i: int in range(3):
				_add_part(root, make_beveled_box_mesh(Vector3(0.008, 0.022, 0.012), 0.002), mat_steel, Vector3(s * 0.024, 0.050, -0.722 - float(b_i) * 0.022))

		# Bipé tático rebatido sob o guarda-mão (2 hastes tubulares + pés emborrachados)
		var bipod_leg := CylinderMesh.new()
		bipod_leg.top_radius = 0.0065
		bipod_leg.bottom_radius = 0.0065
		bipod_leg.height = 0.22
		bipod_leg.radial_segments = 14
		for s: float in [-1.0, 1.0]:
			_add_part(root, bipod_leg, mat_poly, Vector3(s * 0.032, 0.012, -0.42), Vector3(90.0, s * 6.0, 0.0))
			_add_part(root, make_beveled_box_mesh(Vector3(0.016, 0.016, 0.022), 0.003), mat_grip, Vector3(s * 0.038, 0.012, -0.53))

		# Telemetria lateral de carga do trilho + nível de inclinação
		_add_part(root, make_beveled_box_mesh(Vector3(0.008, 0.018, 0.074), 0.002), mat_poly, Vector3(-0.032, 0.060, -0.02))
		_add_part(root, make_beveled_box_mesh(Vector3(0.004, 0.006, 0.054), 0.001), mat_cyan, Vector3(-0.0355, 0.060, -0.02))

		bolt_node = Node3D.new()
		bolt_node.name = "BoltPiece"
		bolt_node.position = Vector3(0.030, 0.055, 0.04)
		root.add_child(bolt_node)
		var bolt_handle := CylinderMesh.new()
		bolt_handle.top_radius = 0.007
		bolt_handle.bottom_radius = 0.010
		bolt_handle.height = 0.052
		bolt_handle.radial_segments = 20
		_add_part(bolt_node, bolt_handle, mat_steel, Vector3(0.015, 0.0, 0.0), Vector3(0.0, 0.0, 75.0))
		var bolt_knob := SphereMesh.new()
		bolt_knob.radius = 0.013
		bolt_knob.height = 0.026
		bolt_knob.radial_segments = 20
		_add_part(bolt_node, bolt_knob, mat_steel, Vector3(0.040, -0.008, 0.0))

		# Luneta telescópica CNC peça única 100% OCO com normais suaves (OPTIC_AXIS_Y)
		var scope_outer_rz: Array[Vector2] = [
			Vector2(0.029, -0.23),
			Vector2(0.028, -0.15),
			Vector2(0.020, -0.11),
			Vector2(0.019, 0.01),
			Vector2(0.023, 0.03),
			Vector2(0.024, 0.09),
		]
		var scope_inner_rz: Array[Vector2] = [
			Vector2(0.024, -0.23),
			Vector2(0.023, -0.15),
			Vector2(0.016, -0.11),
			Vector2(0.015, 0.01),
			Vector2(0.018, 0.03),
			Vector2(0.019, 0.09),
		]
		var scope_body: ArrayMesh = make_lathe_hollow_mesh(scope_outer_rz, scope_inner_rz, 48)
		_add_part(root, scope_body, mat_gun, Vector3(0.0, OPTIC_AXIS_Y, 0.0))

		var zoom_collar: ArrayMesh = make_hollow_tube_mesh(0.0245, 0.0245, 0.0225, 0.0225, 0.024, 48)
		_add_part(root, zoom_collar, mat_grip, Vector3(0.0, OPTIC_AXIS_Y, 0.045))
		var throw_lever := CylinderMesh.new()
		throw_lever.top_radius = 0.0032
		throw_lever.bottom_radius = 0.0042
		throw_lever.height = 0.020
		throw_lever.radial_segments = 16
		_add_part(root, throw_lever, mat_steel, Vector3(0.024, OPTIC_AXIS_Y + 0.014, 0.045), Vector3(0.0, 0.0, -45.0))

		var lens_rear := CylinderMesh.new()
		lens_rear.top_radius = 0.0185
		lens_rear.bottom_radius = 0.0185
		lens_rear.height = 0.0015
		lens_rear.radial_segments = 36
		_add_part(root, lens_rear, mats["optic_glass"] as Material, Vector3(0.0, OPTIC_AXIS_Y, 0.084), Vector3(90.0, 0.0, 0.0))

		var lens_front := CylinderMesh.new()
		lens_front.top_radius = 0.0235
		lens_front.bottom_radius = 0.0235
		lens_front.height = 0.0015
		lens_front.radial_segments = 36
		_add_part(root, lens_front, mats["optic_glass"] as Material, Vector3(0.0, OPTIC_AXIS_Y, -0.222), Vector3(90.0, 0.0, 0.0))

		var inner_x := BoxMesh.new()
		inner_x.size = Vector3(0.028, 0.0006, 0.0008)
		var inner_y := BoxMesh.new()
		inner_y.size = Vector3(0.0006, 0.028, 0.0008)
		_add_part(root, inner_x, mats["matte_bore"] as Material, Vector3(0.0, OPTIC_AXIS_Y, -0.05))
		_add_part(root, inner_y, mats["matte_bore"] as Material, Vector3(0.0, OPTIC_AXIS_Y, -0.05))

		var ring_clamp: ArrayMesh = make_hollow_tube_mesh(0.024, 0.024, 0.0188, 0.0188, 0.024, 36)
		var ring_foot: ArrayMesh = make_beveled_box_mesh(Vector3(0.030, 0.019, 0.024), 0.004)
		for rz: float in [-0.10, 0.005]:
			_add_part(root, ring_clamp, mat_gun, Vector3(0.0, OPTIC_AXIS_Y, rz))
			_add_part(root, ring_foot, mat_gun, Vector3(0.0, 0.0965, rz))

		var turret_top := CylinderMesh.new()
		turret_top.top_radius = 0.0085
		turret_top.bottom_radius = 0.0095
		turret_top.height = 0.014
		turret_top.radial_segments = 32
		_add_part(root, turret_top, mat_steel, Vector3(0.0, OPTIC_AXIS_Y + 0.024, -0.048))
		_add_part(root, turret_top, mat_steel, Vector3(0.024, OPTIC_AXIS_Y, -0.048), Vector3(0.0, 0.0, -90.0))
		_add_part(root, turret_top, mat_steel, Vector3(-0.024, OPTIC_AXIS_Y, -0.048), Vector3(0.0, 0.0, 90.0))

		mag_node = Node3D.new()
		mag_node.name = "MagPiece"
		mag_node.position = Vector3(0.0, -0.055, -0.06)
		root.add_child(mag_node)
		_add_part(mag_node, make_beveled_box_mesh(Vector3(0.032, 0.078, 0.098), 0.005), mat_poly)
		_add_part(mag_node, make_beveled_box_mesh(Vector3(0.036, 0.014, 0.104), 0.003), mat_olive, Vector3(0.0, -0.034, 0.0))

		_add_part(root, make_beveled_box_mesh(Vector3(0.036, 0.115, 0.050), 0.008), mat_grip, Vector3(0.0, -0.072, 0.09), Vector3(-22.0, 0.0, 0.0))
		_add_part(root, make_beveled_box_mesh(Vector3(0.012, 0.006, 0.062), 0.002), mat_gun, Vector3(0.0, -0.036, 0.03))

	var muzzle_pos := Vector3(0.0, 0.050, -0.78)
	var muzzle := _build_muzzle_star(root, muzzle_pos, Color(0.75, 1.85, 2.2, 1.0), Color(0.24, 0.86, 1.80, 0.88))
	var smoke := _make_muzzle_heat_smoke(root, muzzle_pos)
	return {"root": root, "muzzle": muzzle, "bolt": bolt_node, "mag": mag_node, "heat_mat": heat_mat, "smoke": smoke}


static func _build_tactical_pistol(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VM_TacticalPistol"
	root.visible = false
	parent.add_child(root)

	var mat_gun := mats["gunmetal"] as Material
	var mat_ti := mats["titanium_blue"] as Material
	var mat_olive := mats["cerakote_olive"] as Material
	var mat_steel := mats["steel_brushed"] as Material
	var mat_poly := mats["polymer"] as Material
	var mat_grip := mats["polymer_grip"] as Material
	var mat_red := mats["red_reticle"] as Material
	var heat_mat := _make_heat_barrel_mat(Color(0.32, 0.34, 0.37), Color(1.0, 0.36, 0.08))

	# Armação tática inferior em cerakote oliva + trilho acessório sob o cano
	_add_part(root, make_beveled_box_mesh(Vector3(0.034, 0.030, 0.24), 0.005), mat_olive, Vector3(0.0, 0.036, -0.09))
	_add_part(root, make_beveled_box_mesh(Vector3(0.026, 0.012, 0.095), 0.002), mat_gun, Vector3(0.0, 0.020, -0.165))
	# Guarda-mato + gatilho
	_add_part(root, make_beveled_box_mesh(Vector3(0.010, 0.006, 0.062), 0.002), mat_gun, Vector3(0.0, 0.002, -0.055))
	_add_part(root, make_beveled_box_mesh(Vector3(0.008, 0.022, 0.008), 0.001), mat_steel, Vector3(0.0, 0.016, -0.042), Vector3(18.0, 0.0, 0.0))

	# Empunhadura ergonômica com textura serrilhada e base do carregador removível
	_add_part(root, make_beveled_box_mesh(Vector3(0.034, 0.118, 0.048), 0.007), mat_grip, Vector3(0.0, -0.032, 0.012), Vector3(-18.0, 0.0, 0.0))
	var mag_node := Node3D.new()
	mag_node.name = "MagPiece"
	mag_node.position = Vector3(0.0, -0.046, 0.016)
	root.add_child(mag_node)
	_add_part(mag_node, make_beveled_box_mesh(Vector3(0.024, 0.098, 0.036), 0.004), mat_poly, Vector3.ZERO, Vector3(-18.0, 0.0, 0.0))
	_add_part(mag_node, make_beveled_box_mesh(Vector3(0.030, 0.014, 0.044), 0.003), mat_steel, Vector3(0.0, -0.048, 0.014), Vector3(-18.0, 0.0, 0.0))

	# Cano inox torneado + camisa térmica + compensador discreto
	var barrel_mesh: ArrayMesh = make_hollow_tube_mesh(0.0115, 0.0115, 0.0072, 0.0072, 0.23, 28)
	_add_part(root, barrel_mesh, mat_steel, Vector3(0.0, 0.068, -0.145))
	_add_part(root, make_hollow_tube_mesh(0.0126, 0.0126, 0.0108, 0.0108, 0.055, 24), heat_mat, Vector3(0.0, 0.068, -0.232), Vector3.ZERO, "HeatBarrel")

	# Ferrolho superior CNC móvel (BoltPiece recua a cada tiro!) com ranhuras de empunhadura
	var bolt_node := Node3D.new()
	bolt_node.name = "BoltPiece"
	bolt_node.position = Vector3(0.0, 0.068, -0.095)
	root.add_child(bolt_node)
	_add_part(bolt_node, make_beveled_box_mesh(Vector3(0.036, 0.038, 0.245), 0.006), mat_ti)
	for ser_i: int in range(5):
		for s: float in [-1.0, 1.0]:
			_add_part(bolt_node, make_beveled_box_mesh(Vector3(0.004, 0.024, 0.005), 0.001), mat_gun, Vector3(s * 0.0175, 0.0, 0.062 + float(ser_i) * 0.011))
	# Alça/massa de mira luminosa discreta + micro-reflex óptica centrada em OPTIC_AXIS_Y
	_attach_open_reflex_sight(root, -0.045, mats, mat_red)

	var muzzle_pos := Vector3(0.0, 0.068, -0.285)
	var muzzle := _build_muzzle_star(root, muzzle_pos, Color(1.95, 1.54, 0.68, 1.0), Color(1.65, 0.96, 0.22, 0.88))
	var smoke := _make_muzzle_heat_smoke(root, muzzle_pos)
	return {"root": root, "muzzle": muzzle, "bolt": bolt_node, "mag": mag_node, "heat_mat": heat_mat, "smoke": smoke}
