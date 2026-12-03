class_name AssetSwapHelper
extends RefCounted
## Utilitário de carregamento de modelos externos `.glb`/`.gltf` e materiais PBR (Etapas 6 e 7+).
## Suporta ajuste automático por AABB para manter colisões e NavMesh intactos, sendo no-op seguro em headless.


static func try_attach_external_glb(visual_root: Node3D, glb_path: String) -> bool:
	if visual_root == null or glb_path.is_empty():
		return false
	if not ResourceLoader.exists(glb_path):
		return false

	var packed: PackedScene = load(glb_path) as PackedScene
	if packed == null:
		return false

	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return false

	for child: Node in visual_root.get_children():
		if child is Node3D:
			(child as Node3D).visible = false

	instance.name = "ExternalGLB"
	visual_root.add_child(instance)
	return true


static func compute_combined_aabb(node: Node3D) -> AABB:
	var result := AABB()
	var has_bounds := false
	var stack: Array[Dictionary] = [{"node": node, "xform": Transform3D.IDENTITY}]
	while not stack.is_empty():
		var item: Dictionary = stack.pop_back()
		var cur: Node = item["node"]
		var cur_xf: Transform3D = item["xform"]
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var transformed: AABB = cur_xf * mi.mesh.get_aabb()
				if not has_bounds:
					result = transformed
					has_bounds = true
				else:
					result = result.merge(transformed)
		for child: Node in cur.get_children():
			if child is Node3D:
				var c3d := child as Node3D
				stack.append({"node": c3d, "xform": cur_xf * c3d.transform})

	return result if has_bounds else AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)


static func attach_fitted_model(
	parent: Node3D,
	model_path: String,
	target_size: Vector3,
	uniform_scale: bool = true,
	yaw_rad: float = 0.0,
	y_bottom: float = 0.0,
	hide_existing_children: bool = false,
	fit_by_height: bool = false
) -> Node3D:
	if parent == null or model_path.is_empty():
		return null
	if DisplayServer.get_name().to_lower().contains("headless"):
		return null
	if not ResourceLoader.exists(model_path):
		return null

	var packed: PackedScene = load(model_path) as PackedScene
	if packed == null:
		return null

	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return null

	if hide_existing_children:
		for child: Node in parent.get_children():
			if child is Node3D:
				(child as Node3D).visible = false

	var raw_aabb: AABB = compute_combined_aabb(instance)
	var raw_size := Vector3(
		maxf(0.01, raw_aabb.size.x),
		maxf(0.01, raw_aabb.size.y),
		maxf(0.01, raw_aabb.size.z)
	)

	var sx: float = target_size.x / raw_size.x
	var sy: float = target_size.y / raw_size.y
	var sz: float = target_size.z / raw_size.z
	var final_scale: Vector3
	if uniform_scale:
		var u: float = minf(sy, minf(sx * 1.85, sz * 1.85)) if fit_by_height else minf(sx, minf(sy, sz))
		final_scale = Vector3(u, u, u)
	else:
		final_scale = Vector3(sx, sy, sz)

	var holder := Node3D.new()
	holder.name = "FittedModel"
	holder.rotation.y = yaw_rad

	var center: Vector3 = raw_aabb.get_center()
	instance.scale = final_scale
	instance.position = Vector3(
		-center.x * final_scale.x,
		y_bottom - raw_aabb.position.y * final_scale.y,
		-center.z * final_scale.z
	)
	holder.add_child(instance)
	parent.add_child(holder)
	return holder


static func create_pbr_texture_material(
	folder_path: String,
	prefix: String,
	tint: Color = Color.WHITE,
	metallic: float = 0.0,
	roughness_scale: float = 1.0,
	uv_scale: Vector3 = Vector3(0.25, 0.25, 0.25)
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = roughness_scale
	mat.uv1_triplanar = true
	mat.uv1_scale = uv_scale

	if DisplayServer.get_name().to_lower().contains("headless"):
		return mat

	var diff_path: String = "%s/%s_diff_1k.jpg" % [folder_path, prefix]
	var nor_path: String = "%s/%s_nor_gl_1k.jpg" % [folder_path, prefix]
	var rough_path: String = "%s/%s_rough_1k.jpg" % [folder_path, prefix]

	if ResourceLoader.exists(diff_path):
		mat.albedo_texture = load(diff_path) as Texture2D
	if ResourceLoader.exists(nor_path):
		mat.normal_enabled = true
		mat.normal_texture = load(nor_path) as Texture2D
		mat.normal_scale = 1.0
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path) as Texture2D
	return mat


static func find_animation_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is AnimationPlayer:
			return cur as AnimationPlayer
		for child: Node in cur.get_children():
			stack.append(child)
	return null


static func play_best_animation(
	anim_player: AnimationPlayer,
	candidates: Array[String],
	loop_fallback: bool = true,
	blend_time: float = 0.16,
	speed_scale: float = 1.0
) -> void:
	if anim_player == null:
		return
	var anims: PackedStringArray = anim_player.get_animation_list()
	if anims.is_empty():
		return
	var chosen := &""
	for cand: String in candidates:
		var cand_low: String = cand.to_lower()
		# Prefer exact suffix match (after '|' or full name)
		for a: String in anims:
			var tail: String = a.get_slice("|", a.get_slice_count("|") - 1).to_lower()
			if tail == cand_low:
				chosen = StringName(a)
				break
		if chosen != &"":
			break
		for a: String in anims:
			if a.to_lower().contains(cand_low):
				chosen = StringName(a)
				break
		if chosen != &"":
			break
	if chosen == &"":
		return
	var anim_res: Animation = anim_player.get_animation(chosen)
	if anim_res != null and loop_fallback and anim_res.loop_mode == Animation.LOOP_NONE:
		anim_res.loop_mode = Animation.LOOP_LINEAR
	anim_player.speed_scale = speed_scale
	if anim_player.current_animation == String(chosen) and anim_player.is_playing():
		return
	anim_player.play(chosen, blend_time, 1.0, speed_scale < 0.0)


static func apply_rim_or_tint_to_meshes(root: Node, accent_color: Color, emission_strength: float = 0.0) -> void:
	if root == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var mat: Material = mi.get_active_material(0)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = dup.albedo_color.lerp(accent_color, 0.42)
				if emission_strength > 0.01:
					dup.emission_enabled = true
					dup.emission = accent_color
					dup.emission_energy_multiplier = emission_strength
				mi.material_override = dup
		for child: Node in cur.get_children():
			stack.append(child)
