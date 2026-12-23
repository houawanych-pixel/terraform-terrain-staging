extends Node3D
## Mech bosses. One mech body, five boss types, each with its own attack:
## stalker walks at you, charger dashes, jumper leaps and shakes the ground, gunner shoots, flyer hovers and swoops.
## All of them take three stomps on the head (or six ember shots). Frost slows them.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const SIGHT := 11.0
const TYPES := {
	"stalker": {"name": "Stalker mech", "scale": 1.0, "tint": Color(1, 1, 1)},
	"charger": {"name": "Charger mech", "scale": 1.0, "tint": Color(1.0, 0.45, 0.4)},
	"jumper": {"name": "Jumper mech", "scale": 0.85, "tint": Color(0.5, 1.0, 0.55)},
	"gunner": {"name": "Gunner mech", "scale": 0.9, "tint": Color(1.0, 0.8, 0.35)},
	"flyer": {"name": "Flyer mech", "scale": 0.8, "tint": Color(0.55, 0.75, 1.0)},
}
var kind := "boss"
var variant := "stalker"
var stage: Node3D
var hero: CharacterBody3D
var turn := 0
var vy := 0.0
var alive := true
var hp := 3.0
var inv := 0.0
var slow_t := 0.0
var frozen_t := 0.0
var down_t := 0.0
var big := true
var shell := ""
var state := "idle"
var state_t := 1.0
var sc := 1.0
var home := Vector3.ZERO
var _dash := Vector3.ZERO
var _air := Vector3.ZERO
var _vis: Node3D
var _anim: AnimationPlayer
var _face := 0.0
signal defeated(kind: String, pos: Vector3)

func _ready() -> void:
	if not TYPES.has(variant):
		variant = "stalker"
	sc = float(TYPES[variant]["scale"])
	_vis = MeshLib.prop("boss", variant)
	_vis.position.y = 0.5
	add_child(_vis)
	_anim = _find_anim(_vis)
	_face = -turn * PI / 2 + PI / 2
	if variant == "flyer":
		state_t = 3.5

func title() -> String:
	return TYPES[variant]["name"]

func tall() -> float:
	return 3.2 * sc

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r != null:
			return r
	return null

func _play(clip: String, speed := 1.0) -> void:
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		if String(n).to_lower() == clip:
			if _anim.current_animation != n:
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				_anim.play(n, 0.2)
			_anim.speed_scale = speed
			return

func _blocked(p: Vector3, d: Vector3, need_floor := true) -> bool:
	var ahead := p + d * 1.0
	if not stage.in_bounds(stage.cell_of(ahead)):
		return true
	if stage.solid_at(stage.cell_of(ahead + Vector3(0, 0.5, 0))) or stage.solid_at(stage.cell_of(ahead + Vector3(0, 1.5, 0))):
		return true
	return need_floor and not stage.walkable(stage.cell_of(ahead + Vector3(0, -0.4, 0)))

func _physics_process(dt: float) -> void:
	if not alive:
		return
	inv = maxf(0.0, inv - dt)
	slow_t = maxf(0.0, slow_t - dt)
	_vis.visible = inv <= 0.0 or fmod(inv, 0.16) > 0.08
	var k := 0.4 if slow_t > 0.0 else 1.0          # frost slows everything it does
	var p := global_position
	var floor_y: float = stage.floor_below(p + Vector3(0, 0.3, 0))
	var grounded := p.y <= floor_y + 0.02
	var moving := false
	var seen := false
	var to := Vector3.ZERO
	if hero != null and not hero.dead and not hero.won:
		to = hero.global_position - p
		to.y = 0
		seen = to.length() < SIGHT
	var d := to.normalized() if to.length() > 0.05 else Vector3.RIGHT
	if variant != "flyer":
		if not grounded:
			vy -= 28.0 * dt
			p.y = maxf(floor_y, p.y + vy * dt)
			if p.y <= floor_y + 0.001 and variant == "jumper" and state == "leap":
				_land(p)
		else:
			vy = 0.0
			p.y = floor_y
	state_t -= dt * k
	match variant:
		"stalker":
			if grounded and seen and to.length() > 0.6:
				_turn_to(d, 4.0 * dt)
				if not _blocked(p, d):
					p += d * 1.7 * k * dt
					moving = true
		"charger":
			match state:
				"idle":
					if seen:
						state = "aim"
						state_t = 1.0
				"aim":
					_turn_to(d, 6.0 * dt)
					if state_t <= 0.0:
						state = "dash"
						state_t = 1.6
						Sfx.play("dash", -6.0)
						_dash = d
				"dash":
					moving = true
					if _blocked(p, _dash, false):
						state = "stun"
						state_t = 1.8
						Sfx.play("stun", -6.0)
						stage.fx.emit("pound", p + _dash + Vector3(0, 1, 0))
					elif not stage.walkable(stage.cell_of(p + _dash * 1.0 + Vector3(0, -0.4, 0))) or state_t <= 0.0:
						state = "rest"
						state_t = 0.7
					else:
						p += _dash * 8.0 * k * dt
				"stun", "rest":
					if state_t <= 0.0:
						state = "idle"
		"jumper":
			if state == "leap":
				if not _blocked(p, _air.normalized() if _air.length() > 0.1 else d, false):
					p += _air * dt
				moving = true
			elif grounded and seen:
				_turn_to(d, 5.0 * dt)
				if state_t <= 0.0:
					state = "leap"
					vy = 13.0
					p.y += 0.05
					_air = (to / 0.93).limit_length(7.0) * k
		"gunner":
			if grounded and seen:
				_turn_to(d, 5.0 * dt)
				if to.length() < 4.0 and not _blocked(p, -d):
					p -= d * 1.4 * k * dt
					moving = true
				if state_t <= 0.0:
					state_t = 2.2
					var b = preload("res://scripts/ball.gd").new()
					b.stage = stage
					b.hero = hero
					b.vel = d * 5.0
					get_parent().get_parent().add_child(b)
					b.global_position = p + d * 1.1 + Vector3(0, 0.6, 0)
					Sfx.play("cannon", -8.0)
		"flyer":
			vy = 0.0
			if seen:
				_turn_to(d, 4.0 * dt)
				if to.length() > 0.5 and not _blocked(p, d, false):
					p += d * 2.2 * k * dt
			if state == "swoop":
				if state_t <= 0.0:
					state = "idle"
					state_t = 3.5
			elif seen and state_t <= 0.0:
				state = "swoop"
				state_t = 2.0
			var want_y: float = floor_y + (0.15 if state == "swoop" else 3.0)
			if floor_y < -50.0:
				want_y = home.y + 3.0
			p.y = move_toward(p.y, want_y, 5.0 * dt)
			moving = true
	global_position = p
	_vis.rotation.y = _face - PI / 2
	if state == "stun":
		_vis.rotation.z = sin(state_t * 20.0) * 0.06
	else:
		_vis.rotation.z = 0.0
	_play("walk" if moving else "idle", (2.2 if state == "dash" else 1.0) * k)
	if p.y < -8.0:
		queue_free()
		return
	_touch_hero()

func _turn_to(d: Vector3, amount: float) -> void:
	_face = lerp_angle(_face, atan2(d.x, d.z), minf(1.0, amount))

## The jumper lands: anyone standing on the ground close by is shaken.
func _land(p: Vector3) -> void:
	state = "idle"
	state_t = 2.0
	_air = Vector3.ZERO
	Sfx.play("quake", -5.0)
	stage.fx.emit("pound", p)
	stage.fx.emit("pound", p + Vector3(1.2, 0, 0))
	stage.fx.emit("pound", p + Vector3(-1.2, 0, 0))
	if hero != null and hero.is_on_floor() and absf(hero.global_position.y - p.y) < 0.6:
		if Vector2(hero.global_position.x - p.x, hero.global_position.z - p.z).length() < 3.2:
			hero.hurt(p)

func _touch_hero() -> void:
	if hero == null or hero.dead or hero.won or hero.stomp_grace > 0.0:
		return
	var hpz := hero.global_position
	var flat := Vector2(hpz.x - global_position.x, hpz.z - global_position.z).length()
	var dy := hpz.y - global_position.y
	if flat > 1.05 * sc + 0.1 or dy > 3.3 * sc or dy < -hero.height():
		return
	if hero.shield_t > 0.0:
		damage(1.0)
		return
	if hero.velocity.y < -0.5 and dy > 2.2 * sc:
		hero.bounce(true)
		damage(1.0)
	elif inv <= 0.0:
		hero.hurt(global_position)

func shot_hits(p: Vector3) -> bool:
	var flat := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	return alive and flat < 1.0 * sc and p.y > global_position.y and p.y < global_position.y + 3.2 * sc

func hit_by(shot: String) -> bool:
	if not alive:
		return false
	if shot == "frost":
		slow_t = 3.0
	elif inv <= 0.0:
		damage(0.5, 0.25)
	return true

func squash() -> void:
	damage(1.0)

func damage(n: float, flash := 1.0) -> void:
	if not alive or inv > 0.0:
		return
	hp -= n
	inv = flash
	Sfx.play("bosshit" if hp > 0.001 else "bossdown", -5.0)
	stage.fx.emit("spark", global_position + Vector3(0, 2.6 * sc, 0))
	if hp <= 0.001:
		alive = false
		defeated.emit(kind, global_position)
		for i in 4:
			stage.fx.emit("power", global_position + Vector3(0, 0.6 + i * 0.7, 0))
		queue_free()
