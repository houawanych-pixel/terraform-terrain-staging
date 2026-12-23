extends Node3D
## Icicle: hangs still, shakes when the hero walks under it, then falls. Hurts on touch, breaks on the ground.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var stage: Node3D
var hero: CharacterBody3D
var state := "hang"
var vy := 0.0
var _t := 0.0
var _vis: Node3D

func _ready() -> void:
	_vis = MeshLib.prop("icicle")
	add_child(_vis)

func _physics_process(dt: float) -> void:
	if hero == null or hero.dead or hero.won:
		return
	var hp := hero.global_position
	var flat := Vector2(hp.x - global_position.x, hp.z - global_position.z).length()
	var dy := global_position.y - hp.y
	match state:
		"hang":
			if flat < 0.9 and dy > 0.0 and dy < 9.0:
				state = "shake"
				_t = 0.35
		"shake":
			_t -= dt
			_vis.position.x = sin(_t * 70.0) * 0.05
			if _t <= 0.0:
				_vis.position.x = 0.0
				state = "fall"
		"fall":
			vy -= 30.0 * dt
			global_position.y += vy * dt
			if stage.walkable(stage.cell_of(global_position + Vector3(0, -0.45, 0))) or global_position.y < -8.0:
				stage.fx.emit("shatter", global_position)
				queue_free()
				return
	if flat < 0.55 and dy > -0.4 and dy < hero.height() + 0.45:
		hero.hurt(global_position)
		if state == "fall":
			stage.fx.emit("shatter", global_position)
			queue_free()
