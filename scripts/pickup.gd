extends Node3D
## Coins, growth crystals, ember cores and the goal beacon.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var kind := "coin"
var hero: CharacterBody3D
var stage: Node3D
var rise := 0.0          # set when popping out of a box
var taken := false
var _t := 0.0
var _base := Vector3.ZERO

func _ready() -> void:
	add_child(MeshLib.prop(kind))
	_base = position

func _process(dt: float) -> void:
	_t += dt
	if rise > 0.0:
		var s := minf(rise, dt * 3.0)
		rise -= s
		_base.y += s
	if kind != "goal":
		rotation.y += dt * 2.5
		position = _base + Vector3(0, sin(_t * 3.0) * 0.06, 0)
	if taken or hero == null or hero.dead or hero.won or rise > 0.0:
		return
	var hp := hero.global_position + Vector3(0, hero.height() * 0.5, 0)
	var c := global_position
	if kind == "goal":
		if Vector2(hp.x - c.x, hp.z - c.z).length() < 0.8 and absf(hero.global_position.y - (c.y - 0.5)) < 1.6:
			hero.win()
		return
	if hp.distance_to(c) < 0.45 + hero.height() * 0.5:
		taken = true
		match kind:
			"coin":
				hero.add_coin()
			"grow":
				if hero.power < 1:
					hero.set_power(1)
				hero.sfx("coin")
			"ember":
				hero.set_power(2)
				hero.sfx("coin")
		queue_free()
