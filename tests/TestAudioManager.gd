# File: tests/TestAudioManager.gd
# DOCU: AudioManager mixes everything in Godot (streams, not Web Audio samples), drops effects past
# MAX_SFX_PER_SECOND, and plays layered music whose layers turn on and off.
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func testStreamsAndRateCap() -> void:
	var tick := SfxSynth.tick()
	var played := 0
	var dropped := false
	# Start at the top of a second, so all the calls land in the same one
	while Time.get_ticks_msec() % 1000 > 200:
		OS.delay_msec(5)
	for i in AudioManager.MAX_SFX_PER_SECOND + 5:
		var player := AudioManager.playStream(tick)
		if player == null:
			dropped = true
			continue
		check(player.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "effects mix in Godot, not as Web Audio samples")
		player.stop()                       # frees the player, so only the rate cap can drop one
		played += 1
	checkEqual(played, AudioManager.MAX_SFX_PER_SECOND, "at most MAX_SFX_PER_SECOND a second")
	check(dropped, "the rest are dropped")

func testMusicLayers() -> void:
	var layers := [SfxSynth.woosh(1.0), SfxSynth.woosh(1.0), SfxSynth.woosh(1.0)]
	AudioManager.playMusicLayers(layers)
	AudioManager.setMusicLayers(2, 0.0)
	var sync: AudioStreamSynchronized = AudioManager._layers
	checkEqual(sync.stream_count, 3, "three layers")
	checkEqual(sync.get_sync_stream_volume(1), 0.0, "layer 2 on")
	checkEqual(sync.get_sync_stream_volume(2), AudioManager.LAYER_OFF_DB, "layer 3 off")
	sync.set_sync_stream_volume(1, -10.0)
	AudioManager.setMusicLayers(2, 0.0)
	checkEqual(sync.get_sync_stream_volume(1), -10.0, "asking for the layers already on changes nothing")
	AudioManager.setMusicLayers(3, 0.0)
	checkEqual(sync.get_sync_stream_volume(2), 0.0, "a new count still changes them")
	AudioManager.stopMusic(0.0)
