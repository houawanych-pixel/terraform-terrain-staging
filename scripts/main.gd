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
var cam_chase := true      # chase camera: swings round behind the hero as he runs (off = free camera only)
var _cam_manual_t := 0.0   # after the player turns the camera by hand, the chase waits a moment
var headless := false
var switch_t := 0.0
var _sw_bricks := []
var _sw_coins := []
var _cannons := []
var _sky_mat: ProceduralSkyMaterial
var _sea_mat: StandardMaterial3D
var _sun: DirectionalLight3D
var _env: Environment
var play_t := 0.0
var time_left := 0.0
var checkpoint = null     # where the hero restarts after touching a checkpoint flag
var _updrafts := []
var _tube := {}
var _tube_cd := 0.0
var _need_say := 0.0
var _fall := {}          # falling blocks: cell -> seconds stood on
var _respawn := []       # [seconds left, cell]
var _burners := []       # [cell, flame node]
var _burn_was := false
var _boss_shown := -1.0
var _turn_hint: Label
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
	stage.power.connect(_on_power)
	stage.toggled.connect(_on_toggled)
	cam = Camera3D.new()
	cam.far = 300
	add_child(cam)
	cam.make_current()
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
	var hint_layer := CanvasLayer.new()
	hint_layer.layer = 10
	add_child(hint_layer)
	_turn_hint = Label.new()
	_turn_hint.text = "Turn your phone sideways to build and play"
	_turn_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_turn_hint.add_theme_font_size_override("font_size", 34)
	var hb := StyleBoxFlat.new()
	hb.bg_color = Color(0.05, 0.07, 0.12, 0.96)
	_turn_hint.add_theme_stylebox_override("normal", hb)
	_turn_hint.visible = false
	hint_layer.add_child(_turn_hint)
	if not headless:
		_make_icons()      # runs in the background; buttons get their pictures as they are ready
	var special := args.has("--selftest") or args.has("--shots")
	if special or not stage.load_file(editor.SAVE_PATH):
		Demo.build(stage)
	editor._update_count()
	apply_theme()
	title_ui = preload("res://scripts/title_ui.gd").new()
	title_ui.main = self
	title_ui.theme = editor.make_theme()
	title_ui.visible = false
	hint_layer.add_child(title_ui)
	if not special:
		show_title()
		var code := link_code()
		if code != "":
			leave_title("code:" + code)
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
	_sky_mat = sm
	_env = env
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
	_sun = sun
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
	_sea_mat = wm
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sea.material_override = wm
	sea.position = Vector3(24, -2.5, 16)
	add_child(sea)

## Applies the stage's theme: ground images, sky, light and the sea below.
var title_ui: Control
var title_on := false       # the title playground is running
const Stages = preload("res://scripts/stages.gd")

## The title screen: play starts at once in a small playground, with the menu over it.
func show_title() -> void:
	if mode == "play":
		stop_play()
	editor.set_area(0)
	_title_keep = stage.to_data()       # whatever was being built comes back with MAKE
	Stages.build("title", stage)
	apply_theme()
	title_on = true
	start_play()
	title_ui.show_list(false)
	title_ui.visible = true

var _title_keep := {}

## Leaves the title: "make" opens the editor on your own stage, "auto" opens Auto build, "stage:<id>" plays a ready-made stage.
func leave_title(what: String) -> void:
	if not title_on:
		return
	title_on = false
	title_ui.visible = false
	stop_play()
	stage.from_data(_title_keep)
	if what.begins_with("stage:"):
		Stages.build(what.substr(6), stage)
	var code_ok: bool = what.begins_with("code:") and stage.from_code(what.substr(5))
	editor.undo_stack.clear()
	editor._update_count()
	editor._rules_refresh()
	apply_theme()
	if what.begins_with("stage:") or code_ok:
		start_play()
	elif what.begins_with("code:"):
		editor._say("That stage code did not work")
	elif what == "auto":
		editor._toggle_auto()

## A stage code carried in the page link (…/#s=TTS1.xxxx), so a shared link opens straight into that stage.
func link_code() -> String:
	if not OS.has_feature("web"):
		return ""
	var h = JavaScriptBridge.eval("String(window.location.hash || '')", true)
	var hs := String(h) if h != null else ""
	var at := hs.find("s=TTS1.")
	return hs.substr(at + 2) if at >= 0 else ""

## Hand the stage to the player as a link (web) or a code (elsewhere). Returns what was shared.
func share_stage() -> String:
	var code: String = stage.to_code()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(function(c){
			var u = location.origin + location.pathname + '#s=' + c;
			var done = function(){};
			if (navigator.share) { navigator.share({title: 'Terraform Terrain Staging', text: 'Play my stage', url: u}).catch(function(){ window.prompt('Copy your stage link', u); }); }
			else if (navigator.clipboard && navigator.clipboard.writeText) { navigator.clipboard.writeText(u).catch(function(){ window.prompt('Copy your stage link', u); }); }
			else { window.prompt('Copy your stage link', u); }
		})('%s')""" % code, true)
	else:
		DisplayServer.clipboard_set(code)
	return code

## Ask for a stage code or link and return it ("" if none).
func ask_code() -> String:
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("window.prompt('Paste a stage link or code') || ''", true)
		return String(r) if r != null else ""
	return DisplayServer.clipboard_get()

# ---------- clear check: a stage can only be shared once its maker has beaten it,
# from the Start and again from every checkpoint flag, each in one life ----------
var clear_runs := []        # start points still to beat: null = the Start pad, else a checkpoint cell
var clear_i := -1           # which run is being played (-1 = not checking)
var cleared_sig := 0        # the stage as it was when it was last beaten
var _clear_keep := false

func stage_sig() -> int:
	return stage.to_code().hash()

func is_cleared() -> bool:
	return cleared_sig != 0 and cleared_sig == stage_sig()

func begin_clear_check() -> void:
	clear_runs = [null]
	var cps: Array = stage.find_part("checkpoint")
	cps.sort()
	clear_runs.append_array(cps)
	clear_i = 0
	_clear_run()

func _clear_run() -> void:
	_clear_keep = true
	stop_play()
	start_play()
	_clear_keep = false
	var c = clear_runs[clear_i]
	if c != null:
		var at := Vector3(c.x + 0.5, c.y + 0.5, c.z + 0.5)
		for a in actors.get_children():
			if a.get("kind") == "checkpoint" and a.global_position.distance_to(at) < 1.2:
				set_checkpoint(a)
				hero.global_position = checkpoint
				if stage.area_at(checkpoint) != world:
					apply_theme(stage.area_at(checkpoint))
				_update_play_cam(1.0)
	var n := clear_runs.size()
	play_ui.banner = "Clear check: beat it from the Start" if c == null else "Clear check %d of %d: beat it from this flag" % [clear_i + 1, n]
	_clear_banner_t = 3.0
	play_ui.queue_redraw()

var _clear_banner_t := 0.0
func _clear_won() -> void:
	clear_i += 1
	if clear_i < clear_runs.size():
		_clear_run()
		return
	clear_i = -1
	stop_play()
	cleared_sig = stage_sig()
	Sfx.play("clear")
	editor._share()

var world := 0             # which world the look is set for: 0 Main, 1 Under
func apply_theme(area := 0) -> void:
	world = area
	var t: String = stage.rules.get("theme", "meadow") if area == 0 else stage.rules.get("theme2", "night")
	if not MeshLib.THEMES.has(t):
		t = "meadow"
	MeshLib.set_theme(t)
	var d: Dictionary = MeshLib.THEMES[t]
	_sky_mat.sky_top_color = d["sky"]
	_sky_mat.sky_horizon_color = d["hor"]
	_sky_mat.ground_horizon_color = d["hor"]
	_sky_mat.ground_bottom_color = d["sea"].darkened(0.4)
	_sea_mat.albedo_color = d["sea"]
	if mode != "play":
		# while building, the backdrop is always a calm blue, whatever the theme; the theme shows on the blocks and when you play
		_sky_mat.sky_top_color = Color(0.2, 0.38, 0.62)
		_sky_mat.sky_horizon_color = Color(0.62, 0.74, 0.86)
		_sky_mat.ground_horizon_color = Color(0.62, 0.74, 0.86)
		_sky_mat.ground_bottom_color = Color(0.12, 0.24, 0.4)
		_sea_mat.albedo_color = Color(0.2, 0.4, 0.6)
	_sun.light_energy = d["sun"]
	Sfx.ambience(t)
	_env.ambient_light_energy = d["amb"]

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
		var n := MeshLib.display(p, Parts.default_variant(p))
		if p == "rift":
			n.scale = Vector3.ONE * 0.62
			n.position.y = -0.1
		if p == "boss":
			n.scale = Vector3.ONE * 0.36
			n.position.y = -0.4
		if p == "goal":
			n.scale = Vector3.ONE * 0.55
			n.position.y = -0.25
		vp.add_child(n)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img != null:
			icons[p] = ImageTexture.create_from_image(img)
			editor.icon_ready(p)
		n.free()
	vp.queue_free()

# ---------------------------------------------------------------- play

func start_play() -> void:
	if mode == "play":
		return
	mode = "play"
	Sfx.play("ui_play")
	Sfx.music(String(stage.rules.get("music", "bright")))
	if not title_on:
		stage.save_file(editor.SAVE_PATH.replace("stage1", "autosave"))
	editor.set_active(false)
	apply_theme(0)
	Ctl.clear()
	stage.begin_play()
	_cannons.clear()
	play_t = 0.0
	time_left = float(stage.rules.get("time", 0))
	_updrafts.clear()
	_tube.clear()
	_tube_cd = 0.0
	_fall.clear()
	_respawn.clear()
	_burners.clear()
	actors = Node3D.new()
	add_child(actors)
	enemies = Node3D.new()
	actors.add_child(enemies)
	hero = preload("res://scripts/hero.gd").new()
	hero.stage = stage
	hero.kind = String(stage.rules.get("hero", "runner"))
	hero.enemies = enemies
	var starts: Array = stage.find_part("start")
	var sc: Vector3i = starts[0] if not starts.is_empty() else Vector3i(3, 1, 12)
	var sr: int = stage.grid[sc].get("r", 0) if not starts.is_empty() else 0
	actors.add_child(hero)
	hero.global_position = Vector3(sc.x + 0.5, sc.y + 0.05, sc.z + 0.5)
	hero.facing = -sr * PI / 2
	cam_yaw = -PI / 2 - sr * PI / 2
	cam_pitch = -0.42
	_cam_manual_t = 0.0
	hero.died.connect(func(): _restart_t = 1.0; play_ui.banner = "Try again"; play_ui.queue_redraw())
	hero.reached_goal.connect(func(): _win_t = 2.5; play_ui.banner = "Stage clear!"; play_ui.queue_redraw())
	hero.hud_changed.connect(func(): play_ui.queue_redraw())
	hero.fired.connect(_on_fire)
	var spawned := {}
	var rail_jobs := []
	for c in stage.grid:
		var p: String = stage.grid[c]["p"]
		var on_rail: bool = stage.part_at(c + Vector3i.DOWN) == "rail"
		if p == "updraft":
			_updrafts.append(c)
		elif p == "seesaw":
			var sw = preload("res://scripts/seesaw.gd").new()
			sw.hero = hero
			sw.axis = Vector3(stage.DIRS[int(stage.grid[c].get("r", 0)) % 4])
			sw.home = stage.center(c)
			actors.add_child(sw)
			sw.global_position = sw.home
			var sb := MeshLib.prop("seesaw_base")
			actors.add_child(sb)
			sb.global_position = stage.center(c)
			sb.rotation.y = -int(stage.grid[c].get("r", 0)) * PI / 2
		elif p == "claw":
			var cl = preload("res://scripts/claw.gd").new()
			cl.main = self
			cl.hero = hero
			cl.axis = Vector3(stage.DIRS[int(stage.grid[c].get("r", 0)) % 4])
			actors.add_child(cl)
			cl.global_position = stage.center(c) + Vector3(0, 0.3, 0)
		elif p == "railcart":
			var ct = preload("res://scripts/cart.gd").new()
			ct.main = self
			ct.path = [stage.center(c)]
			for nb in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
				if stage.part_at(c + nb) == "rail":
					var ch: Array = stage.chain(c + nb, "rail")
					for rc in ch:
						ct.path.append(stage.center(rc))
					var last: Vector3i = ch[-1]
					ct.loop = ch.size() >= 3 and (last - c).length_squared() == 1
					break
			actors.add_child(ct)
			ct.global_position = ct.path[0]
		elif p == "lift":
			var lf = preload("res://scripts/lift.gd").new()
			lf.main = self
			lf.home = Vector3(c.x + 0.5, c.y + 0.5, c.z + 0.5)
			var lv: String = stage.grid[c].get("c", "east")
			lf.dir = Vector3.UP if lv == "up" else Vector3(stage.DIRS[maxi(0, Parts.LIFT_DIRS.find(lv))])
			actors.add_child(lf)
			lf.global_position = lf.home
		elif p == "icicle":
			var ic = preload("res://scripts/icicle.gd").new()
			ic.stage = stage
			ic.hero = hero
			actors.add_child(ic)
			ic.global_position = stage.center(c)
		elif p in Parts.RAIL_BLOCKS and on_rail:
			rail_jobs.append(["block", p, c])
		elif p in ["coin", "grow", "ember", "frost", "goal", "key", "rift", "pswitch", "spring", "checkpoint", "glide", "shield"]:
			var pk := _spawn_pickup(p, stage.center(c), 0.0, String(stage.grid[c].get("c", "")))
			if on_rail and p in ["coin", "grow", "ember", "frost", "key", "glide", "shield"]:
				rail_jobs.append(["pickup", pk, c])
		elif p == "burner":
			var fl := MeshLib._mi(MeshLib.lathe([Vector2(0, 0), Vector2(0.24, 0.12), Vector2(0.3, 0.5), Vector2(0.2, 1.3), Vector2(0, 2.0)], 8), MeshLib._mat(Color(1.0, 0.5, 0.1, 0.85), 0.5, 2.5))
			actors.add_child(fl)
			fl.global_position = Vector3(c.x + 0.5, c.y + 1.0, c.z + 0.5)
			fl.visible = false
			_burners.append([c, fl])
		elif p == "cannon":
			_cannons.append({"cell": c, "t": 1.0 + fmod(c.x * 0.37 + c.z * 0.61, 2.0)})
		elif Parts.DEFS[p].get("enemy", false):
			var e = (preload("res://scripts/boss.gd") if p == "boss" else preload("res://scripts/enemy.gd")).new()
			e.kind = p
			e.stage = stage
			e.hero = hero
			e.turn = stage.grid[c].get("r", 0)
			e.variant = String(stage.grid[c].get("c", "stalker" if p == "boss" else "normal"))
			enemies.add_child(e)
			e.global_position = Vector3(c.x + 0.5, c.y, c.z + 0.5)
			e.home = e.global_position
			spawned[c] = e
			if on_rail and p != "boss":
				rail_jobs.append(["enemy", e, c])
	# anything set on top of a rail rides along it
	for job in rail_jobs:
		var jc: Vector3i = job[2]
		var one_way: Array = stage.chain(jc + Vector3i.DOWN, "rail")
		var full: Array = stage.chain(one_way[-1], "rail")
		var rd = preload("res://scripts/rider.gd").new()
		rd.main = self
		rd.hero = hero
		rd.mode = job[0]
		var at: int = full.find(jc + Vector3i.DOWN)
		for i in full.size():
			rd.path.append(stage.center(full[i]))
			if i > 0 and i <= at:
				rd.d0 += rd.path[i - 1].distance_to(rd.path[i])
		rd.loop = full.size() >= 4 and (full[0] - full[-1]).length_squared() == 1
		if job[0] == "block":
			rd.block = job[1]
			rd.off = Vector3(0, 1.0, 0)
			stage.set_cell(jc, null)
		else:
			rd.target = job[1]
			rd.off = Vector3(0, 0.5, 0) if job[0] == "enemy" else Vector3(0, 1.0, 0)
		actors.add_child(rd)
		rd.global_position = rd.path[at] + rd.off
		if job[0] == "enemy":
			job[1].base = rd
	if not rail_jobs.is_empty():
		stage.flush()
	# an enemy placed right on top of another rides on it as a stack
	for c: Vector3i in spawned:
		var under = spawned.get(c + Vector3i.DOWN)
		if under != null and under.kind != "boss" and spawned[c].kind != "boss":
			spawned[c].base = under
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60
	play_ui.reset()
	play_ui.visible = true
	_restart_t = -1.0
	_win_t = -1.0
	switch_t = 0.0
	_sw_bricks.clear()
	_sw_coins.clear()
	_update_play_cam(1.0)

func _fire_cannons(dt: float) -> void:
	for cn in _cannons:
		var c: Vector3i = cn["cell"]
		if stage.part_at(c) != "cannon":
			continue
		cn["t"] -= dt
		if cn["t"] > 0.0:
			continue
		cn["t"] = 3.0
		if hero.global_position.distance_to(stage.center(c)) > 26.0:
			continue
		var d: Vector3i = stage.DIRS[int(stage.grid[c].get("r", 0)) % 4]
		if stage.solid_at(c + d):
			continue
		var b = preload("res://scripts/ball.gd").new()
		b.stage = stage
		b.hero = hero
		b.vel = Vector3(d) * 4.5
		actors.add_child(b)
		b.global_position = stage.center(c) + Vector3(d) * 0.8
		_burst(b.global_position, Color(0.8, 0.8, 0.8), 5)
		Sfx.play("cannon", -14.0)

## How many things the stage rule still asks for before the goal opens.
func need_left() -> int:
	var need: String = stage.rules.get("need", "goal")
	var n := 0
	if need == "coins":
		for a in actors.get_children():
			if a.get("kind") == "coin" and not a.taken:
				n += 1
		n += stage.find_part("fcoin").size()
	elif need == "enemies":
		for e in enemies.get_children():
			if e.alive:
				n += 1
	return n

func say_need() -> void:
	if _need_say > 0.0:
		return
	_need_say = 2.0
	var need: String = stage.rules.get("need", "goal")
	play_ui.banner = ("%d coins still to collect" if need == "coins" else "%d enemies still to defeat") % need_left()
	play_ui.queue_redraw()

func set_checkpoint(flag: Node3D) -> void:
	for a in actors.get_children():
		if a.get("kind") == "checkpoint":
			a.set_flag(a == flag)
	checkpoint = flag.global_position + Vector3(0, -0.45, 0)

func burner_on() -> bool:
	return fmod(play_t, 3.0) >= 1.5

func _physics_process(dt: float) -> void:
	if mode != "play" or hero == null or actors == null:
		return
	var blink_before := floori(play_t / 2.0)
	var shield_before := ceili(hero.shield_t)
	play_t += dt
	if floori(play_t / 2.0) != blink_before:
		stage.blink()
	if hero.shield_t > 0.0:
		if ceili(hero.shield_t - dt) != shield_before:
			play_ui.queue_redraw()
		if not headless and fmod(play_t, 0.2) < dt:
			_burst(hero.global_position + Vector3(0, hero.height() * 0.6, 0), Color(1.0, 0.9, 0.3), 3)
	if _need_say > 0.0:
		_need_say -= dt
		if _need_say <= 0.0 and not hero.dead and not hero.won:
			play_ui.banner = ""
			play_ui.queue_redraw()
	if time_left > 0.0 and not hero.dead and not hero.won:
		var tb := ceili(time_left)
		time_left -= dt
		if time_left <= 0.0:
			time_left = 0.0
			play_ui.banner = "Time's up"
			hero.die()
			play_ui.banner = "Time's up"
		if ceili(time_left) != tb:
			play_ui.queue_redraw()
			if time_left > 0.0 and time_left <= 10.0:
				Sfx.play("tick")
	# glass tubes: step into an end and ride to the other end
	_tube_cd = maxf(0.0, _tube_cd - dt)
	if _tube.is_empty():
		if hero.holder == null and _tube_cd <= 0.0 and not hero.dead:
			var tc: Vector3i = stage.cell_of(hero.global_position + Vector3(0, hero.height() * 0.5, 0))
			if stage.part_at(tc) == "tube" and stage.kind_neighbours(tc, "tube") == 1:
				var ch2: Array = stage.chain(tc, "tube")
				if ch2.size() >= 2:
					_tube = {"pts": [], "d": 0.0}
					for q in ch2:
						_tube["pts"].append(stage.center(q))
					hero.holder = self
					Sfx.play("rift", -10.0)
	elif hero.holder != self:
		_tube.clear()
	else:
		_tube["d"] += 11.0 * dt
		var pts: Array = _tube["pts"]
		var left: float = _tube["d"]
		var done := true
		for i in pts.size() - 1:
			var seg: float = pts[i].distance_to(pts[i + 1])
			if left <= seg:
				hero.global_position = pts[i].lerp(pts[i + 1], left / seg) - Vector3(0, hero.height() * 0.5, 0)
				done = false
				break
			left -= seg
		if done:
			var out_dir: Vector3 = (pts[-1] - pts[-2]).normalized()
			hero.global_position = pts[-1] + out_dir * 0.95 - Vector3(0, hero.height() * 0.5, 0)
			hero.holder = null
			hero.velocity = out_dir * 9.0 + (Vector3(0, 4.0, 0) if absf(out_dir.y) < 0.5 else Vector3.ZERO)
			hero.twirl_air_ready = true
			hero.jump_cut_off()
			_tube.clear()
			_tube_cd = 0.7
			_burst(hero.global_position + Vector3(0, 0.5, 0), Color(0.6, 0.9, 1.0), 8)
	# updrafts push the hero up while he is in the column
	for uc: Vector3i in _updrafts:
		var hp2 := hero.global_position
		if absf(hp2.x - uc.x - 0.5) < 0.6 and absf(hp2.z - uc.z - 0.5) < 0.6 and hp2.y >= uc.y - 0.1 and hp2.y < uc.y + 5.0 and not hero.pounding:
			hero.velocity.y = move_toward(hero.velocity.y, 9.0, 80.0 * dt)
			hero.twirl_air_ready = true
	# falling blocks drop a moment after the hero stands on them and come back later
	if hero.is_on_floor() and not hero.dead:
		var c: Vector3i = hero._cell_below()
		if stage.part_at(c) == "falling":
			_fall[c] = float(_fall.get(c, 0.0)) + dt
			if _fall[c] >= 0.45:
				_fall.erase(c)
				Sfx.play("falling")
				stage.set_cell(c, null)
				_respawn.append([4.0, c])
				if not headless:
					var fb := MeshLib._mi(MeshLib.block_mesh("falling"), null)
					actors.add_child(fb)
					fb.global_position = stage.center(c)
					var tw := fb.create_tween()
					tw.tween_property(fb, "global_position:y", c.y - 14.0, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
					tw.tween_callback(fb.queue_free)
	for i in range(_respawn.size() - 1, -1, -1):
		_respawn[i][0] -= dt
		if _respawn[i][0] <= 0.0:
			var rc: Vector3i = _respawn[i][1]
			if stage.part_at(rc) == "" and not _hero_in_cell(rc):
				stage.set_cell(rc, {"p": "falling", "r": 0})
				_respawn.remove_at(i)
	# burners
	var on := burner_on()
	if on and not _burn_was and not _burners.is_empty():
		for b in _burners:
			if hero.global_position.distance_to(stage.center(b[0])) < 12.0:
				Sfx.play("burner", -10.0)
				break
	_burn_was = on
	for b in _burners:
		var bc: Vector3i = b[0]
		var live: bool = on and stage.part_at(bc) == "burner"
		b[1].visible = live or (stage.part_at(bc) == "burner" and fmod(play_t, 3.0) > 1.1 and fmod(play_t, 0.12) > 0.06)
		b[1].scale = Vector3.ONE if live else Vector3(0.4, 0.15, 0.4)
		if live and not hero.dead:
			var hp := hero.global_position
			if absf(hp.x - bc.x - 0.5) < 0.72 and absf(hp.z - bc.z - 0.5) < 0.72 and hp.y < bc.y + 3.0 and hp.y + hero.height() > bc.y + 1.0:
				hero.hurt(stage.center(bc))

## Switch blocks that turn solid around the hero lift him on top instead of trapping him.
func _on_toggled() -> void:
	if hero == null:
		return
	if Engine.get_physics_frames() - stage._flip_frame < 2:
		Sfx.play("switch")
	for i in 4:
		var c: Vector3i = stage.cell_of(hero.global_position + Vector3(0, 0.4, 0))
		if stage.part_at(c) == "tblock":
			hero.global_position.y = c.y + 1.02
		else:
			break
	_burst(hero.global_position + Vector3(0, 1.0, 0), Parts.TOGGLE_COL["blue" if stage.toggle_on else "red"], 10)

## The nearest living boss within sight, for the health bar.
func boss_near() -> Node3D:
	if enemies == null:
		return null
	for e in enemies.get_children():
		if e.get("kind") == "boss" and e.alive and e.global_position.distance_to(hero.global_position) < 12.0:
			return e
	return null

func stop_play() -> void:
	if mode != "play":
		return
	if not _clear_keep:
		clear_i = -1        # leaving in the middle of a clear check calls it off
	mode = "edit"
	Sfx.music("")
	apply_theme(editor.area if editor != null else 0)
	checkpoint = null
	actors.queue_free()
	actors = null
	hero = null
	stage.end_play()
	play_ui.visible = false
	Ctl.clear()
	editor.set_active(true)

func _spawn_pickup(kind: String, pos: Vector3, rise := 0.0, variant := "") -> Node3D:
	var pk = preload("res://scripts/pickup.gd").new()
	pk.kind = kind
	pk.variant = variant
	pk.main = self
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
		Sfx.play("pickup")

## The other gate of the same pair (the next one round if there are more than two).
func rift_partner(gate: Node3D) -> Node3D:
	var same := []
	for a in actors.get_children():
		if a.get("kind") == "rift" and a.variant == gate.variant:
			same.append(a)
	if same.size() < 2:
		return null
	return same[(same.find(gate) + 1) % same.size()]

func _hero_in_cell(c: Vector3i) -> bool:
	var hp := hero.global_position
	return hp.x > c.x - 0.35 and hp.x < c.x + 1.35 and hp.z > c.z - 0.35 and hp.z < c.z + 1.35 and hp.y > c.y - hero.height() and hp.y < c.y + 1.0

## Power switch: for a few seconds every brick is a coin and every coin is a brick.
func press_switch() -> void:
	if switch_t > 0.0:
		switch_t = 8.0
		return
	switch_t = 8.0
	var bricks: Array = stage.find_part("brick")
	var coins := []
	for a in actors.get_children():
		if a.get("kind") == "coin" and not a.taken and a.rise <= 0.0:
			coins.append(a)
	for c: Vector3i in bricks:
		stage.set_cell(c, null)
		var pk := _spawn_pickup("coin", stage.center(c))
		pk.from_cell = c
		_sw_coins.append(pk)
	for pk in coins:
		var c: Vector3i = stage.cell_of(pk.global_position)
		if _hero_in_cell(c) or stage.solid_at(c):
			continue
		stage.set_cell(c, {"p": "brick", "r": 0})
		_sw_bricks.append(c)
		pk.taken = true
		pk.queue_free()
	_burst(hero.global_position + Vector3(0, 0.5, 0), Color(0.3, 0.5, 1.0), 14)
	play_ui.queue_redraw()

func _end_switch() -> void:
	for pk in _sw_coins:
		if is_instance_valid(pk) and not pk.taken:
			var c: Vector3i = pk.from_cell
			if not _hero_in_cell(c) and not stage.solid_at(c):
				stage.set_cell(c, {"p": "brick", "r": 0})
			pk.taken = true
			pk.queue_free()
	for c: Vector3i in _sw_bricks:
		if stage.part_at(c) == "brick":
			stage.set_cell(c, null)
			_spawn_pickup("coin", stage.center(c))
	_sw_coins.clear()
	_sw_bricks.clear()
	play_ui.queue_redraw()

## Power block: knocks out every enemy standing on the ground nearby.
func _on_power(c: Vector3i) -> void:
	if enemies == null:
		return
	for e in enemies.get_children():
		if e.alive and e.vy == 0.0 and e.global_position.distance_to(stage.center(c)) < 14.0:
			e.squash()

func _on_fire(pos: Vector3, dir: Vector3, shot: String, straight: bool) -> void:
	var f = preload("res://scripts/fireball.gd").new()
	f.stage = stage
	f.enemies = enemies
	f.kind = shot
	f.straight = straight
	f.vel = dir * 19.0 if straight else dir * 13.0 + Vector3(0, 1.5, 0)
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
			Sfx.play("sizzle", -10.0)
		"shatter":
			_burst(pos, Color(0.8, 0.95, 1.0), 14)
			Sfx.play("shatter")
		"pound":
			_burst(pos, Color(0.9, 0.9, 0.85), 10)
		"spark":
			_burst(pos, Color(1.0, 0.95, 0.5), 8)
		"power":
			_burst(pos, Color(1.0, 0.86, 0.2), 20)
			Sfx.play("powblock")
			if hero != null:
				hero.sfx("break")
		"door":
			_burst(pos, Color(0.95, 0.95, 0.95), 10)
		"rift":
			_burst(pos, Color(0.6, 0.9, 1.0), 12)
		"bump":
			_burst(pos + Vector3(0, -0.5, 0), Color(1, 1, 1), 4)
			Sfx.play("bump")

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
	p.mesh = MeshLib.block_mesh("stone")
	p.material_override = MeshLib._mat(col, 0.7)
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func _process(dt: float) -> void:
	if _turn_hint != null:
		var vs := get_viewport().get_visible_rect().size
		_turn_hint.visible = vs.y > vs.x * 1.1
	if mode != "play" or hero == null:
		return
	var cv := Ctl.get_cam()
	if cv.length() > 0.1 or Ctl.cam_delta.length() > 0.5:
		_cam_manual_t = 1.5
	_cam_manual_t = maxf(0.0, _cam_manual_t - dt)
	cam_yaw -= cv.x * dt * 2.6 + Ctl.cam_delta.x * 0.006
	cam_pitch = clampf(cam_pitch + cv.y * dt * 1.4 - Ctl.cam_delta.y * 0.004, -1.2, 0.15)
	Ctl.cam_delta = Vector2.ZERO
	if cam_chase and _cam_manual_t <= 0.0 and not hero.dead and hero.holder == null:
		# swing round behind the way the hero is running; slowly when he runs at the camera, so it never whips
		var hv := Vector3(hero.velocity.x, 0, hero.velocity.z)
		if hv.length() > 1.5:
			var behind := -PI / 2 + atan2(-hv.z, hv.x)
			var diff := angle_difference(cam_yaw, behind)
			var rate := 0.45 if absf(diff) > 2.3 else 1.7
			rate *= 0.4 + 0.6 * maxf(0.0, cos(diff))       # running sideways turns it gently, so you don't spin in circles
			cam_yaw += diff * (1.0 - exp(-rate * dt))
			cam_pitch = lerpf(cam_pitch, -0.42, 1.0 - exp(-0.6 * dt))
	_update_play_cam(minf(1.0, dt * 8.0))
	_fire_cannons(dt)
	if stage.area_at(hero.global_position) != world and not hero.dead:
		apply_theme(stage.area_at(hero.global_position))       # stepped through to the other world
	var bn := boss_near()
	Sfx.boss_music(bn != null)
	var bkey: float = -1.0 if bn == null else float(bn.hp)
	if bkey != _boss_shown:
		_boss_shown = bkey
		play_ui.queue_redraw()
	if switch_t > 0.0:
		var before := ceili(switch_t)
		switch_t -= dt
		if switch_t <= 0.0:
			_end_switch()
		elif ceili(switch_t) != before:
			play_ui.queue_redraw()
	if _clear_banner_t > 0.0:
		_clear_banner_t -= dt
		if _clear_banner_t <= 0.0 and play_ui.banner.begins_with("Clear check"):
			play_ui.banner = ""
			play_ui.queue_redraw()
	if _restart_t > 0.0:
		_restart_t -= dt
		if _restart_t <= 0.0 and clear_i >= 0:
			_clear_run()       # a clear check run is one life from its own start point
		elif _restart_t <= 0.0:
			var cp = checkpoint
			stop_play()
			start_play()
			if cp != null:
				checkpoint = cp
				hero.global_position = cp
				for a in actors.get_children():
					if a.get("kind") == "checkpoint" and a.global_position.distance_to(cp) < 1.0:
						a.set_flag(true)
				_update_play_cam(1.0)
	elif _win_t > 0.0:
		_win_t -= dt
		if _win_t <= 0.0:
			if clear_i >= 0:
				_clear_won()
			else:
				stop_play()

## Pinch or mouse wheel in play: closer or farther from the hero.
func zoom_play(factor: float) -> void:
	cam_dist = clampf(cam_dist * factor, 4.0, 24.0)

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
