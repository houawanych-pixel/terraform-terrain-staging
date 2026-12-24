extends AnimatableBody3D
## Rail cart: a platform that rides along the rail pieces next to it, to the end and back (or round and round on a loop).

const MeshLib = preload("res://scripts/mesh_lib.gd")
const SPEED := 2.5
var main: Node3D
var path: Array = []          # world points, cart start first
var loop := false
var total := 0.0
var d0 := 0.0               # how far along the rail it starts

func _ready() -> void:
	sync_to_physics = true
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 0.3, 1.0)
	cs.shape = b
	cs.position.y = 0.35
	add_child(cs)
	add_child(MeshLib.prop("railcart"))
	_measure()

func _measure() -> void:
	total = 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	if loop and path.size() > 1:
		total += path[-1].distance_to(path[0])

func point_at(t: float) -> Vector3:
	if path.size() < 2 or total <= 0.0:
		return path[0] if not path.is_empty() else global_position
	var d := t * SPEED + d0
	if loop:
		d = fposmod(d, total)
	else:
		d = fposmod(d, total * 2.0)
		if d > total:
			d = total * 2.0 - d
	var n := path.size()
	for i in (n if loop else n - 1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[(i + 1) % n]
		var seg := a.distance_to(b)
		if d <= seg:
			return a.lerp(b, d / seg)
		d -= seg
	return path[-1]

func _physics_process(_dt: float) -> void:
	global_position = point_at(main.play_t)
