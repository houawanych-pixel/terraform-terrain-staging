extends Node3D
## Enemies. Each kind has its own rules (how it moves, what a stomp does, what fire does).
## Any walker can also be big, winged (it hops until its wings are stomped off) or stacked on another enemy.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const DIRS := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const KINDS := {
	"grub": {"move": "walk", "speed": 1.4, "stomp": "defeat", "fire": "burn"},
	"bramble": {"move": "walk", "speed": 1.0, "stomp": "hurt", "fire": "burn"},
	"scrapbot": {"move": "walk", "speed": 1.2, "stomp": "collapse", "fire": "collapse", "revive": 4.0},
	"ironcap": {"move": "walk", "speed": 1.3, "stomp": "defeat", "fire": "immune"},
	"shellback": {"move": "walk", "speed": 1.3, "stomp": "shell", "fire": "burn"},
	"flit": {"move": "fly", "speed": 2.0, "stomp": "defeat", "fire": "burn"},
	"shade": {"move": "chase", "speed": 1.6, "stomp": "hurt", "fire": "pass"},
	"snapper": {"move": "plant", "speed": 0.0, "stomp": "hurt", "fire": "burn"},
	"lobber": {"move": "stand", "speed": 0.0, "stomp": "defeat", "fire": "burn"},
}
var kind := "grub"
var variant := "normal"
var stage: Node3D
var hero: CharacterBody3D
var turn := 0
var vy := 0.0
var alive := true
var frozen_t := 0.0
var down_t := 0.0
var big := false
var wings := false
var hits := 1                 # shots it takes to burn
var base: Node3D = null       # the enemy this one is stacked on
var shell := ""               # shellback: "", "rest" or "slide"
var shell_t := 0.0
var kick_grace := 0.0
var up := 0.0                 # snapper: 0 hidden in its pot, 1 fully out
var hiding := false           # shade: true while the hero looks at it
var home := Vector3.ZERO
var _t := 0.0
var _dir0 := 0
var _throw_t := 1.2
var _vis: Node3D
var _ice: MeshInstance3D
var _wing_nodes := []
signal defeated(kind: String, pos: Vector3)

func _ready() -> void:
	big = variant.begins_with("big")
	wings = variant.ends_with("winged") and props()["move"] == "walk"
	hits = 2 if big else 1
	_vis = MeshLib.prop(kind)
	_vis.position.y = 0.5
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * size()
	holder.add_child(_vis)
	add_child(holder)
	if wings:
		for sx in [-1.0, 1.0]:
			var w := MeshLib._mi(MeshLib.plate([PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0.34), Vector2(0.42, 0.02), Vector2(0.2, -0.12)])], 0.03), MeshLib._mat(Color(1, 1, 1), 0.5))
			w.position = Vector3(-0.1, 0.72, 0.2 * sx)
			w.rotation.y = -PI / 2 * sx
			_vis.add_child(w)
			w.position.y -= 0.5
			_wing_nodes.append(w)
	home = global_position
	_dir0 = turn

func props() -> Dictionary:
	return KINDS[kind]

func size() -> float:
	return 1.8 if big else 1.0

func tall() -> float:
	return (0.45 if shell != "" else 1.0) * size()

func _active() -> bool:
	return frozen_t <= 0.0 and down_t <= 0.0

func _physics_process(dt: float) -> void:
	if not alive:
		return
	_t += dt
	kick_grace = maxf(0.0, kick_grace - dt)
	if frozen_t > 0.0:
		frozen_t -= dt
		if frozen_t <= 0.0:
			_set_frozen(false)
	if down_t > 0.0:
		down_t -= dt
		if down_t <= 0.0:
			_vis.scale = Vector3.ONE
			_vis.position.y = 0.5
			Sfx.play("rebuild")
	if base != null:
		if is_instance_valid(base) and base.alive and base.shell == "":
			global_position = base.global_position + Vector3(0, base.tall(), 0)
			turn = base.turn
			vy = 0.0
			_face(dt)
			_touch_hero()
			return
		base = null
	var p := global_position
	match String(props()["move"]):
		"walk":
			p = _walk(p, dt)
		"fly":
			if _active():
				var d: Vector3 = DIRS[turn]
				var ahead := p + d * 0.6
				var along: float = (p - home).dot(DIRS[_dir0])      # patrols 4 blocks out from where it was placed
				var out := turn == _dir0
				if (out and along > 4.0) or (not out and along < 0.0) or stage.solid_at(stage.cell_of(ahead)) or not stage.in_bounds(stage.cell_of(ahead)):
					turn = (turn + 2) % 4
				else:
					p += d * float(props()["speed"]) * dt
				p.y = home.y + sin(_t * 2.4) * 0.25
		"chase":
			if _active() and hero != null and not hero.dead:
				var to := hero.global_position + Vector3(0, 0.3, 0) - p
				var look := Vector3(cos(hero.facing), 0, -sin(hero.facing))
				var was_hiding := hiding
				hiding = look.dot(Vector3(-to.x, 0, -to.z).normalized()) > 0.25
				if was_hiding and not hiding and to.length() < 14.0:
					Sfx.play("ghost", -12.0)
				if not hiding and to.length() > 0.3 and to.length() < 14.0:
					p += to.normalized() * float(props()["speed"]) * dt
					turn = 0
					_vis.rotation.y = atan2(-to.z, to.x)
				_vis.scale = _vis.scale.lerp(Vector3(0.8, 0.6, 0.8) if hiding else Vector3.ONE, minf(1.0, 8.0 * dt))
		"plant":
			if _active():
				var near := false
				if hero != null:
					near = Vector2(hero.global_position.x - p.x, hero.global_position.z - p.z).length() < 1.3 and up < 0.1
				var want := 1.0 if (fmod(_t, 3.2) > 1.6 and not near) else 0.0
				if up < 0.9 and move_toward(up, want, dt * 2.5) >= 0.9 and hero != null and hero.global_position.distance_to(p) < 9.0:
					Sfx.play("bite", -10.0)
				up = move_toward(up, want, dt * 2.5)
				var head := _vis.get_node_or_null("Head")
				if head != null:
					head.position.y = -0.62 + up * 0.62
		"stand":
			var fy: float = stage.floor_below(p + Vector3(0, 0.3, 0))
			if p.y > fy + 0.02:
				vy -= 28.0 * dt
				p.y = maxf(fy, p.y + vy * dt)
			else:
				vy = 0.0
			if _active() and hero != null and not hero.dead and not hero.won:
				var to2 := hero.global_position - p
				if Vector2(to2.x, to2.z).length() < 9.0:
					_vis.rotation.y = lerp_angle(_vis.rotation.y, atan2(-to2.z, to2.x), minf(1.0, 6.0 * dt))
					_throw_t -= dt
					if _throw_t <= 0.0:
						_throw_t = 2.2
						_lob(to2)
	global_position = p
	_face(dt)
	if p.y < -8.0:
		queue_free()
		return
	_touch_hero()

func _walk(p: Vector3, dt: float) -> Vector3:
	var floor_y: float = stage.floor_below(p + Vector3(0, 0.3, 0))
	var grounded := p.y <= floor_y + 0.02
	if not grounded:
		vy -= 28.0 * dt
		p.y = maxf(floor_y, p.y + vy * dt)
	else:
		vy = 0.0
		p.y = floor_y
	var sliding := shell == "slide"
	if shell == "rest":
		shell_t -= dt
		if shell_t <= 0.0:
			_set_shell("")
		return p
	if not _active():
		return p
	var d: Vector3 = DIRS[turn]
	var spd: float = 9.0 if sliding else float(props()["speed"])
	var ahead := p + d * (0.5 * size() if not sliding else 0.5)
	var wall_cell: Vector3i = stage.cell_of(ahead + Vector3(0, 0.4, 0))
	var wall: bool = stage.solid_at(wall_cell)
	var edge: bool = not stage.in_bounds(stage.cell_of(ahead))
	var gap: bool = grounded and not sliding and not wings and not stage.walkable(stage.cell_of(ahead + Vector3(0, -0.4, 0)))
	if wall or gap or edge:
		turn = (turn + 2) % 4
		if sliding and wall:
			stage.hit_from_below(wall_cell, true)      # a sliding shell sets off whatever it hits
	elif grounded or wings or sliding:
		p += d * spd * dt
	if grounded and wings:
		vy = 9.5
		p.y += 0.03
	if grounded:
		var under: Vector3i = stage.cell_of(p + Vector3(0, -0.4, 0))
		if stage.part_at(under) == "conveyor":
			p += DIRS[int(stage.grid[under].get("r", 0)) % 4] * 3.0 * dt
	if sliding:
		for e in get_parent().get_children():
			if e != self and e.get("alive") == true and e.has_method("squash") and e.global_position.distance_to(p) < 0.5 + 0.4 * float(e.get("big") == true):
				e.squash()
				stage.fx.emit("spark", e.global_position + Vector3(0, 0.5, 0))
	return p

func _face(dt: float) -> void:
	if not _active() or props()["move"] in ["chase", "stand"]:
		return
	_vis.rotation.y = lerp_angle(_vis.rotation.y, -turn * PI / 2, minf(1.0, 10.0 * dt))
	if kind == "bramble":
		_vis.rotation.z -= dt * 2.0
	if shell == "slide":
		_vis.rotation.y += dt * 20.0
	for i in _wing_nodes.size():
		_wing_nodes[i].rotation.x = sin(_t * 18.0) * 0.6 * (1.0 if i == 0 else -1.0)

## The thrower lobs a wrench in an arc at where the hero is standing.
func _lob(to: Vector3) -> void:
	var b = preload("res://scripts/ball.gd").new()
	b.stage = stage
	b.hero = hero
	b.grav = 14.0
	b.look = "wrench"
	var t := clampf(Vector2(to.x, to.z).length() / 6.0, 0.7, 1.5)
	b.vel = Vector3(to.x / t, (to.y - 1.0) / t + 0.5 * 14.0 * t, to.z / t)
	get_parent().get_parent().add_child(b)
	b.global_position = global_position + Vector3(0, 1.0 * size(), 0)

func _set_shell(s: String) -> void:
	shell = s
	var body := _vis.get_node_or_null("Body")
	if body != null:
		body.visible = s == ""
	_vis.position.y = 0.5 if s == "" else 0.28
	if s == "rest":
		shell_t = 7.0

func _touch_hero() -> void:
	if hero == null or hero.dead or hero.won or hero.stomp_grace > 0.0:
		return
	if kind == "snapper" and up < 0.5:
		return
	var hp := hero.global_position
	var flat := Vector2(hp.x - global_position.x, hp.z - global_position.z).length()
	var reach := (0.72 if hero.power == 0 else 0.8) * (1.0 + (size() - 1.0) * 0.6)
	if flat > reach:
		return
	var dy := hp.y - global_position.y
	if dy > 0.95 * tall() + 0.05 or dy < -hero.height():
		return
	if hero.shield_t > 0.0:
		squash()
		return
	var from_above: bool = hero.velocity.y < -0.5 and dy > 0.3 * tall()
	if frozen_t > 0.0:
		if from_above:        # a frozen enemy shatters under a stomp
			hero.bounce()
			stage.fx.emit("shatter", global_position + Vector3(0, 0.5, 0))
			squash()
		return
	if down_t > 0.0:
		if from_above and hero.pounding:
			squash()
		return
	if shell == "rest":
		# a resting shell is kicked away from the hero
		var away := global_position - hp
		turn = (0 if away.x >= 0 else 2) if absf(away.x) >= absf(away.z) else (1 if away.z >= 0 else 3)
		_set_shell("slide")
		kick_grace = 0.35
		if from_above:
			hero.bounce()
		Sfx.play("kick")
		return
	if shell == "slide":
		if from_above:
			hero.bounce()
			_set_shell("rest")
		elif kick_grace <= 0.0:
			hero.hurt(global_position)
		return
	if not from_above:
		if kind == "shade" and hiding:
			return
		hero.hurt(global_position)
		return
	var how: String = props()["stomp"]
	if wings and how != "hurt":
		# the first stomp only knocks the wings off
		wings = false
		for w in _wing_nodes:
			w.queue_free()
		_wing_nodes.clear()
		hero.bounce()
		return
	if hero.pounding:
		if how == "hurt":
			hero.hurt(global_position)
		else:
			squash()          # a ground pound finishes anything that can be stomped, for good
		return
	match how:
		"defeat":
			hero.bounce()
			squash()
		"collapse":
			hero.bounce()
			collapse()
		"shell":
			hero.bounce()
			_set_shell("rest")
		"hurt":
			if hero.twirling > 0.0 and kind != "shade":
				hero.bounce(true)
				hero.float_t = 0.6
				stage.fx.emit("spark", global_position + Vector3(0, 0.7, 0))
			else:
				hero.hurt(global_position)

func shot_hits(p: Vector3) -> bool:
	if not alive or props()["fire"] == "pass" or (kind == "snapper" and up < 0.5):
		return false
	return (global_position + Vector3(0, 0.4 * tall(), 0)).distance_to(p) < 0.7 * (1.0 + (size() - 1.0) * 0.7)

## A shot landed. Returns true when the shot is used up.
func hit_by(shot: String) -> bool:
	if not alive:
		return false
	if shot == "star" or shot == "blast":
		squash()             # a spat-out star knocks out anything it hits
		return true
	if shot == "frost":
		_set_frozen(true)
		Sfx.play("freeze")
		return true
	if frozen_t > 0.0:
		_set_frozen(false)
		return true
	match String(props()["fire"]):
		"burn":
			hits -= 1
			if hits <= 0:
				burn()
			else:
				stage.fx.emit("spark", global_position + Vector3(0, 0.5, 0))
		"collapse":
			collapse()
		"immune":
			stage.fx.emit("spark", global_position + Vector3(0, 0.5, 0))
	return true

func _set_frozen(on: bool) -> void:
	frozen_t = 5.0 if on else 0.0
	if on and _ice == null:
		_ice = MeshInstance3D.new()
		_ice.mesh = MeshLib.block_mesh("ice")
		_ice.position.y = 0.5 * size()
		_ice.scale = Vector3.ONE * 0.96 * size()
		add_child(_ice)
	if _ice != null:
		_ice.visible = on

func collapse() -> void:
	if down_t > 0.0:
		return
	down_t = float(props().get("revive", 4.0))
	_vis.scale = Vector3(1.25, 0.22, 1.25)
	_vis.position.y = 0.12
	Sfx.play("clatter")
	stage.fx.emit("pound", global_position)

func squash() -> void:
	if not alive:
		return
	alive = false
	Sfx.play("stomp")
	defeated.emit(kind, global_position)
	var tw := create_tween()
	tw.tween_property(_vis, "scale", Vector3(1.4, 0.1, 1.4), 0.12)
	tw.tween_interval(0.25)
	tw.tween_callback(queue_free)

func burn() -> void:
	if not alive:
		return
	alive = false
	defeated.emit(kind, global_position)
	stage.fx.emit("melt", global_position + Vector3(0, 0.4, 0))
	queue_free()
