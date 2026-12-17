# File: addons/empanada_kit/CameraShake/CameraShake.gd
# DOCU: Screen shake for a Camera3D or Camera2D. Hits add "trauma" (0..1); it fades by itself, and the shake is
# trauma squared, so small hits barely move and big ones kick. It moves the picture, not the camera: Camera3D's
# h_offset/v_offset (Camera2D: offset), so your own camera code, billboards and world <-> screen conversions keep
# working while it shakes. CameraShake.strength is the player's setting: 0 turns shake off for motion-sensitive
# players (offer it in Settings).
#   var shake := CameraShake.new()
#   shake.camera = camera
#   add_child(shake)
#   shake.add(0.4)                    # on a big hit
# It owns the camera's offsets: don't set h_offset/v_offset (Camera2D: offset) yourself while it runs.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name CameraShake
extends Node

static var strength: float = 1.0          # the player's setting: 0 = off, 1 = full

@export var camera: Node                  # Camera3D or Camera2D
@export var max_offset: float = 0.3       # at full trauma: metres for a Camera3D, pixels for a Camera2D (try 16)
@export var decay: float = 1.2            # trauma lost per second
@export var frequency: float = 18.0       # how fast it jitters

var trauma: float = 0.0

var _noise := FastNoiseLite.new()
var _t: float = 0.0

# DOCU: Shake more (trauma adds up to 1)
func _init() -> void:
	# FastNoiseLite's default frequency (0.01) makes the noise ~100x too slow and tiny: the picture barely drifts
	# (Arena 3D 0.8.0-0.8.2 "shook" by under 1% of max_offset). 1.0: `frequency` above is in jitters per second.
	_noise.frequency = 1.0

func add(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)

func _process(delta: float) -> void:
	_t += delta
	trauma = maxf(0.0, trauma - decay * delta)
	var s := trauma * trauma * strength * max_offset
	var off := Vector2(_noise.get_noise_2d(_t * frequency, 0.0), _noise.get_noise_2d(_t * frequency, 100.0)) * 2.0 * s
	if camera is Camera3D:
		camera.h_offset = off.x
		camera.v_offset = off.y
	elif camera is Camera2D:
		camera.offset = off
