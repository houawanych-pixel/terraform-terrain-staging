extends Node
## Every sound in the game goes through here: Sfx.play("stomp"). One background sound per theme.

const NAMES := ["jump", "twirl", "land", "pound", "hurt", "fail", "clear",
	"grow", "ember_get", "frost_get", "glide_get", "shield_get", "shield_end", "pickup",
	"shot", "charge", "ember_blast", "frost", "frost_blast", "freeze", "shatter", "sizzle",
	"coin", "break", "bump", "switch", "powblock", "boing", "spring", "burner", "door", "rift", "checkpoint", "cannon", "falling", "tick",
	"stomp", "kick", "clatter", "rebuild", "bite", "ghost",
	"bosshit", "bossdown", "quake", "dash", "stun",
	"ui_tap", "ui_place", "ui_erase", "ui_open", "ui_error", "ui_play", "ui_save", "ui_turn", "splash", "swim"]
var on := true
var counts := {}          # how many times each sound was asked for (used by the tests)
var _streams := {}
var _pool := []
var _next := 0
var _amb: AudioStreamPlayer
var _amb_name := ""
var _last := {}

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
		for p in _pool:
			p.stop()
	elif _amb.stream != null:
		_amb.play()
