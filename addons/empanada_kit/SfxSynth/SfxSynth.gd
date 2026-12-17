# File: addons/empanada_kit/SfxSynth/SfxSynth.gd
# DOCU: Small game sounds made in code at load, as AudioStreamWAV (16-bit mono, 22,050 Hz): no files to download or
# license. Each is a few thousand samples, made in a few milliseconds. Play them like any stream (they play as Web
# Audio samples on the web).
#   var pickup := SfxSynth.blip(880.0, 1320.0, 0.12)   # a rising chime
#   var land := SfxSynth.thud(0.15)                     # a soft low knock
#   var swish := SfxSynth.woosh(0.25)                   # filtered noise
# Last Updated At: 2026-11-13
# @author Tenkai
class_name SfxSynth
extends RefCounted

const RATE: int = 22050

# DOCU: A sine chime gliding from `from_hz` to `to_hz` over `seconds`, fading out
static func blip(from_hz: float, to_hz: float, seconds: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(from_hz, to_hz, t) / RATE
		data[i] = sin(phase) * (1.0 - t) * minf(1.0, i / 60.0)
	return _wav(data)

# DOCU: A low knock: a sine dropping from 160 Hz to 50 Hz, fading fast
static func thud(seconds: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(160.0, 50.0, sqrt(t)) / RATE
		data[i] = sin(phase) * pow(1.0 - t, 3.0)
	return _wav(data)

# DOCU: A swish: noise through a one-pole filter that opens then closes, rising then falling
static func woosh(seconds: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := Mulberry32.new(3)
	var low := 0.0
	for i in n:
		var t := float(i) / n
		var open := sin(PI * t)                 # 0 -> 1 -> 0
		low += (rng.nextFloat() * 2.0 - 1.0 - low) * (0.05 + 0.5 * open)
		data[i] = low * open * 1.6
	return _wav(data)

# DOCU: A short tick: a 2 kHz burst, a few milliseconds long
static func tick() -> AudioStreamWAV:
	var n := int(0.03 * RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / n
		data[i] = sin(TAU * 2000.0 * i / RATE) * pow(1.0 - t, 4.0)
	return _wav(data)

# DOCU: The set Yungib's sound test plays: chime, knock, swish, tick
static func all() -> Array:
	return [blip(880.0, 1320.0, 0.12), thud(0.15), woosh(0.25), tick()]

static func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
