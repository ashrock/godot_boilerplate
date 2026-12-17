# File: addons/empanada_kit/StatsOverlay/StatsOverlay.gd
# DOCU: A small on-screen readout of how hard the game is working: frames per second, frame time (average and worst
# over the last half second, and the worst since the game started), draw calls, objects and primitives drawn per frame,
# video and texture memory, and the GPU's largest allowed texture. snapshot() gives the same numbers as a Dictionary,
# for Platform.track(). Drop it into any test game's screen.
# The worst frame matters more than the average: one 80 ms frame is a visible stutter even at "58 fps". The worst since
# start catches one-off stutters, such as a shader compiling the first time a material shows.
# Last Updated At: 2026-11-12
# @author Tenkai
class_name StatsOverlay
extends Label

const REFRESH_EVERY: float = 0.5
const SKIP_FIRST_FRAMES: int = 5   # the first frames include loading; they'd always be the "worst"

static var _worst_ever_ms: float = 0.0
static var _frames_seen: int = 0
static var _max_texture: int = -1  # read once; -1 until then

var _since_refresh: float = 0.0
var _frames: int = 0
var _frame_sum: float = 0.0
var _frame_worst: float = 0.0

# ==================== LIFECYCLE ====================
func _process(delta: float) -> void:
	_frames_seen += 1
	if _frames_seen > SKIP_FIRST_FRAMES:
		_worst_ever_ms = max(_worst_ever_ms, delta * 1000.0)
	_frames += 1
	_frame_sum += delta
	_frame_worst = max(_frame_worst, delta)
	_since_refresh += delta
	if _since_refresh < REFRESH_EVERY:
		return
	var s := snapshot()
	text = "%d fps   frame %.1f avg / %.1f worst / %.0f ms worst ever\n%d draws   %d objects   %d prims   %.1f MB video (%.1f MB textures)   max texture %d" % [
		s.fps, _frame_sum / _frames * 1000.0, _frame_worst * 1000.0, s.worst_ever_ms,
		s.draw_calls, s.objects, s.primitives, s.video_mb, s.texture_mb, s.max_texture]
	_since_refresh = 0.0
	_frames = 0
	_frame_sum = 0.0
	_frame_worst = 0.0

# ==================== PUBLIC API ====================
# DOCU: The renderer's numbers for the last frame, plus the engine's frames per second
# @return: Dictionary - {fps, frame_ms, worst_ever_ms, draw_calls, objects, primitives, video_mb, texture_mb, max_texture}
# Last Updated At: 2026-11-12
# @author Tenkai
static func snapshot() -> Dictionary:
	return {
		"fps": int(Performance.get_monitor(Performance.TIME_FPS)),
		"frame_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"worst_ever_ms": roundi(_worst_ever_ms),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"max_texture": maxTextureSize(),
	}

# DOCU: The largest texture side the GPU accepts. On the web it's WebGL 2's MAX_TEXTURE_SIZE; elsewhere 0 (unknown).
# @return: int - pixels
# Last Updated At: 2026-11-12
# @author Tenkai
static func maxTextureSize() -> int:
	if _max_texture < 0:
		_max_texture = 0
		if OS.has_feature("web"):
			var gl: Variant = JavaScriptBridge.get_interface("document").createElement("canvas").getContext("webgl2")
			_max_texture = int(gl.getParameter(gl.MAX_TEXTURE_SIZE)) if gl else 0
	return _max_texture
