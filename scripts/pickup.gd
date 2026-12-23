extends Node3D
## Coins, growth crystals, ember cores and the goal beacon.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var kind := "coin"
var variant := ""
var main: Node3D
var armed := true          # rift gates re-arm once the hero steps away
var from_cell = null       # set on coins that are really bricks during a power switch
var pressed := false
var hero: CharacterBody3D
var stage: Node3D
var rise := 0.0          # set when popping out of a box
var taken := false
var _t := 0.0
var _spring_t := 0.0
var _base := Vector3.ZERO

## Raises the flag (and lowers it again when another checkpoint takes over).
func set_flag(up: bool) -> void:
	var f: MeshInstance3D = get_child(0).get_node("Flag")
	f.position.y = 0.82 if up else 0.0
	f.material_override = MeshLib._mat(Color(0.2, 0.9, 0.4) if up else Color(0.45, 0.47, 0.55), 0.6, 0.6 if up else 0.0)
	pressed = up

func _ready() -> void:
	add_child(MeshLib.prop(kind, variant))
	_base = position

func _process(dt: float) -> void:
	_t += dt
	if rise > 0.0:
		var s := minf(rise, dt * 3.0)
		rise -= s
		_base.y += s
	if kind == "rift":
		get_child(0).get_node("Spin").rotation.z += dt * 1.5
	elif kind in ["pswitch", "spring", "checkpoint"]:
		if kind == "spring" and _spring_t > 0.0:
			_spring_t -= dt
			get_child(0).get_node("Coil").scale.y = 1.0 + sin(_spring_t * 22.0) * _spring_t * 1.6
	elif kind != "goal":
		rotation.y += dt * 2.5
		position = _base + Vector3(0, sin(_t * 3.0) * 0.06, 0)
	if taken or hero == null or hero.dead or hero.won or rise > 0.0:
		return
	var hp := hero.global_position + Vector3(0, hero.height() * 0.5, 0)
	var c := global_position
	if kind == "goal":
		if Vector2(hp.x - c.x, hp.z - c.z).length() < 0.8 and absf(hero.global_position.y - (c.y - 0.5)) < 1.6:
			if main.need_left() == 0:
				hero.win()
			else:
				main.say_need()
		return
	if kind == "rift":
		var flat := Vector2(hero.global_position.x - c.x, hero.global_position.z - c.z).length()
		var near: bool = flat < 0.55 and absf(hero.global_position.y - (c.y - 0.5)) < 1.2
		if not near and flat > 1.0:
			armed = true
		if near and armed and hero.rift_cd <= 0.0:
			var other: Node3D = main.rift_partner(self)
			if other != null:
				armed = false
				other.armed = false
				hero.rift_cd = 0.4
				stage.fx.emit("rift", c)
				hero.global_position = other.global_position + Vector3(0, -0.45, 0)
				hero.velocity = Vector3.ZERO
				stage.fx.emit("rift", other.global_position)
				hero.sfx("rift")
		return
	if kind == "spring":
		var fs := Vector2(hero.global_position.x - c.x, hero.global_position.z - c.z).length()
		var sy: float = hero.global_position.y - (c.y - 0.5)
		if fs < 0.62 and sy > 0.1 and sy < 0.8 and hero.velocity.y <= 0.5:
			hero.velocity.y = 21.0
			hero.pounding = false
			hero.twirl_air_ready = true
			hero.jump_cut_off()
			hero.sfx("spring")
			_spring_t = 0.5
		return
	if kind == "checkpoint":
		if not pressed and Vector2(hero.global_position.x - c.x, hero.global_position.z - c.z).length() < 0.8 and absf(hero.global_position.y - (c.y - 0.5)) < 1.6:
			pressed = true
			main.set_checkpoint(self)
			hero.sfx("checkpoint")
		return
	if kind == "pswitch":
		if pressed:
			return
		var f2 := Vector2(hero.global_position.x - c.x, hero.global_position.z - c.z).length()
		var dy: float = hero.global_position.y - (c.y - 0.5)
		if f2 < 0.6 and dy > 0.05 and dy < 0.6 and hero.velocity.y <= 0.5:
			pressed = true
			get_child(0).get_node("Dome").scale.y = 0.25
			get_child(0).get_node("Dome").position.y = -0.29
			hero.bounce()
			hero.sfx("switch")
			main.press_switch()
		return
	if hp.distance_to(c) < 0.45 + hero.height() * 0.5:
		taken = true
		match kind:
			"coin":
				hero.add_coin()
			"grow":
				if hero.power < 1:
					hero.set_power(1)
				hero.sfx("grow")
			"ember":
				hero.set_power(2)
				hero.sfx("ember_get")
			"frost":
				hero.set_power(3)
				hero.sfx("frost_get")
			"glide":
				hero.set_power(4)
				hero.sfx("glide_get")
			"shield":
				hero.shield_t = 12.0
				hero.sfx("shield_get")
				hero.hud_changed.emit()
			"key":
				hero.add_key(variant)
		queue_free()
