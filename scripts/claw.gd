extends Node3D
## Swinging claw: hangs on a chain and swings. It grabs the hero when he touches it; Jump lets go and flings him.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const LEN := 3.0
const SWING := 0.95
const SPEED := 1.9
var main: Node3D
var hero: CharacterBody3D
var axis := Vector3.RIGHT
var holding := false
var cool := 0.0
var _tip_prev := Vector3.ZERO
var tip_vel := Vector3.ZERO
var _arm: Node3D

func _ready() -> void:
	_arm = MeshLib.prop("claw_arm")
	add_child(_arm)
	_tip_prev = tip()

func angle() -> float:
	return SWING * sin(main.play_t * SPEED)

func tip() -> Vector3:
	var a := angle()
	return global_position + axis * sin(a) * LEN + Vector3.DOWN * cos(a) * LEN

func _physics_process(dt: float) -> void:
	cool = maxf(0.0, cool - dt)
	var t := tip()
	tip_vel = (t - _tip_prev) / maxf(dt, 0.0001)
	_tip_prev = t
	_arm.global_transform = Transform3D(Basis(Vector3.UP, atan2(-axis.z, axis.x)) * Basis(Vector3.BACK, angle()), global_position)
	if hero == null or hero.dead or hero.won:
		holding = false
		return
	if holding:
		hero.global_position = t + Vector3(0, -hero.height() - 0.15, 0)
		hero.velocity = Vector3.ZERO
		if Ctl.take("jump") or hero.holder != self:
			holding = false
			cool = 0.8
			if hero.holder == self:
				hero.holder = null
				hero.velocity = tip_vel * 1.25 + Vector3(0, 7.0, 0)
				hero.twirl_air_ready = true
				hero.jump_cut_off()
				hero.sfx("twirl")
	elif cool <= 0.0 and hero.holder == null:
		var grab := hero.global_position + Vector3(0, hero.height() * 0.8, 0)
		if grab.distance_to(t) < 0.85:
			holding = true
			hero.holder = self
			hero.pounding = false
			Ctl.take("jump")
			hero.sfx("switch")
