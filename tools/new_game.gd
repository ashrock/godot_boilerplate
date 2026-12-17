# File: tools/new_game.gd
# DOCU: Turns this template into a new game, once. Asks (or takes as options) the game's name, 2D or 3D, and portrait
# or landscape; then names the project, installs the matching starter game from starters/, removes what the game
# won't use, trims AGENTS.md to that kind of game, checks the project imports and the tests pass, and removes itself.
#   godot --headless --path . -s tools/new_game.gd                     (asks in the terminal)
#   godot --headless --path . -s tools/new_game.gd -- --name "Bamboo Run" --mode 2d --orientation portrait
# AI assistants: ask the developer the three questions first, then use the second form (no terminal questions).
# Last Updated At: 2026-11-13
# @author EMPANADA
extends SceneTree

const STARTERS: String = "res://starters/"
const MAIN_SCENE: String = "res://scenes/screens/GameScreen/GameScreen.tscn"
# What a 2D game doesn't use (3D-only parts and their tests)
const ONLY_3D: Array[String] = [
	"res://addons/empanada_kit/BakedCrowd", "res://addons/empanada_kit/BatchedText3D",
	"res://addons/empanada_kit/BatchedBars3D", "res://addons/empanada_kit/ShaderBursts",
	"res://tools/BakeVat.gd", "res://tools/bake_vat.json", "res://tools/make-glyph-atlas.py",
	"res://tests/TestBakedCrowd.gd", "res://tests/TestBatchedText3D.gd", "res://tests/TestBatchedBars3D.gd",
]
# What a 3D game doesn't use (2D-only parts and their tests)
const ONLY_2D: Array[String] = [
	"res://addons/empanada_kit/TerrainTiles", "res://addons/empanada_kit/ShaderParticles2D",
	"res://addons/empanada_kit/MeleeSweep", "res://addons/empanada_kit/CutoutPuppet",
	"res://tests/TestTerrainParticles.gd", "res://tests/fixtures/tiles",
	"res://tests/TestMeleeSweep.gd", "res://tests/TestCutoutPuppet.gd", "res://tests/fixtures/puppet",
]
# The template's own leftovers, gone in every new game
const TEMPLATE_ONLY: Array[String] = [
	"res://scenes/components/ExampleComponent", "res://GODOT_BOILERPLATE_GUIDE.md", "res://PROGRESS.md",
	"res://starters",
]

var _archive_failed := false

func _init() -> void:
	var answers := _answers()
	if answers.is_empty():
		quit(2)
		return
	if not DirAccess.dir_exists_absolute(STARTERS):
		printerr("This project is already set up (starters/ is gone). Nothing to do.")
		quit(1)
		return
	if DirAccess.dir_exists_absolute("res://.template-backup"):
		printerr("Setup requires a fresh template copy.")
		quit(1)
		return
	print("Setting up \"%s\" (%s, %s, id %s)" % [answers.name, answers.mode.to_upper(), answers.orientation, answers.id])
	_copyTree(STARTERS + "common", "res://")
	_copyTree(STARTERS + answers.mode, "res://")
	_settings(answers)
	_manifest(answers)
	_agents(answers)
	_readme(answers)
	var gone: Array[String] = TEMPLATE_ONLY.duplicate()
	if answers.mode == "2d":
		gone.append_array(ONLY_3D)
		_trimEffectShaders()
	else:
		gone.append_array(ONLY_2D)
	for path in gone:
		_remove(path)
	print("Checking the project imports and the tests pass...")
	var ok := _check()
	_remove("res://tools/new_game.gd")
	ok = ok and not _archive_failed
	if ok:
		print("\nDone: %s is ready. Run it in Godot, then change the starter (scenes/screens/GameScreen/, scripts/game/)" % answers.name)
		print("into your game step by step. AI assistants: read AGENTS.md first.")
	else:
		printerr("\nSetup or validation failed: see above. Fix them before building on it.")
	quit(0 if ok else 1)

# ==================== ANSWERS ====================
# From --name/--mode/--orientation (after `--`), asking in the terminal for any that are missing
func _answers() -> Dictionary:
	var a := {"name": "", "mode": "", "orientation": ""}
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		var key := args[i].trim_prefix("--")
		if key in a:
			a[key] = args[i + 1].strip_edges()
	var interactive := OS.get_stdin_type() == OS.STD_HANDLE_CONSOLE
	if a.name == "" and interactive:
		a.name = _ask("Game name: ")
	if a.mode == "" and interactive:
		a.mode = _ask("2D or 3D? [2d/3d]: ").to_lower()
	if a.orientation == "" and interactive:
		a.orientation = _ask("Portrait or landscape? [portrait/landscape]: ").to_lower()
	a.mode = a.mode.to_lower()
	var problems: Array[String] = []
	if a.name == "":
		problems.append("--name is missing")
	if a.mode not in ["2d", "3d"]:
		problems.append("--mode must be 2d or 3d")
	if a.orientation not in ["portrait", "landscape"]:
		problems.append("--orientation must be portrait or landscape")
	if not problems.is_empty():
		printerr("Can't set up: " + ", ".join(problems))
		printerr("Usage: godot --headless --path . -s tools/new_game.gd -- --name \"My Game\" --mode 2d|3d --orientation portrait|landscape")
		return {}
	a.id = _slug(a.name)
	return a

func _ask(question: String) -> String:
	printraw(question)
	return OS.read_string_from_stdin(1024).strip_edges()

# "Bamboo Run!" -> "bamboo-run"
static func _slug(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "-"
	while out.contains("--"):
		out = out.replace("--", "-")
	return out.trim_prefix("-").trim_suffix("-")

# ==================== CHANGES ====================
func _settings(a: Dictionary) -> void:
	ProjectSettings.set_setting("application/config/name", a.name)
	# user:// = /userfs/<id> in the app: every game shares one browser storage, so the folder is the unique game id
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", a.id)
	ProjectSettings.set_setting("application/run/main_scene", MAIN_SCENE)
	var long_side := 1280
	var short_side := 720
	var portrait: bool = a.orientation == "portrait"
	ProjectSettings.set_setting("display/window/size/viewport_width", short_side if portrait else long_side)
	ProjectSettings.set_setting("display/window/size/viewport_height", long_side if portrait else short_side)
	ProjectSettings.set_setting("display/window/handheld/orientation", 1 if portrait else 0)
	if a.mode == "3d":
		ProjectSettings.set_setting("rendering/scaling_3d/scale", 0.75)   # rule 7
	ProjectSettings.save()

func _manifest(a: Dictionary) -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://manifest.json"))
	m.id = a.id
	m.version = "0.1.0"
	m.orientation = a.orientation
	for key in m:
		if m[key] is float and m[key] == floorf(m[key]):
			m[key] = int(m[key])          # JSON numbers come back as floats; keep whole numbers whole
	FileAccess.open("res://manifest.json", FileAccess.WRITE).store_string(JSON.stringify(m, "  ", false) + "\n")

# AGENTS.md: drop the setup section and the other mode's rules, and say what this game is
func _agents(a: Dictionary) -> void:
	var text := FileAccess.get_file_as_string("res://AGENTS.md").replace("\r\n", "\n")
	text = _cut(text, "<!-- setup:start -->", "<!-- setup:end -->\n", "This game: **%s**, %s, %s (id `%s`), made from the EMPANADA game template.\n" % [a.name, a.mode.to_upper(), a.orientation, a.id])
	var other := "3d" if a.mode == "2d" else "2d"
	var cut := _cut(text, "<!-- only:%s -->" % other, "<!-- /only -->\n", "")
	while cut != text:                                     # every block for the other kind, not just the first
		text = cut
		cut = _cut(text, "<!-- only:%s -->" % other, "<!-- /only -->\n", "")
	text = text.replace("<!-- only:%s -->\n" % a.mode, "").replace("<!-- /only -->\n", "")
	FileAccess.open("res://AGENTS.md", FileAccess.WRITE).store_string(text)

func _readme(a: Dictionary) -> void:
	FileAccess.open("res://README.md", FileAccess.WRITE).store_string("""# %s

An EMPANADA mini game (%s, %s), made from the EMPANADA game template.

- AI assistants: `AGENTS.md`
- The developer guide (rules, budgets, how-tos, submission checklist): `docs/GAME-DEV-GUIDE.md`
- Tests: `godot --headless --path . -s tests/RunTests.gd`
- Watch it play itself: `godot --path . -- --autoplay`
- Build: `bash ci/export.sh` (writes `build/%s.pck` and `build/manifest.json`)
""" % [a.name, a.mode.to_upper(), a.orientation, a.id])

# A 2D game keeps only the 2D effect shader (the full-screen rain); the rest are 3D
func _trimEffectShaders() -> void:
	var dir := "res://addons/empanada_kit/EffectShaders/"
	for f in DirAccess.get_files_at(dir):
		if not f.begins_with("rain_screen"):
			_remove(dir + f)

# ==================== CHECK ====================
# Import the project (new scripts register their classes), then run the tests, in a second Godot
func _check() -> bool:
	var godot := OS.get_executable_path()
	var root := ProjectSettings.globalize_path("res://")
	var out: Array = []
	OS.execute(godot, ["--headless", "--import", "--path", root], out, true)     # waits for every import
	OS.execute(godot, ["--headless", "--editor", "--path", root, "--quit"], out, true)
	out.clear()
	var code := OS.execute(godot, ["--headless", "--path", root, "-s", "tests/RunTests.gd"], out, true)
	for line in str(out[0] if out.size() > 0 else "").split("\n"):
		if line.contains(" passed,") or line.begins_with("FAIL"):
			print("  " + line)
	return code == 0

# ==================== FILES ====================
func _copyTree(from: String, to: String) -> void:
	for d in DirAccess.get_directories_at(from):
		DirAccess.make_dir_recursive_absolute(to.path_join(d))
		_copyTree(from.path_join(d), to.path_join(d))
	for f in DirAccess.get_files_at(from):
		if f != ".gdignore":
			DirAccess.copy_absolute(from.path_join(f), to.path_join(f))

# Keep unused files recoverable in a hidden folder outside the imported resource tree.
func _remove(path: String) -> void:
	for source in [path, path + ".uid"]:
		if not FileAccess.file_exists(source) and not DirAccess.dir_exists_absolute(source):
			continue
		var target := "res://.template-backup/".path_join(source.trim_prefix("res://"))
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if DirAccess.rename_absolute(source, target) != OK:
			printerr("Could not archive " + source)
			_archive_failed = true

static func _cut(text: String, start: String, end: String, put: String) -> String:
	var i := text.find(start)
	var j := text.find(end, i)
	if i < 0 or j < 0:
		return text
	return text.substr(0, i) + put + text.substr(j + end.length())
