# File: tools/BudgetCheck.gd
# DOCU: Checks a game against the approved rendering rules (docs/RENDERING.md, the optimization register) so a rule
# break fails the build instead of shipping. tests/TestBudgets.gd runs it with the other tests, and
# tools/check_budgets.gd prints the full report:
#   godot --headless --path . -s tools/check_budgets.gd
# FAIL (the build stops):
#   - not the Compatibility renderer, ETC2/ASTC import off, or the Web preset with threads on
#   - a shadowed OmniLight3D or SpotLight3D in a scene (rule 4)
#   - Label3D made in code, or more than MAX_LABEL3D in scenes (rule 2: batched text)
#   - a model listed for baking (tools/bake_vat.json) over CROWD_TRIANGLES (rule 16)
#   - JSON data in assets/ but "*.json" missing from the Web preset's include filter (SheetAtlas, BakedCrowd)
# WARN (shown, not fatal): particle nodes made in code (rule 7), models with more than one material that aren't
# baked (rule 8), models over MODEL_TRIANGLES, textures over MAX_TEXTURE px, a scene's sun casting shadows by default
# (rule 4), 3D without ShaderWarmup (rule 6) or without render scale 0.75 (rule 5), a warm-up with no LoadingScreen to
# cover it (rule 26).
# A game can accept a finding only with a reason, in tools/budget_exceptions.json:
#   {"accept": [{"starts_with": "res://assets/models/crab.glb", "reason": "stress test: heavy on purpose"}]}
# Accepted findings still print, marked ACCEPTED, so a reviewer sees them. Shared components (scenes/components/)
# are platform code and aren't checked here.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name BudgetCheck
extends RefCounted

const MAX_LABEL3D: int = 8
const CROWD_TRIANGLES: int = 1000
const MODEL_TRIANGLES: int = 5000
const MAX_TEXTURE: int = 2048
const SKIP_DIRS: Array[String] = [".godot", ".git", "build", "tests", "tools", "addons", "components", "starters"]

# DOCU: Run every check on the project in res://
# @return: Dictionary - {fails, warns, accepted: Array[String]}
# Last Updated At: 2026-11-13
# @author Tenkai
static func run() -> Dictionary:
	var fails: Array[String] = []
	var warns: Array[String] = []
	var files := _files("res://")
	_project(fails, warns, files)
	var uses_3d := false
	var label3d := 0
	var any_warmup := false
	var any_loading := false
	for f in files:
		if f.ends_with(".tscn"):
			var scene := FileAccess.get_file_as_string(f)
			uses_3d = uses_3d or scene.contains("type=\"Camera3D\"")      # a 3D game has a 3D camera
			label3d += scene.count("type=\"Label3D\"")
			any_loading = any_loading or scene.contains("LoadingScreen")
			for node in _nodes(scene):
				if node.type in ["OmniLight3D", "SpotLight3D"] and node.props.get("shadow_enabled") == "true":
					fails.append("%s: %s \"%s\" casts shadows (rule 4: only the sun, as a setting)" % [f, node.type, node.name])
				if node.type == "DirectionalLight3D" and node.props.get("shadow_enabled") == "true":
					warns.append("%s: the sun \"%s\" casts shadows by default (rule 4: make shadows a setting, off on phones)" % [f, node.name])
		elif f.ends_with(".gd"):
			var code := FileAccess.get_file_as_string(f)
			if code.contains("Label3D.new()"):
				fails.append("%s: makes Label3D in code (rule 2: use BatchedText3D)" % f)
			if code.contains("GPUParticles3D.new()") or code.contains("CPUParticles3D.new()"):
				warns.append("%s: makes particle nodes in code (rule 7: pool repeated effects with ShaderBursts)" % f)
			any_warmup = any_warmup or code.contains("ShaderWarmup.warm(")
			any_loading = any_loading or code.contains("LoadingScreen")
			uses_3d = uses_3d or code.contains("Camera3D.new()")
		elif f.get_extension() in ["png", "jpg", "webp"]:
			var img := Image.load_from_file(ProjectSettings.globalize_path(f))
			if img and maxi(img.get_width(), img.get_height()) > MAX_TEXTURE:
				warns.append("%s: %dx%d is over %d px (rule 12: big textures stall on load)" % [f, img.get_width(), img.get_height(), MAX_TEXTURE])
	if label3d > MAX_LABEL3D:
		fails.append("%d Label3D nodes in scenes, over %d (rule 2: use BatchedText3D)" % [label3d, MAX_LABEL3D])
	_models(fails, warns, files)
	if uses_3d and not (any_warmup or any_loading):
		warns.append("3D without ShaderWarmup.warm() (rule 6: warm every shader behind the loading screen)")
	if any_warmup and not any_loading:
		warns.append("ShaderWarmup.warm() without a LoadingScreen (rule 26: warm under LoadingScreen, which covers the copies and shows progress)")
	if uses_3d and not is_equal_approx(float(ProjectSettings.get_setting("rendering/scaling_3d/scale", 1.0)), 0.75) and not _code(files).contains("scaling_3d_scale"):
		warns.append("3D render scale isn't 0.75 (rule 5: set rendering/scaling_3d/scale or scaling_3d_scale)")
	var accepted: Array[String] = []
	var exceptions: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/budget_exceptions.json")) if FileAccess.file_exists("res://tools/budget_exceptions.json") else null
	if exceptions is Dictionary:
		for e in exceptions.get("accept", []):
			if str(e.get("reason", "")).strip_edges() == "":
				fails.append("tools/budget_exceptions.json: \"%s\" has no reason" % e.get("starts_with", "?"))
				continue
			for list in [fails, warns]:
				for finding in list.duplicate():
					if finding.begins_with(e.starts_with):
						list.erase(finding)
						accepted.append("%s (accepted: %s)" % [finding, e.reason])
	return {"fails": fails, "warns": warns, "accepted": accepted}

static func _project(fails: Array[String], warns: Array[String], files: Array[String]) -> void:
	if ProjectSettings.get_setting("rendering/renderer/rendering_method", "") != "gl_compatibility":
		fails.append("project.godot: the renderer isn't gl_compatibility (locked setting)")
	if not ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false):
		fails.append("project.godot: ETC2/ASTC import is off (locked setting; phones need it)")
	var preset := FileAccess.get_file_as_string("res://export_presets.cfg")
	if preset.contains("variant/thread_support=true"):
		fails.append("export_presets.cfg: the Web preset uses threads (locked: single-threaded)")
	var has_json := files.any(func(f: String) -> bool: return f.begins_with("res://assets/") and f.ends_with(".json"))
	var include := preset.get_slice("include_filter=", 1).get_slice("\n", 0)
	if has_json and not include.contains("*.json"):
		fails.append("export_presets.cfg: assets/ has JSON (SheetAtlas, BakedCrowd) but include_filter lacks \"*.json\"")

static func _models(fails: Array[String], warns: Array[String], files: Array[String]) -> void:
	var baked := {}
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/bake_vat.json")) if FileAccess.file_exists("res://tools/bake_vat.json") else null
	if config is Dictionary:
		for m in config.get("models", {}).values():
			baked[m.scene] = true
	for f in files:
		if not f.get_extension() in ["glb", "gltf"]:
			continue
		var scene: PackedScene = load(f)
		if scene == null:
			continue
		var root := scene.instantiate()
		var tris := 0
		var materials := 0
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = mi.mesh
			materials += mesh.get_surface_count()
			for s in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(s)
				tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arrays[Mesh.ARRAY_INDEX] else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		root.free()
		if baked.has(f):
			if tris > CROWD_TRIANGLES:
				fails.append("%s: %d triangles, over %d for a crowd model (rule 16)" % [f, tris, CROWD_TRIANGLES])
		else:
			if materials > 1:
				warns.append("%s: %d materials = %d draw calls per copy (rule 8: merge, or bake it)" % [f, materials, materials])
			if tris > MODEL_TRIANGLES:
				warns.append("%s: %d triangles (rule 3: low-poly)" % [f, tris])

# Every file under a folder, skipping the folders the checks don't cover
static func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for name in DirAccess.get_files_at(dir):
		out.append(dir.path_join(name))
	for sub in DirAccess.get_directories_at(dir):
		if not sub in SKIP_DIRS:
			out.append_array(_files(dir.path_join(sub)))
	return out

static func _code(files: Array[String]) -> String:
	var all := ""
	for f in files:
		if f.ends_with(".gd"):
			all += FileAccess.get_file_as_string(f)
	return all

# The nodes of a .tscn: {name, type, props}
static func _nodes(scene: String) -> Array[Dictionary]:
	var nodes: Array[Dictionary] = []
	var current: Dictionary = {}
	for line in scene.split("\n"):
		if line.begins_with("[node "):
			current = {"name": _attr(line, "name"), "type": _attr(line, "type"), "props": {}}
			nodes.append(current)
		elif line.begins_with("["):
			current = {}
		elif current and line.contains(" = "):
			current.props[line.get_slice(" = ", 0).strip_edges()] = line.get_slice(" = ", 1).strip_edges()
	return nodes

static func _attr(line: String, key: String) -> String:
	var at := line.find(key + "=\"")
	return line.substr(at + key.length() + 2).get_slice("\"", 0) if at >= 0 else ""
