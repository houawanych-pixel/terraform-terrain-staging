extends Node3D
## Walking enemies. Each kind has its own properties (what a stomp does, what fire does, whether it rebuilds).

const MeshLib = preload("res://scripts/mesh_lib.gd")
const DIRS := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const KINDS := {
	"grub": {"speed": 1.4, "stomp": "defeat", "fire": "burn"},
	"bramble": {"speed": 1.0, "stomp": "hurt", "fire": "burn"},
	"scrapbot": {"speed": 1.2, "stomp": "collapse", "fire": "collapse", "revive": 4.0},
	"ironcap": {"speed": 1.3, "stomp": "defeat", "fire": "immune"},
}
var kind := "grub"
var stage: Node3D
var hero: CharacterBody3D
var turn := 0
var vy := 0.0
var alive := true
var frozen_t := 0.0
var down_t := 0.0
var _vis: Node3D
var _ice: MeshInstance3D
signal defeated(kind: String, pos: Vector3)

func _ready() -> void:
	_vis = MeshLib.prop(kind)
	_vis.position.y = 0.5
	add_child(_vis)

func props() -> Dictionary:
	return KINDS[kind]

func _physics_process(dt: float) -> void:
	if not alive:
		return
	var p := global_position
	var floor_y: float = stage.floor_below(p + Vector3(0, 0.3, 0))
	if frozen_t > 0.0:
		frozen_t -= dt
		if frozen_t <= 0.0:
			_set_frozen(false)
	if down_t > 0.0:
		down_t -= dt
		if down_t <= 0.0:
			_vis.scale = Vector3.ONE
			_vis.position.y = 0.5
	if p.y > floor_y + 0.02:
		vy -= 28.0 * dt
		p.y = maxf(floor_y, p.y + vy * dt)
	else:
		vy = 0.0
		p.y = floor_y
		if frozen_t <= 0.0 and down_t <= 0.0:
			var d: Vector3 = DIRS[turn]
			var ahead := p + d * 0.5
			var wall: bool = stage.solid_at(stage.cell_of(ahead + Vector3(0, 0.4, 0)))
			var gap: bool = not stage.walkable(stage.cell_of(ahead + Vector3(0, -0.4, 0)))
			var edge: bool = not stage.in_bounds(stage.cell_of(ahead))
			if wall or gap or edge:
				turn = (turn + 2) % 4
			else:
				p += d * float(props()["speed"]) * dt
	var under: Vector3i = stage.cell_of(p + Vector3(0, -0.4, 0))
	if vy == 0.0 and stage.part_at(under) == "conveyor":
		p += DIRS[int(stage.grid[under].get("r", 0)) % 4] * 3.0 * dt
	global_position = p
	if frozen_t <= 0.0 and down_t <= 0.0:
		_vis.rotation.y = lerp_angle(_vis.rotation.y, -turn * PI / 2, minf(1.0, 10.0 * dt))
		if kind == "bramble":
			_vis.rotation.z -= dt * 2.0
	if p.y < -8.0:
		queue_free()
		return
	_touch_hero()

func _touch_hero() -> void:
	if hero == null or hero.dead or hero.won or hero.stomp_grace > 0.0:
		return
	var hp := hero.global_position
	var flat := Vector2(hp.x - global_position.x, hp.z - global_position.z).length()
	var reach := 0.72 if hero.power == 0 else 0.8
	if flat > reach:
		return
	var dy := hp.y - global_position.y
	if dy > 0.95 or dy < -hero.height():
		return
	var from_above: bool = hero.velocity.y < -0.5 and dy > 0.3
	if frozen_t > 0.0:
		if from_above:        # a frozen enemy shatters under a stomp
			hero.bounce()
			stage.fx.emit("melt", global_position + Vector3(0, 0.5, 0))
			squash()
		return
	if down_t > 0.0:
		if from_above and hero.pounding:
			squash()
		return
	if not from_above:
		hero.hurt(global_position)
		return
	var how: String = props()["stomp"]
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
		"hurt":
			if hero.twirling > 0.0:
				hero.bounce(true)
				hero.float_t = 0.6
				stage.fx.emit("spark", global_position + Vector3(0, 0.7, 0))
			else:
				hero.hurt(global_position)

func shot_hits(p: Vector3) -> bool:
	return alive and global_position.distance_to(p - Vector3(0, 0.4, 0)) < 0.7

## A shot landed. Returns true when the shot is used up.
func hit_by(shot: String) -> bool:
	if not alive:
		return false
	if shot == "frost":
		_set_frozen(true)
		return true
	if frozen_t > 0.0:
		_set_frozen(false)
		return true
	match String(props()["fire"]):
		"burn":
			burn()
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
		_ice.position.y = 0.5
		_ice.scale = Vector3.ONE * 0.96
		add_child(_ice)
	if _ice != null:
		_ice.visible = on

func collapse() -> void:
	if down_t > 0.0:
		return
	down_t = float(props().get("revive", 4.0))
	_vis.scale = Vector3(1.25, 0.22, 1.25)
	_vis.position.y = 0.12
	stage.fx.emit("pound", global_position)

func squash() -> void:
	if not alive:
		return
	alive = false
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
