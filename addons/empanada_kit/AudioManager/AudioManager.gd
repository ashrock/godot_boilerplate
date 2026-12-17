# File: addons/empanada_kit/AudioManager/AudioManager.gd
# DOCU: Manages game audio playback with pooling and volume control
# Provides SFX pooling, music crossfade transitions and layered music (playMusicLayers + setMusicLayers).
# Measured on the test phone (Yungib, 2026-11-13; docs/RENDERING.md rows 55-58):
# - Every player mixes in Godot (PLAYBACK_TYPE_STREAM), not as the browser's Web Audio samples (the web default):
#   samples cost twice as much per sound (smooth to 32 a second, against 64) and crackled first.
# - At most MAX_SFX_PER_SECOND effects a second; more are dropped (a burst of hits shouldn't cost a frame).
# - Music mixes in the game's own loop: it crackles when the game falls under ~30 fps, so keep the game smooth.
# Last Updated At: 2026-11-13
# @author Godot Boilerplate
extends Node

# ==================== AUDIO PLAYERS ====================
var _sfx_player_pool: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _music_player_fade: AudioStreamPlayer  # For crossfading

const SFX_POOL_SIZE: int = 16
const MAX_SFX_PER_SECOND: int = 32
const LAYER_OFF_DB: float = -60.0

var _sfx_second: int = -1                   # the second the count below is for
var _sfx_this_second: int = 0
var _layers: AudioStreamSynchronized         # layered music, from playMusicLayers
var _layers_on: int = -1                     # how many layers setMusicLayers last turned on (-1: none asked yet)

# ==================== VOLUME SETTINGS ====================
var master_volume: float = 1.0
var sfx_volume: float = 1.0
var music_volume: float = 0.7

# ==================== FIRST TAP ====================
# iOS plays no sound in a web view before the player touches the screen, so in a web export nothing plays until
# the first tap. Music asked for before then starts on that tap; sound effects before it are dropped.
var _unlocked: bool = not OS.has_feature("web")
var _waiting_music: Array = []  # [music_name, fade_duration] asked for before the first tap

# ==================== INITIALIZATION ====================
func _ready() -> void:
	_initializeSfxPool()
	_initializeMusicPlayers()
	Platform.paused.connect(_setMusicPaused.bind(true))
	Platform.resumed.connect(_setMusicPaused.bind(false))
	print("AudioManager: Initialized with %d SFX players" % SFX_POOL_SIZE)

func _input(event: InputEvent) -> void:
	if _unlocked or not (event is InputEventScreenTouch or event is InputEventMouseButton) or not event.pressed:
		return
	_unlocked = true
	if not _waiting_music.is_empty():
		if _waiting_music[0] is AudioStreamSynchronized:
			_music_player.stream = _waiting_music[0]
			_music_player.volume_db = linear_to_db(music_volume * master_volume)
			_music_player.play()
		else:
			playMusic(_waiting_music[0], _waiting_music[1])
		_waiting_music = []

# DOCU: Whether sound can play yet (false in a web export until the first tap)
# @return: bool
# Last Updated At: 2026-11-11
# @author Tenkai
func isUnlocked() -> bool:
	return _unlocked

func _initializeSfxPool() -> void:
	for i in range(SFX_POOL_SIZE):
		var player = AudioStreamPlayer.new()
		player.bus = "SFX"
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)
		_sfx_player_pool.append(player)

func _initializeMusicPlayers() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_music_player)

	_music_player_fade = AudioStreamPlayer.new()
	_music_player_fade.bus = "Music"
	_music_player_fade.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_music_player_fade)

# ==================== SFX PLAYBACK ====================
# DOCU: Play a sound effect
# @param sfx_name: Name of the SFX file (without extension)
# @param volume_db: Volume in decibels (default: 0.0)
# @return: AudioStreamPlayer - The player used, or null if none available
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func playSfx(sfx_name: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	if not _unlocked:
		return null
	var stream = _loadSfxStream(sfx_name)
	if not stream:
		push_error("AudioManager: Failed to load SFX: %s" % sfx_name)
		return null
	return playStream(stream, volume_db)

# DOCU: Play any sound effect stream (one made in code by SfxSynth, say), within MAX_SFX_PER_SECOND
# @param stream: AudioStream
# @param volume_db: Volume in decibels (default: 0.0)
# @param pitch: Pitch scale (default: 1.0; 0.9-1.1 at random makes repeats less samey)
# @return: AudioStreamPlayer - The player used, or null if dropped (locked, over the rate, no free player)
# Last Updated At: 2026-11-13
# @author Tenkai
func playStream(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	if not _unlocked:
		return null
	var second := Time.get_ticks_msec() / 1000
	if second != _sfx_second:
		_sfx_second = second
		_sfx_this_second = 0
	if _sfx_this_second >= MAX_SFX_PER_SECOND:
		return null
	var player = _getAvailableSfxPlayer()
	if not player:
		return null
	_sfx_this_second += 1
	player.stream = stream
	player.volume_db = volume_db + linear_to_db(sfx_volume * master_volume)
	player.pitch_scale = pitch
	player.play()
	return player

# DOCU: Play a sound effect at a 3D position (if using 3D audio)
# @param sfx_name: Name of the SFX file
# @param position: 3D position to play from
# @param volume_db: Volume in decibels
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func playSfxAtPosition(sfx_name: String, position: Vector3, volume_db: float = 0.0) -> void:
	# For 2D games, ignore position
	# For 3D games, implement AudioStreamPlayer3D pooling
	playSfx(sfx_name, volume_db)

# ==================== MUSIC PLAYBACK ====================
# DOCU: Play music with optional crossfade
# @param music_name: Name of the music file
# @param fade_duration: Crossfade duration in seconds (0 = instant)
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func playMusic(music_name: String, fade_duration: float = 1.0) -> void:
	if not _unlocked:
		_waiting_music = [music_name, fade_duration]
		return
	var stream = _loadMusicStream(music_name)
	if not stream:
		push_error("AudioManager: Failed to load music: %s" % music_name)
		return

	if fade_duration <= 0.0 or not _music_player.playing:
		# Instant switch
		_music_player.stream = stream
		_music_player.volume_db = linear_to_db(music_volume * master_volume)
		_music_player.play()
	else:
		# Crossfade
		_crossfadeMusic(stream, fade_duration)

# DOCU: Play layered music: every layer loops in step (AudioStreamSynchronized), and setMusicLayers turns them on
# and off as the action builds. Starts with the first layer only. Layers must be the same length and should loop.
# @param layers: Array - music names (as playMusic) or AudioStreams, gentlest first
# Last Updated At: 2026-11-13
# @author Tenkai
func playMusicLayers(layers: Array) -> void:
	_layers = AudioStreamSynchronized.new()
	_layers.stream_count = layers.size()
	for i in layers.size():
		var stream: AudioStream = layers[i] if layers[i] is AudioStream else _loadMusicStream(layers[i])
		if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
			stream.loop = true
		_layers.set_sync_stream(i, stream)
		_layers.set_sync_stream_volume(i, 0.0 if i == 0 else LAYER_OFF_DB)
	_layers_on = 1
	if not _unlocked:
		_waiting_music = [_layers, 0.0]
		return
	_music_player.stream = _layers
	_music_player.volume_db = linear_to_db(music_volume * master_volume)
	_music_player.play()

# DOCU: Turn on the first n layers of playMusicLayers' music and turn off the rest, fading over `fade` seconds. Asking
# for the layers already on does nothing, so calling it every frame is safe (a new fade each frame made the fades fight
# over the volume, which jittered and crackled: Yungib 0.6.1 on the test phone)
# @param n: int - layers on (0 = silent, all = the most intense)
# @param fade: float - seconds (default 1.0)
# Last Updated At: 2026-11-13
# @author Tenkai
func setMusicLayers(n: int, fade: float = 1.0) -> void:
	if _layers == null or n == _layers_on:
		return
	_layers_on = n
	for i in _layers.stream_count:
		var target := 0.0 if i < n else LAYER_OFF_DB
		if fade <= 0.0:
			_layers.set_sync_stream_volume(i, target)
		else:
			var layer := i
			create_tween().tween_method(func(db: float) -> void: _layers.set_sync_stream_volume(layer, db),
				_layers.get_sync_stream_volume(i), target, fade)

# DOCU: Stop music with optional fade out
# @param fade_duration: Fade out duration in seconds (0 = instant)
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func stopMusic(fade_duration: float = 1.0) -> void:
	if fade_duration <= 0.0:
		_music_player.stop()
		return

	var tween = create_tween()
	tween.tween_property(_music_player, "volume_db", -80.0, fade_duration)
	tween.tween_callback(_music_player.stop)

# ==================== VOLUME CONTROL ====================
# DOCU: Set master volume
# @param volume: Volume level (0.0 to 1.0)
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func setMasterVolume(volume: float) -> void:
	master_volume = clamp(volume, 0.0, 1.0)
	_updateMusicVolume()

# DOCU: Set SFX volume
# @param volume: Volume level (0.0 to 1.0)
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func setSfxVolume(volume: float) -> void:
	sfx_volume = clamp(volume, 0.0, 1.0)

# DOCU: Set music volume
# @param volume: Volume level (0.0 to 1.0)
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func setMusicVolume(volume: float) -> void:
	music_volume = clamp(volume, 0.0, 1.0)
	_updateMusicVolume()

# ==================== PRIVATE HELPERS ====================
func _getAvailableSfxPlayer() -> AudioStreamPlayer:
	for player in _sfx_player_pool:
		if not player.playing:
			return player
	return null

func _loadSfxStream(sfx_name: String) -> AudioStream:
	# Try common audio formats
	var extensions = ["wav", "ogg", "mp3"]
	for ext in extensions:
		var path = "res://assets/sounds/sfx/%s.%s" % [sfx_name, ext]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null

func _loadMusicStream(music_name: String) -> AudioStream:
	var extensions = ["ogg", "mp3", "wav"]
	for ext in extensions:
		var path = "res://assets/sounds/music/%s.%s" % [music_name, ext]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null

func _crossfadeMusic(new_stream: AudioStream, duration: float) -> void:
	# Swap players
	var temp = _music_player
	_music_player = _music_player_fade
	_music_player_fade = temp

	# Start new music at zero volume
	_music_player.stream = new_stream
	_music_player.volume_db = -80.0
	_music_player.play()

	# Crossfade
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_music_player, "volume_db", linear_to_db(music_volume * master_volume), duration)
	tween.tween_property(_music_player_fade, "volume_db", -80.0, duration)
	tween.chain().tween_callback(_music_player_fade.stop)

func _setMusicPaused(is_paused: bool) -> void:
	_music_player.stream_paused = is_paused
	_music_player_fade.stream_paused = is_paused

func _updateMusicVolume() -> void:
	if _music_player:
		_music_player.volume_db = linear_to_db(music_volume * master_volume)
