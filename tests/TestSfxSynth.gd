# File: tests/TestSfxSynth.gd
# DOCU: SfxSynth makes playable 16-bit sounds of the asked length that aren't silent and don't clip.
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func testSoundsAreMade() -> void:
	var blip := SfxSynth.blip(880.0, 1320.0, 0.12)
	checkEqual(blip.format, AudioStreamWAV.FORMAT_16_BITS, "16-bit")
	checkEqual(blip.data.size(), int(0.12 * SfxSynth.RATE) * 2, "the asked length")
	checkEqual(SfxSynth.all().size(), 4, "four sounds")
	for w in SfxSynth.all():
		var loudest := 0
		for i in range(0, w.data.size(), 2):
			loudest = maxi(loudest, absi(w.data.decode_s16(i)))
		check(loudest > 3000, "not silent")
		check(loudest <= 32000, "no clipping")
