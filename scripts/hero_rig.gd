extends Node3D
## Poses the owner's Tripo-rigged hero (78-bone skeleton, facing +X) from baked animation clips.
## Same method as Rig.gd / ClipPlayer.gd in chronicle-clash-mg3d: clips store limb directions,
## so they fit this skeleton without retargeting. Clips used here are the CC0 "ual_" set.

const ClipPlayer = preload("res://scripts/clip_player.gd")
const MODEL := "res://assets/hero/hl_hova.glb"
const CLIPS := "res://assets/anim/clips.json"
const AIM_PAIRS := {
	"L_Upperarm": "L_Forearm", "L_Forearm": "L_Hand",
	"R_Upperarm": "R_Forearm", "R_Forearm": "R_Hand",
	"L_Thigh": "L_Calf", "L_Calf": "L_Foot",
	"R_Thigh": "R_Calf", "R_Calf": "R_Foot",
}
const ORDER := ["Hip", "Waist", "Spine01", "Spine02", "Head",
	"L_Upperarm", "L_Forearm", "R_Upperarm", "R_Forearm",
	"L_Thigh", "L_Calf", "R_Thigh", "R_Calf"]
const TURN_BONES := ["Hip", "Waist", "Spine01", "Spine02", "Head"]

var model: Node3D
var sk: Skeleton3D
var idx := {}
var rest_q := {}
var parent_q := {}
var rest_dir := {}
var cur := {}
var turn := {}
var clips: RefCounted
var hip_rest := 0.55
var size := 1.0
var _phase := 0.0
var _t := 0.0
var _air_t := 0.0
var _last := {}

static func available() -> bool:
	return ResourceLoader.exists(MODEL) and FileAccess.file_exists(CLIPS)

func setup() -> bool:
	var scn := load(MODEL) as PackedScene
	if scn == null:
		return false
	model = scn.instantiate()
	add_child(model)
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return false
	sk = found[0]
	for i in sk.get_bone_count():
		idx[sk.get_bone_name(i)] = i
	for b in ORDER:
		if not idx.has(b):
			return false
	for i in sk.get_bone_count():
		rest_q[i] = sk.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		var p := sk.get_bone_parent(i)
		parent_q[i] = sk.get_bone_global_rest(p).basis.orthonormalized().get_rotation_quaternion() if p >= 0 else Quaternion()
	for a: String in AIM_PAIRS:
		var d: Vector3 = sk.get_bone_global_rest(idx[AIM_PAIRS[a]]).origin - sk.get_bone_global_rest(idx[a]).origin
		rest_dir[a] = d.normalized()
		cur[a] = d.normalized()
	for t: String in TURN_BONES:
		turn[t] = Quaternion()
	hip_rest = sk.get_bone_global_rest(idx["Hip"]).origin.y
	clips = ClipPlayer.new()
	clips.load_file(CLIPS)
	return clips.has("ual_idle")

func set_size(h: float) -> void:
	size = h
	model.scale = Vector3.ONE * h

func _acc_of(acc: Dictionary, i: int) -> Quaternion:
	var j := i
	while j >= 0 and not acc.has(j):
		j = sk.get_bone_parent(j)
	return acc.get(j, Quaternion())

func apply(pose: Dictionary, dt: float, rate := 16.0) -> void:
	var k := 1.0 - exp(-rate * dt)
	for a: String in AIM_PAIRS:
		if pose.has(a):
			cur[a] = (cur[a] as Vector3).slerp(pose[a], k).normalized()
	for t: String in TURN_BONES:
		turn[t] = (turn[t] as Quaternion).slerp(pose.get(t, Quaternion()), k)
	var acc := {}
	for name: String in ORDER:
		var i: int = idx[name]
		var accp := _acc_of(acc, sk.get_bone_parent(i))
		var r: Quaternion
		if rest_dir.has(name):
			var want: Vector3 = accp.inverse() * (cur[name] as Vector3)
			r = Quaternion(rest_dir[name], want.normalized())
		else:
			r = turn[name]
		acc[i] = accp * r
		var pq: Quaternion = parent_q[i]
		sk.set_bone_pose_rotation(i, (pq.inverse() * r * pq * (rest_q[i] as Quaternion)).normalized())

## Picks the clip for what the hero is doing and poses the skeleton.
func tick(dt: float, speed: float, on_floor: bool, pounding: bool, state := "", state_t := 0.0) -> void:
	_t += dt
	var pose: Dictionary
	var lift := 0.0
	if pounding or state == "crouch":
		pose = clips.sample("ual_crouch_idle", _t)
	elif state == "swim":
		pose = clips.sample("ual_swim", _t)
	elif state == "long":
		pose = clips.sample("ual_slide", minf(state_t + 0.2, clips.length("ual_slide") - 0.05))
	elif state == "flip":
		pose = clips.sample("ual_flip_air", minf(state_t * 2.0, clips.length("ual_flip_air") - 0.05))
	elif not on_floor:
		_air_t += dt
		var air: Dictionary = clips.sample("ual_jump_air", _t)
		if _air_t < 0.18:
			pose = ClipPlayer.mix(clips.sample("ual_jump_start", 0.25 + _air_t), air, _air_t / 0.18)
		else:
			pose = air
	else:
		_air_t = 0.0
		if speed < 0.5:
			pose = clips.sample("ual_idle", _t)
			_phase = 0.0
		else:
			var walk_len: float = clips.length("ual_walk")
			var jog_len: float = clips.length("ual_jog")
			var k := clampf((speed - 2.2) / 2.0, 0.0, 1.0)
			# one shared stride phase, advanced by distance covered so the feet keep up with the ground
			var stride := lerpf(1.5, 3.4, k) * size
			_phase = fposmod(_phase + speed * dt / stride, 1.0)
			pose = ClipPlayer.mix(clips.sample("ual_walk", _phase * walk_len), clips.sample("ual_jog", _phase * jog_len), k)
		lift = float(pose.get("lift", 0.0))
	apply(pose, dt)
	model.position.y = lerpf(model.position.y, lift * hip_rest * size, 1.0 - exp(-20.0 * dt))
