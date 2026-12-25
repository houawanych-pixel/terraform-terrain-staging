extends AnimatableBody3D
## Seesaw: a five-block plank on a pivot. It tips toward whichever side the hero stands on and levels out again.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const MAX_TILT := 0.21        # the low end just reaches the floor
var hero: CharacterBody3D
var axis := Vector3.RIGHT      # the way the plank runs
var home := Vector3.ZERO
var tilt := 0.0                # positive: the +axis end is down

func _ready() -> void:
	sync_to_physics = true
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(5.0, 0.2, 1.0)
	cs.shape = b
	cs.position.y = -0.1         # the plank sits half a block above the floor it stands on
	add_child(cs)
	add_child(MeshLib.prop("seesaw_plank"))

func _physics_process(dt: float) -> void:
	var want := 0.0
	if hero != null and not hero.dead and hero.is_on_floor():
		var rel := hero.global_position - home
		var along := rel.dot(axis)
		var side := rel.dot(Vector3.UP.cross(axis))
		if absf(along) < 2.7 and absf(side) < 0.75 and rel.y > -1.8 and rel.y < 1.6:
			want = clampf(along / 2.0, -1.0, 1.0) * MAX_TILT
	tilt = move_toward(tilt, want, dt * (1.1 if want != 0.0 else 0.7))
	# the plank runs along local X; turning about the side axis drops the +X end for a positive tilt
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-axis.z, axis.x)) * Basis(Vector3.BACK, -tilt), home)
