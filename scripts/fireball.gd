extends Node3D
## Hero shots. Ember melts ice and burns; frost freezes. A tap bounces along the ground, a charged shot flies straight.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var stage: Node3D
var vel := Vector3.ZERO
var enemies: Node3D
var kind := "ember"
var straight := false
var life := 2.5
var bounces := 4

func _ready() -> void:
	var col := Color(1.0, 0.55, 0.1) if kind == "ember" else Color(0.45, 0.9, 1.0)
	if kind == "star":
		col = Color(1.0, 0.92, 0.3)
	elif kind == "pellet" or kind == "blast":
		col = Color(1.0, 0.95, 0.45)
	var m := MeshLib._mi(MeshLib._ball(1.0), MeshLib._mat(col, 0.4, 2.0))
	m.scale = Vector3.ONE * (0.24 if straight else 0.16)
	if kind == "pellet":
		m.scale = Vector3(0.2, 0.1, 0.1)          # a quick little bolt
	elif kind == "blast":
		m.scale = Vector3.ONE * 0.42
	add_child(m)
	if straight:
		life = 1.6
	if kind == "pellet":
		life = 0.75
		look_at_from_position(position, position + vel, Vector3.UP)
		rotate_object_local(Vector3.UP, PI / 2)

var _age := 0.0

func _pop() -> void:
	stage.fx.emit("spark" if kind == "ember" else "melt", global_position)
	queue_free()

func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		queue_free()
		return
	if not straight:
		vel.y -= 26.0 * dt
	var np := global_position + vel * dt
	var c: Vector3i = stage.cell_of(np)
	_age += dt
	if stage.wet(c) and not kind in ["pellet", "blast"] and (kind == "ember" or _age > 0.12):       # energy shots go through water
		if kind != "frost" or stage.part_at(c) != "water":
			Sfx.play("sizzle")
		else:
			stage.set_cell(c, {"p": "ice", "r": 0})      # a frost shot freezes the water it hits
			Sfx.play("freeze")
		_pop()
		return
	if stage.solid_at(c):
		if stage.part_at(c) == "toggle":
			stage.flip()
			_pop()
			return
		if kind == "ember" and stage.melt(c):
			queue_free()
			return
		var old: Vector3i = stage.cell_of(global_position)
		if not straight and old.y > c.y and not stage.solid_at(Vector3i(c.x, old.y, c.z)):
			vel.y = 7.0
			np.y = c.y + 1.05
			bounces -= 1
			if bounces < 0:
				queue_free()
				return
		else:
			_pop()
			return
	global_position = np
	if enemies != null:
		for e in enemies.get_children():
			if e.has_method("hit_by") and e.shot_hits(np) and e.hit_by(kind):
				queue_free()
				return
