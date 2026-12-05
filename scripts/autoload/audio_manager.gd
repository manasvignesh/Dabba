extends Node
## Centralized audio manager with pooled SFX players and browser-safe music playback.

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _unlocked := false
var _music_started := false

const SFX_PATHS := {
	"pickup": "res://assets/audio/clink_pickup.wav",
	"stack": "res://assets/audio/stack_add.wav",
	"throw": "res://assets/audio/throw_whoosh.wav",
	"catch": "res://assets/audio/catch_chime.wav",
	"deliver": "res://assets/audio/deliver_success.wav",
	"chain": "res://assets/audio/chain_bonus.wav",
	"topple": "res://assets/audio/topple_crash.wav",
	"step": "res://assets/audio/footstep.wav",
	"jump": "res://assets/audio/jump.wav",
	"click": "res://assets/audio/ui_click.wav",
	"tick": "res://assets/audio/countdown_tick.wav",
	"whistle": "res://assets/audio/whistle_end.wav",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.autoplay = false
	var stream: AudioStream = load("res://assets/audio/dabba_theme.ogg")
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_music_player.stream = stream
	_music_player.volume_db = -4.0
	add_child(_music_player)

	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)

	for k in SFX_PATHS.keys():
		var path: String = SFX_PATHS[k]
		if ResourceLoader.exists(path):
			_sfx_cache[k] = load(path)

	_deferred_start_music()

func _deferred_start_music() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _music_player.stream != null and not _music_player.playing:
		_music_player.play()
		_music_started = true

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed() and not _unlocked:
			_unlocked = true
			if _music_player.stream != null and not _music_player.playing:
				_music_player.play()

func play_sfx(key: String, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	if not _sfx_cache.has(key):
		return
	var stream: AudioStream = _sfx_cache[key]
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch_scale
			p.volume_db = volume_db
			p.play()
			return
	# Fallback to first player if all busy
	var fp := _sfx_players[0]
	fp.stream = stream
	fp.pitch_scale = pitch_scale
	fp.volume_db = volume_db
	fp.play()
