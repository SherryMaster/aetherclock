extends Node
## Autoload `Audio` — pooled SFX, crossfaded music, volumes bound to settings.
## Missing files are tolerated (the game stays fully playable even if an audio
## asset is absent), but the shipped build includes the full rendered set.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_NAMES: Array[String] = [
	"wind_1", "wind_2", "wind_3", "wind_4", "crit", "echo", "buy", "buy_big",
	"node", "node_max", "error", "refund", "respec", "ascend", "rewind",
	"comet_spawn", "comet_catch", "alignment_start", "alignment_end",
	"observation", "achievement", "click", "tab", "toggle", "offline",
	"unlock", "guide", "zenith",
]
const MUSIC_TRACKS: Array[String] = ["orrery", "ascend"]

var sfx: Dictionary = {}
var streams: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_current: String = ""
var music_active: AudioStreamPlayer
var music_idle: AudioStreamPlayer
var _fade_tween: Tween
var _last_played: Dictionary = {}
var _last_wind_index: int = 0
var enabled: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for name in SFX_NAMES:
		var path: String = SFX_DIR + name + ".wav"
		if not ResourceLoader.exists(path):
			path = SFX_DIR + name + ".ogg"
		if ResourceLoader.exists(path):
			sfx[name] = load(path)
	for track in MUSIC_TRACKS:
		var mpath: String = MUSIC_DIR + track + ".ogg"
		if ResourceLoader.exists(mpath):
			streams[track] = load(mpath)
	music_a = AudioStreamPlayer.new()
	music_b = AudioStreamPlayer.new()
	music_a.bus = "Master"
	music_b.bus = "Master"
	add_child(music_a)
	add_child(music_b)
	music_a.volume_db = -80.0
	music_b.volume_db = -80.0
	music_active = music_a
	music_idle = music_b
	for _i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		sfx_players.append(p)
	if has_node("/root/Game"):
		apply_volumes()
		Game.state_changed.connect(_on_state_changed)


func _on_state_changed() -> void:
	apply_volumes()


func apply_volumes() -> void:
	if has_node("/root/Game"):
		var mv: float = float(Game.settings.get("music_vol", 0.55))
		if music_active != null and music_active.playing:
			music_active.volume_db = _music_db(mv)
	# Individual SFX volumes are applied at play time using Game.settings.


func _music_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return linear_to_db(v) - 4.0


func play(name: String, volume_db: float = 0.0, pitch: float = 1.0, min_interval: float = 0.0) -> void:
	if not enabled or not sfx.has(name):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if min_interval > 0.0 and _last_played.has(name) and now - float(_last_played[name]) < min_interval:
		return
	_last_played[name] = now
	var sv: float = 0.75
	if has_node("/root/Game"):
		sv = float(Game.settings.get("sfx_vol", 0.75))
	if sv <= 0.001:
		return
	var player: AudioStreamPlayer = null
	for p in sfx_players:
		if not p.playing:
			player = p
			break
	if player == null:
		player = sfx_players[0]
	player.stream = sfx[name]
	player.volume_db = linear_to_db(sv) + volume_db
	player.pitch_scale = pitch
	player.play()


func play_wind(crit: bool = false, echo: bool = false) -> void:
	_last_wind_index = (_last_wind_index % 4) + 1
	play("wind_%d" % _last_wind_index, -3.0, randf_range(0.96, 1.05), 0.035)
	if crit:
		play("crit", -1.0, randf_range(0.98, 1.03))
	if echo:
		play("echo", -5.0, 1.0)


func play_music(track: String, fade: float = 1.6) -> void:
	if not enabled:
		return
	if track == music_current:
		return
	music_current = track
	if not streams.has(track):
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	# Swap players.
	var new_active: AudioStreamPlayer = music_idle
	var old_active: AudioStreamPlayer = music_active
	music_active = new_active
	music_idle = old_active
	var stream: AudioStream = streams[track]
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	new_active.stream = stream
	new_active.volume_db = -60.0
	new_active.play()
	var mv: float = 0.55
	if has_node("/root/Game"):
		mv = float(Game.settings.get("music_vol", 0.55))
	var target_db: float = _music_db(mv)
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(new_active, "volume_db", target_db, fade).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(old_active, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE)
	_fade_tween.chain().tween_callback(func() -> void: old_active.stop())


func stop_music(fade: float = 0.8) -> void:
	music_current = ""
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(music_active, "volume_db", -60.0, fade)
	_fade_tween.tween_callback(func() -> void: music_active.stop())
