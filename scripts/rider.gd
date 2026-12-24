extends "res://scripts/cart.gd"
## Carries a part along the rail it was placed on: an enemy, a pick-up, or a block (which becomes a moving platform).

var mode := "enemy"           # "enemy", "pickup" or "block"
var target: Node3D
var block := ""
var hero: CharacterBody3D
var off := Vector3.ZERO
var pos := Vector3.ZERO      # where it is now (a platform's own position reads a frame late)
# an enemy treats its carrier like the enemy under it in a stack, so it needs these
var alive := true
var shell := ""
var turn := 0

func tall() -> float:
	return 0.0

func _ready() -> void:
	_measure()
	if mode == "block":
		sync_to_physics = true
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3.ONE
		cs.shape = b
		add_child(cs)
		add_child(MeshLib._mi(MeshLib.block_mesh(block), null))

func _physics_process(_dt: float) -> void:
	var p := point_at(main.play_t) + off
	global_position = p
	pos = p
	if mode == "pickup":
		if is_instance_valid(target):
			target._base = p
			target.position = p
		else:
			queue_free()
	elif mode == "enemy":
		if not is_instance_valid(target) or not target.alive:
			queue_free()
	elif block == "spikes" and hero != null and not hero.dead and hero.twirling <= 0.0:
		var rel := hero.global_position - p
		if absf(rel.x) < 0.8 and absf(rel.z) < 0.8 and rel.y > 0.3 and rel.y < 0.8:
			hero.hurt(p)
