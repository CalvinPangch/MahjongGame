extends Node
## Autoload. Pooled one-shots with slight pitch variation, and looping table music.

const NAMES: Array[String] = ["discard_0", "discard_1", "discard_2", "tile_0", "tile_1", "tile_2", "select", "draw", "shuffle", "wall", "dice", "meld", "kong", "button", "win", "lose", "your_turn"]
const TUNED: Array[String] = ["win", "lose", "your_turn"]
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load("res://assets/audio/table_music.ogg")
	s.loop = true
	_music.stream = s
	add_child(_music)
	SettingsManager.changed.connect(_levels)
	_levels()


func play(n: String) -> void:
	if SettingsManager.sfx <= 0.01:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[n]
	p.volume_db = linear_to_db(SettingsManager.sfx)
	p.pitch_scale = 1.0 if n in TUNED else randf_range(0.96, 1.04)
	p.play()


func _levels() -> void:
	_music.volume_db = linear_to_db(maxf(0.0001, SettingsManager.music * 0.5))
	if SettingsManager.music > 0.01 and not _music.playing:
		_music.play()
	elif SettingsManager.music <= 0.01:
		_music.stop()


func set_paused(p: bool) -> void:
	_music.stream_paused = p
