extends Node3D
## Cannon ball: flies straight, hurts on touch, pops when stomped or when it hits a wall.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var stage: Node3D
var hero: CharacterBody3D
var vel := Vector3.ZERO
var life := 7.0
var alive := true
var vy := 0.0

func _ready() -> void:
	var m := MeshLib._mi(MeshLib._ball(1.0), MeshLib._mat(Color(0.12, 0.12, 0.15), 0.35, 0.0, 0.6))
	m.scale = Vector3.ONE * 0.3
	add_child(m)
	var eye := MeshLib._mi(MeshLib._ball(1.0), MeshLib._mat(Color(1.0, 0.3, 0.2), 0.3, 1.5))
	eye.scale = Vector3.ONE * 0.09
	eye.position = vel.normalized() * 0.26
	add_child(eye)

func squash() -> void:
	pop()

func pop() -> void:
	if not alive:
		return
	alive = false
	stage.fx.emit("pound", global_position)
	queue_free()

func _physics_process(dt: float) -> void:
	life -= dt
	var np := global_position + vel * dt
	if life <= 0.0 or stage.solid_at(stage.cell_of(np)):
		pop()
		return
	global_position = np
	if hero == null or hero.dead or hero.won or hero.stomp_grace > 0.0:
		return
	var hp := hero.global_position
	var flat := Vector2(hp.x - np.x, hp.z - np.z).length()
	var dy := hp.y - np.y
	if flat < 0.62 and dy < 0.45 and dy > -hero.height() - 0.2:
		if hero.velocity.y < -0.5 and dy > 0.0:
			hero.bounce()
			pop()
		else:
			hero.hurt(np)
			pop()
