extends Node3D
## Nova's bomb: sits a moment, then bursts. Knocks out enemies close by, breaks bricks, and pops a hero in ball form into the air.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var stage: Node3D
var enemies: Node3D
var hero: CharacterBody3D
var fuse := 0.7
var _m: Node3D

func _ready() -> void:
	_m = MeshLib.prop("bomb")
	add_child(_m)

func _physics_process(dt: float) -> void:
	fuse -= dt
	_m.scale = Vector3.ONE * (1.0 + 0.25 * sin(fuse * 30.0))
	if fuse > 0.0:
		return
	var p := global_position
	Sfx.play("ember_blast", -6.0)
	stage.fx.emit("pound", p)
	stage.fx.emit("spark", p + Vector3(0, 0.3, 0))
	if enemies != null:
		for e in enemies.get_children():
			if e.has_method("hit_by") and e.alive and e.global_position.distance_to(p) < 2.0 + (1.5 if e.get("kind") == "boss" else 0.0):
				e.hit_by("blast")
	var c: Vector3i = stage.cell_of(p)
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var c2: Vector3i = c + Vector3i(dx, dy, dz)
				if stage.part_at(c2) == "brick":
					stage.break_block(c2)
	if hero != null and not hero.dead and hero.global_position.distance_to(p) < 1.3:
		hero.velocity.y = 10.0          # bomb jump
		hero.bomb_pop = true
	queue_free()
