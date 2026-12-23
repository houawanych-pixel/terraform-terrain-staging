extends AnimatableBody3D
## Moving lift: a slab that glides 4 blocks out and back, sideways or up and down. The hero rides it.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const TRAVEL := 4.0
const PERIOD := 6.0
var main: Node3D
var home := Vector3.ZERO
var dir := Vector3.RIGHT

func _ready() -> void:
	sync_to_physics = true
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 0.3, 1.0)
	cs.shape = b
	cs.position.y = 0.35
	add_child(cs)
	add_child(MeshLib.prop("lift"))

func offset_at(t: float) -> Vector3:
	var k := fposmod(t, PERIOD) / PERIOD            # 0..1
	var tri := 1.0 - absf(k * 2.0 - 1.0)             # out and back
	return dir * TRAVEL * smoothstep(0.0, 1.0, tri)

func _physics_process(_dt: float) -> void:
	global_position = home + offset_at(main.play_t)
