extends Node3D
## Terraform Terrain Staging: build a 3D stage, press Play, run around in it.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const Demo = preload("res://scripts/demo.gd")

var stage: Node3D
var cam: Camera3D
var editor: Node
var play_ui: Control
var hero: CharacterBody3D
var actors: Node3D
var enemies: Node3D
var mode := "edit"
var icons := {}
var cam_yaw := -PI / 2
var cam_pitch := -0.42
var cam_dist := 9.5
var headless := false
var _restart_t := -1.0
var _win_t := -1.0

func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	_build_world()
	stage = preload("res://scripts/stage.gd").new()
	add_child(stage)
	stage.fx.connect(_on_fx)
	stage.box_item.connect(_on_box_item)
	stage.coin_freed.connect(func(c): _spawn_pickup("coin", stage.center(c)))
	cam = Camera3D.new()
	cam.far = 300
	add_child(cam)
	cam.make_current()
	if not headless:
		await _make_icons()
	editor = preload("res://scripts/editor.gd").new()
	editor.main = self
	editor.stage = stage
	editor.cam = cam
	add_child(editor)
	editor.setup()
	var layer := CanvasLayer.new()
	add_child(layer)
	play_ui = preload("res://scripts/play_ui.gd").new()
	play_ui.main = self
	play_ui.theme = editor.make_theme()
	play_ui.visible = false
	layer.add_child(play_ui)
	var special := args.has("--selftest") or args.has("--shots")
	if special or not stage.load_file(editor.SAVE_PATH):
		Demo.build(stage)
	if args.has("--selftest"):
		var t = load("res://tests/tests.gd").new()
		add_child(t)
		t.run(self)
	elif args.has("--shots"):
		var t = load("res://tests/shots.gd").new()
		add_child(t)
		t.run(self)

func _build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.42, 0.8)
	sm.sky_horizon_color = Color(0.8, 0.86, 0.92)
	sm.ground_bottom_color = Color(0.1, 0.25, 0.4)
	sm.ground_horizon_color = Color(0.8, 0.86, 0.92)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-38), 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70
	add_child(sun)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	sea.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.13, 0.42, 0.66)
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sea.material_override = wm
	sea.position = Vector3(24, -2.5, 16)
	add_child(sea)

func _make_icons() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 1.75
	vp.add_child(c)
	c.position = Vector3(2.2, 2.0, 3.0)
	c.look_at_from_position(c.position, Vector3(0, 0.03, 0), Vector3.UP)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(deg_to_rad(-45), deg_to_rad(30), 0)
	vp.add_child(l)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for p in Parts.ORDER:
		var n := MeshLib.display(p)
		if p == "goal":
			n.scale = Vector3.ONE * 0.55
			n.position.y = -0.25
		vp.add_child(n)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img != null:
			icons[p] = ImageTexture.create_from_image(img)
		n.free()
	vp.queue_free()

# ---------------------------------------------------------------- play

func start_play() -> void:
	if mode == "play":
		return
	mode = "play"
	stage.save_file(editor.SAVE_PATH.replace("stage1", "autosave"))
	editor.set_active(false)
	Ctl.clear()
	stage.begin_play()
	actors = Node3D.new()
	add_child(actors)
	enemies = Node3D.new()
	actors.add_child(enemies)
	hero = preload("res://scripts/hero.gd").new()
	hero.stage = stage
	var starts: Array = stage.find_part("start")
	var sc: Vector3i = starts[0] if not starts.is_empty() else Vector3i(3, 1, 12)
	var sr: int = stage.grid[sc].get("r", 0) if not starts.is_empty() else 0
	actors.add_child(hero)
	hero.global_position = Vector3(sc.x + 0.5, sc.y + 0.05, sc.z + 0.5)
	hero.facing = -sr * PI / 2
	cam_yaw = -PI / 2 - sr * PI / 2
	hero.died.connect(func(): _restart_t = 1.0; play_ui.banner = "Try again"; play_ui.queue_redraw())
	hero.reached_goal.connect(func(): _win_t = 2.5; play_ui.banner = "Stage clear!"; play_ui.queue_redraw())
	hero.hud_changed.connect(func(): play_ui.queue_redraw())
	hero.fired.connect(_on_fire)
	for c in stage.grid:
		var p: String = stage.grid[c]["p"]
		if p in ["coin", "grow", "ember", "goal"]:
			_spawn_pickup(p, stage.center(c))
		elif p in ["grub", "bramble"]:
			var e = preload("res://scripts/enemy.gd").new()
			e.kind = p
			e.stage = stage
			e.hero = hero
			e.turn = stage.grid[c].get("r", 0)
			enemies.add_child(e)
			e.global_position = Vector3(c.x + 0.5, c.y, c.z + 0.5)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60
	play_ui.reset()
	play_ui.visible = true
	_restart_t = -1.0
	_win_t = -1.0
	_update_play_cam(1.0)

func stop_play() -> void:
	if mode != "play":
		return
	mode = "edit"
	actors.queue_free()
	actors = null
	hero = null
	stage.end_play()
	play_ui.visible = false
	Ctl.clear()
	editor.set_active(true)

func _spawn_pickup(kind: String, pos: Vector3, rise := 0.0) -> Node3D:
	var pk = preload("res://scripts/pickup.gd").new()
	pk.kind = kind
	pk.hero = hero
	pk.stage = stage
	pk.rise = rise
	pk.position = pos
	actors.add_child(pk)
	return pk

func _on_box_item(kind: String, c: Vector3i) -> void:
	if hero == null:
		return
	if kind == "coin":
		hero.add_coin()
		_burst(stage.center(c) + Vector3(0, 0.9, 0), Color(1.0, 0.8, 0.2), 8)
	else:
		_spawn_pickup(kind, stage.center(c) + Vector3(0, 0.2, 0), 0.85)

func _on_fire(pos: Vector3, dir: Vector3) -> void:
	var f = preload("res://scripts/fireball.gd").new()
	f.stage = stage
	f.enemies = enemies
	f.vel = dir * 13.0 + Vector3(0, 1.5, 0)
	actors.add_child(f)
	f.global_position = pos

func _on_fx(kind: String, pos: Vector3) -> void:
	match kind:
		"break":
			_burst(pos, Color(0.74, 0.36, 0.22), 14)
			if hero != null:
				hero.sfx("break")
		"melt":
			_burst(pos, Color(0.7, 0.9, 1.0), 12)
		"pound":
			_burst(pos, Color(0.9, 0.9, 0.85), 10)
		"spark":
			_burst(pos, Color(1.0, 0.95, 0.5), 8)
		"bump":
			_burst(pos + Vector3(0, -0.5, 0), Color(1, 1, 1), 4)

func _burst(pos: Vector3, col: Color, n: int) -> void:
	if headless:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 70
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.24
	p.gravity = Vector3(0, -18, 0)
	p.mesh = MeshLib.rounded_box()
	p.material_override = MeshLib._mat(col, 0.7)
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func _process(dt: float) -> void:
	if mode != "play" or hero == null:
		return
	var cv := Ctl.get_cam()
	cam_yaw -= cv.x * dt * 2.6 + Ctl.cam_delta.x * 0.006
	cam_pitch = clampf(cam_pitch + cv.y * dt * 1.4 - Ctl.cam_delta.y * 0.004, -1.2, 0.15)
	Ctl.cam_delta = Vector2.ZERO
	_update_play_cam(minf(1.0, dt * 8.0))
	if _restart_t > 0.0:
		_restart_t -= dt
		if _restart_t <= 0.0:
			stop_play()
			start_play()
	elif _win_t > 0.0:
		_win_t -= dt
		if _win_t <= 0.0:
			stop_play()

var _cam_target := Vector3.ZERO
func _update_play_cam(k: float) -> void:
	var want := hero.global_position + Vector3(0, 1.3, 0)
	_cam_target = want if k >= 1.0 else _cam_target.lerp(want, k)
	var off := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch) * Vector3(0, 0, 1)
	var d := cam_dist
	var hit: Dictionary = stage.raycast(_cam_target, off, cam_dist, true)
	if not hit.is_empty():
		d = clampf(hit["dist"] - 0.35, 1.2, cam_dist)
	var lift := (1.0 - d / cam_dist) * 2.2     # when a wall pushes the camera in, look from higher up
	cam.global_position = _cam_target + off * d + Vector3(0, lift, 0)
	cam.look_at(_cam_target, Vector3.UP)
	hero.cam_yaw = cam_yaw
