class_name InboxAssetLoader
extends RefCounted
## Detector e carregador automático de modelos externos drop-in (`.glb`/`.gltf`/`.fbx`)
## colocados pelo usuário em `res://assets/inbox/<categoria>/` (Mixamo e Sketchfab CC0/CC-BY).

const INBOX_ROOT: String = "res://assets/inbox"
const CATEGORIES: Array[StringName] = [&"soldier", &"turrets", &"core", &"enemies", &"weapons"]
const MODEL_EXTENSIONS: Array[String] = [".glb", ".gltf", ".fbx", ".tscn", ".scn"]
const ANIM_ONLY_KEYWORDS: Array[String] = [
	"run", "walk", "strafe", "firing", "fire", "shoot",
	"reload", "roll", "death", "dying", "idle", "aim", "sprint",
]
const CHARACTER_PRIORITY_KEYWORDS: Array[String] = [
	"t-pose", "tpose", "character", "vanguard", "swat", "soldier", "exo", "mesh", "skin",
]


static func get_category_dir(category: StringName) -> String:
	return "%s/%s" % [INBOX_ROOT, String(category)]


static func _list_category_models(category: StringName) -> Array[String]:
	var out: Array[String] = []
	var dir_path: String = get_category_dir(category)
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	var file_name: String = da.get_next()
	while not file_name.is_empty():
		if not da.current_is_dir() and not file_name.begins_with("."):
			var lower: String = file_name.to_lower()
			if not lower.ends_with(".import") and not lower.ends_with(".uid") and not lower.ends_with(".md") and not lower.ends_with(".gitkeep"):
				var valid_ext: bool = false
				for ext: String in MODEL_EXTENSIONS:
					if lower.ends_with(ext):
						valid_ext = true
						break
				if valid_ext:
					var full_path: String = "%s/%s" % [dir_path, file_name]
					if ResourceLoader.exists(full_path):
						out.append(full_path)
		file_name = da.get_next()
	da.list_dir_end()
	out.sort()
	return out


static func _looks_like_anim_only_clip(stem_lower: String) -> bool:
	for ck: String in CHARACTER_PRIORITY_KEYWORDS:
		if stem_lower.contains(ck):
			return false
	for ak: String in ANIM_ONLY_KEYWORDS:
		if stem_lower.contains(ak):
			return true
	return false


static func find_model_override(
	category: StringName,
	base_names: Array[String],
	fallback_first_in_folder: bool = false
) -> String:
	var candidates: Array[String] = _list_category_models(category)
	if candidates.is_empty():
		return ""

	for base_raw: String in base_names:
		var base_low: String = base_raw.to_lower()
		for full_path: String in candidates:
			var stem: String = full_path.get_file().get_basename().to_lower()
			if stem == base_low:
				return full_path
		for full_path: String in candidates:
			var stem: String = full_path.get_file().get_basename().to_lower()
			if stem.begins_with(base_low) or stem.contains(base_low):
				return full_path

	if not fallback_first_in_folder:
		return ""

	if category == &"soldier":
		for full_path: String in candidates:
			var stem: String = full_path.get_file().get_basename().to_lower()
			if not _looks_like_anim_only_clip(stem):
				return full_path

	return candidates[0]


static func list_animation_clips(category: StringName, exclude_path: String = "") -> Array[String]:
	var out: Array[String] = []
	for full_path: String in _list_category_models(category):
		if full_path == exclude_path:
			continue
		var low: String = full_path.to_lower()
		if low.ends_with(".fbx") or low.ends_with(".glb") or low.ends_with(".gltf"):
			out.append(full_path)
	return out


static func _sanitize_anim_name(raw_stem: String) -> String:
	var clean: String = raw_stem.strip_edges().to_lower()
	clean = clean.replace(" ", "_").replace("-", "_").replace(".", "_")
	while clean.contains("__"):
		clean = clean.replace("__", "_")
	return clean


static func merge_external_animations(target_anim_player: AnimationPlayer, anim_paths: Array[String]) -> int:
	if target_anim_player == null or anim_paths.is_empty():
		return 0

	var lib: AnimationLibrary = null
	if target_anim_player.has_animation_library(&"mixamo"):
		lib = target_anim_player.get_animation_library(&"mixamo")
	else:
		lib = AnimationLibrary.new()
		target_anim_player.add_animation_library(&"mixamo", lib)

	var merged_count: int = 0
	for path: String in anim_paths:
		if not ResourceLoader.exists(path):
			continue
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			continue
		var temp_inst: Node = packed.instantiate()
		if temp_inst == null:
			continue
		var src_player: AnimationPlayer = AssetSwapHelper.find_animation_player(temp_inst)
		if src_player != null:
			var stem: String = _sanitize_anim_name(path.get_file().get_basename())
			var src_anims: PackedStringArray = src_player.get_animation_list()
			var picked_anim: Animation = null
			for anim_name: String in src_anims:
				if anim_name.to_lower().ends_with("reset"):
					continue
				picked_anim = src_player.get_animation(anim_name)
				if picked_anim != null:
					break
			if picked_anim != null:
				var anim_copy: Animation = picked_anim.duplicate(true) as Animation
				if anim_copy != null:
					var non_loop: bool = (
						stem.contains("death")
						or stem.contains("dying")
						or stem.contains("roll")
						or stem.contains("reload")
					)
					anim_copy.loop_mode = Animation.LOOP_NONE if non_loop else Animation.LOOP_LINEAR
					var lib_key := StringName(stem)
					if lib.has_animation(lib_key):
						lib.remove_animation(lib_key)
					if lib.add_animation(lib_key, anim_copy) == OK:
						merged_count += 1
		temp_inst.free()
	return merged_count


static func _find_anim_by_keywords(anims: PackedStringArray, includes: Array[String], excludes: Array[String] = []) -> String:
	for a: String in anims:
		var low: String = a.to_lower()
		var excluded: bool = false
		for ex: String in excludes:
			if low.contains(ex):
				excluded = true
				break
		if excluded:
			continue
		for inc: String in includes:
			if low.contains(inc):
				return a
	return ""


static func build_locomotion_blend_tree(holder: Node3D, anim_player: AnimationPlayer) -> AnimationTree:
	if holder == null or anim_player == null:
		return null
	var anims: PackedStringArray = anim_player.get_animation_list()
	if anims.is_empty():
		return null

	var anim_idle: String = _find_anim_by_keywords(anims, ["idle"], ["death", "dying"])
	var anim_fwd: String = _find_anim_by_keywords(anims, ["rifle_run", "run", "walk"], ["back", "backward", "left", "right", "strafe"])
	var anim_bwd: String = _find_anim_by_keywords(anims, ["backward", "run_back", "back"])
	var anim_left: String = _find_anim_by_keywords(anims, ["strafe_left", "run_left", "left"])
	var anim_right: String = _find_anim_by_keywords(anims, ["strafe_right", "run_right", "right"])

	if anim_idle.is_empty() or anim_fwd.is_empty():
		return null
	if anim_bwd.is_empty() and anim_left.is_empty() and anim_right.is_empty():
		return null

	if anim_bwd.is_empty():
		anim_bwd = anim_fwd
	if anim_left.is_empty():
		anim_left = anim_fwd
	if anim_right.is_empty():
		anim_right = anim_fwd

	var blend := AnimationNodeBlendSpace2D.new()
	blend.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED

	var pts: Array[Dictionary] = [
		{"anim": anim_idle, "pos": Vector2(0.0, 0.0)},
		{"anim": anim_fwd, "pos": Vector2(0.0, 1.0)},
		{"anim": anim_bwd, "pos": Vector2(0.0, -1.0)},
		{"anim": anim_left, "pos": Vector2(-1.0, 0.0)},
		{"anim": anim_right, "pos": Vector2(1.0, 0.0)},
	]
	for p: Dictionary in pts:
		var node_anim := AnimationNodeAnimation.new()
		node_anim.animation = StringName(p["anim"])
		blend.add_blend_point(node_anim, p["pos"] as Vector2)

	var sm := AnimationNodeStateMachine.new()
	sm.add_node(&"Locomotion", blend, Vector2(220.0, 80.0))
	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Locomotion", start_tr)

	var tree := AnimationTree.new()
	tree.name = "InboxLocomotionTree"
	holder.add_child(tree)
	tree.anim_player = tree.get_path_to(anim_player)
	tree.tree_root = sm
	tree.active = true
	return tree


static func get_inbox_summary() -> Dictionary:
	var summary: Dictionary = {}
	for cat: StringName in CATEGORIES:
		var files: Array[String] = []
		for p: String in _list_category_models(cat):
			files.append(p.get_file())
		summary[String(cat)] = files
	return summary
