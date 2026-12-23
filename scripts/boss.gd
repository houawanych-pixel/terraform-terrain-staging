extends Node3D
## Mech boss: stalks the hero, takes three stomps on the head (or six ember shots). Frost slows it.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const SIGHT := 9.0
var kind := "boss"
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
var _vis: Node3D
var _anim: AnimationPlayer
var _face := 0.0
signal defeated(kind: String, pos: Vector3)

func _ready() -> void:
	_vis = MeshLib.prop("boss")
	_vis.position.y = 0.5
	add_child(_vis)
	_anim = _find_anim(_vis)
	_face = -turn * PI / 2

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

func _physics_process(dt: float) -> void:
	if not alive:
		return
	inv = maxf(0.0, inv - dt)
	slow_t = maxf(0.0, slow_t - dt)
	_vis.visible = inv <= 0.0 or fmod(inv, 0.16) > 0.08
	var p := global_position
	var floor_y: float = stage.floor_below(p + Vector3(0, 0.3, 0))
	var moving := false
	if p.y > floor_y + 0.02:
		vy -= 28.0 * dt
		p.y = maxf(floor_y, p.y + vy * dt)
	else:
		vy = 0.0
		p.y = floor_y
		if hero != null and not hero.dead and not hero.won:
			var to := hero.global_position - p
			to.y = 0
			if to.length() < SIGHT and to.length() > 0.6:
				var d := to.normalized()
				_face = lerp_angle(_face, atan2(d.x, d.z), minf(1.0, 4.0 * dt))
				var ahead := p + d * 1.0
				var wall: bool = stage.solid_at(stage.cell_of(ahead + Vector3(0, 0.5, 0))) or stage.solid_at(stage.cell_of(ahead + Vector3(0, 1.5, 0)))
				var gap: bool = not stage.solid_at(stage.cell_of(ahead + Vector3(0, -0.4, 0)))
				if not wall and not gap:
					p += d * (0.6 if slow_t > 0.0 else 1.7) * dt
					moving = true
	global_position = p
	_vis.rotation.y = _face
	_play("walk" if moving else "idle", 0.4 if slow_t > 0.0 else 1.0)
	if p.y < -8.0:
		queue_free()
		return
	_touch_hero()

func _touch_hero() -> void:
	if hero == null or hero.dead or hero.won or hero.stomp_grace > 0.0:
		return
	var hpz := hero.global_position
	var flat := Vector2(hpz.x - global_position.x, hpz.z - global_position.z).length()
	var dy := hpz.y - global_position.y
	if flat > 1.05 or dy > 3.3 or dy < -hero.height():
		return
	if hero.velocity.y < -0.5 and dy > 2.2:
		hero.bounce(true)
		damage(1.0)
	elif inv <= 0.0:
		hero.hurt(global_position)

func shot_hits(p: Vector3) -> bool:
	var flat := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	return alive and flat < 1.0 and p.y > global_position.y and p.y < global_position.y + 3.2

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
	stage.fx.emit("spark", global_position + Vector3(0, 2.6, 0))
	if hp <= 0.001:
		alive = false
		defeated.emit(kind, global_position)
		for i in 4:
			stage.fx.emit("power", global_position + Vector3(0, 0.6 + i * 0.7, 0))
		queue_free()
