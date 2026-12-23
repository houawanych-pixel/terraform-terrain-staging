extends Node3D
## Grub (stomp it) and Bramble (spiked: only a twirl lands on it safely).

const MeshLib = preload("res://scripts/mesh_lib.gd")
const DIRS := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
var kind := "grub"
var stage: Node3D
var hero: CharacterBody3D
var turn := 0
var vy := 0.0
var alive := true
var _vis: Node3D
signal defeated(kind: String, pos: Vector3)

func _ready() -> void:
	_vis = MeshLib.prop(kind)
	_vis.position.y = 0.5
	add_child(_vis)

func _physics_process(dt: float) -> void:
	if not alive:
		return
	var p := global_position
	var floor_y: float = stage.floor_below(p + Vector3(0, 0.3, 0))
	if p.y > floor_y + 0.02:
		vy -= 28.0 * dt
		p.y = maxf(floor_y, p.y + vy * dt)
	else:
		vy = 0.0
		p.y = floor_y
		var d: Vector3 = DIRS[turn]
		var ahead := p + d * 0.5
		var wall: bool = stage.solid_at(stage.cell_of(ahead + Vector3(0, 0.4, 0)))
		var gap: bool = not stage.solid_at(stage.cell_of(ahead + Vector3(0, -0.4, 0)))
		var edge: bool = not stage.in_bounds(stage.cell_of(ahead))
		if wall or gap or edge:
			turn = (turn + 2) % 4
		else:
			p += d * (1.4 if kind == "grub" else 1.0) * dt
	global_position = p
	_vis.rotation.y = lerp_angle(_vis.rotation.y, -turn * PI / 2, minf(1.0, 10.0 * dt))
	if kind == "bramble":
		_vis.rotation.z -= dt * 2.0
	if p.y < -8.0:
		queue_free()
		return
	_touch_hero()

func _touch_hero() -> void:
	if hero == null or hero.dead or hero.won or hero.stomp_grace > 0.0:
		return
	var hp := hero.global_position
	var flat := Vector2(hp.x - global_position.x, hp.z - global_position.z).length()
	var reach := 0.72 if hero.power == 0 else 0.8
	if flat > reach:
		return
	var dy := hp.y - global_position.y
	if dy > 0.95 or dy < -hero.height():
		return
	var from_above: bool = hero.velocity.y < -0.5 and dy > 0.3
	if from_above:
		if kind == "grub":
			hero.bounce()
			squash()
		elif hero.twirling > 0.0 and not hero.pounding:
			hero.bounce(true)
			hero.float_t = 0.6
			stage.fx.emit("spark", global_position + Vector3(0, 0.7, 0))
		else:
			hero.hurt(global_position)
	else:
		hero.hurt(global_position)

func squash() -> void:
	if not alive:
		return
	alive = false
	defeated.emit(kind, global_position)
	var tw := create_tween()
	tw.tween_property(_vis, "scale", Vector3(1.4, 0.1, 1.4), 0.12)
	tw.tween_interval(0.25)
	tw.tween_callback(queue_free)

func burn() -> void:
	if not alive:
		return
	alive = false
	defeated.emit(kind, global_position)
	stage.fx.emit("melt", global_position + Vector3(0, 0.4, 0))
	queue_free()
