extends Node3D
## Ember shot: bounces along the ground, melts ice and frozen coins, burns enemies.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var stage: Node3D
var vel := Vector3.ZERO
var enemies: Node3D
var life := 2.5
var bounces := 4

func _ready() -> void:
	var m := MeshLib._mi(MeshLib._ball(1.0), MeshLib._mat(Color(1.0, 0.55, 0.1), 0.4, 2.0))
	m.scale = Vector3.ONE * 0.16
	add_child(m)

func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		queue_free()
		return
	vel.y -= 26.0 * dt
	var np := global_position + vel * dt
	var c: Vector3i = stage.cell_of(np)
	if stage.solid_at(c):
		if stage.melt(c):
			queue_free()
			return
		var old: Vector3i = stage.cell_of(global_position)
		if old.y > c.y and not stage.solid_at(Vector3i(c.x, old.y, c.z)):
			vel.y = 7.0
			np.y = c.y + 1.05
			bounces -= 1
			if bounces < 0:
				queue_free()
				return
		else:
			stage.fx.emit("spark", global_position)
			queue_free()
			return
	global_position = np
	if enemies != null:
		for e in enemies.get_children():
			if e.has_method("burn") and e.alive and e.global_position.distance_to(np - Vector3(0, 0.4, 0)) < 0.7:
				e.burn()
				queue_free()
				return
