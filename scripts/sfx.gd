extends Node
## Every sound in the game goes through here: Sfx.play("stomp"). One background sound per theme.

const NAMES := ["jump", "twirl", "land", "pound", "hurt", "fail", "clear",
	"grow", "ember_get", "frost_get", "glide_get", "shield_get", "shield_end", "pickup",
	"shot", "charge", "ember_blast", "frost", "frost_blast", "freeze", "shatter", "sizzle",
	"coin", "break", "bump", "switch", "powblock", "boing", "spring", "burner", "door", "rift", "checkpoint", "cannon", "falling", "tick",
	"stomp", "kick", "clatter", "rebuild", "bite", "ghost",
	"bosshit", "bossdown", "quake", "dash", "stun",
	"ui_tap", "ui_place", "ui_erase", "ui_open", "ui_error", "ui_play", "ui_save", "ui_turn", "splash", "swim", "flap", "inhale", "slash", "pew", "big_blast", "bomb"]
var on := true
var counts := {}          # how many times each sound was asked for (used by the tests)
var _streams := {}
var _pool := []
var _next := 0
var _amb: AudioStreamPlayer
var _amb_name := ""
var _last := {}
# music: two players so the stage track and the boss track can fade into each other
const MUSIC_STYLES := ["bright", "dream", "robot", "off"]
const MUSIC_NAMES := {"bright": "Bright", "dream": "Dream", "robot": "Robot", "off": "Off"}
const MUSIC_VOL := -14.0
var music_style := ""       # what is playing now ("" = nothing)
var music_track := ""       # file name of the stage track playing, e.g. "bright_2"
var boss_on := false
var _mus: AudioStreamPlayer
var _boss: AudioStreamPlayer
var _turn := {}             # which of a style's two tracks is next

func _ready() -> void:
	for n in NAMES:
		var s = load("res://assets/sfx/%s.mp3" % n)
		if s != null:
			_streams[n] = s
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.volume_db = -22
	add_child(_amb)
	_mus = AudioStreamPlayer.new()
	add_child(_mus)
	_boss = AudioStreamPlayer.new()
	_boss.volume_db = -60
	add_child(_boss)

static func _song(n: String):
	var path := "res://assets/music/%s.mp3" % n
	if not ResourceLoader.exists(path):
		return null
	var s = load(path)
	if s != null:
		s.loop = true
	return s

## Starts a stage's music: each style has two tracks and they take turns. "off" or "" stops it.
func music(style: String) -> void:
	boss_on = false
	_boss.stop()
	_boss.volume_db = -60
	if style == "" or style == "off":
		music_style = ""
		music_track = ""
		_mus.stop()
		return
	var n := int(_turn.get(style, 0)) % 2 + 1
	_turn[style] = n
	music_style = style
	music_track = "%s_%d" % [style, n]
	var s = _song(music_track)
	if s == null:
		s = _song("%s_1" % style)
	_mus.stream = s
	_mus.volume_db = MUSIC_VOL
	if on and s != null:
		_mus.play()

## Near a boss the boss track takes over; when the boss is gone the stage track comes back.
func boss_music(v: bool) -> void:
	if v == boss_on or music_style == "":
		return
	boss_on = v
	if v:
		var s = _song("boss_%d" % (int(_turn.get("boss", 0)) % 2 + 1))
		_turn["boss"] = int(_turn.get("boss", 0)) + 1
		_boss.stream = s
		if on and s != null:
			_boss.play()

func _process(dt: float) -> void:
	if music_style == "":
		return
	# cross-fade over about a second
	var want_boss := MUSIC_VOL if boss_on else -60.0
	var want_mus := -60.0 if boss_on else MUSIC_VOL
	_boss.volume_db = move_toward(_boss.volume_db, want_boss, 50.0 * dt)
	_mus.volume_db = move_toward(_mus.volume_db, want_mus, 50.0 * dt)
	if not boss_on and _boss.playing and _boss.volume_db <= -59.0:
		_boss.stop()

func has(n: String) -> bool:
	return _streams.has(n)

func play(n: String, vol := -8.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -1000)) < 60:
		return          # the same sound twice in a blink is just noise
	_last[n] = now
	counts[n] = int(counts.get(n, 0)) + 1
	if not on or not _streams.has(n):
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[n]
	p.volume_db = vol
	p.play()

## Loops the background sound that goes with a theme.
func ambience(theme: String) -> void:
	if theme == _amb_name:
		return
	_amb_name = theme
	var s = load("res://assets/sfx/amb_%s.mp3" % theme)
	if s == null:
		_amb.stop()
		return
	s.loop = true
	_amb.stream = s
	if on:
		_amb.play()

func set_on(v: bool) -> void:
	on = v
	if not on:
		_amb.stop()
		_mus.stop()
		_boss.stop()
		for p in _pool:
			p.stop()
	else:
		if _amb.stream != null:
			_amb.play()
		if music_style != "" and _mus.stream != null:
			_mus.play()
