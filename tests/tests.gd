extends Node
## End-to-end checks: builds stages with the editor, then plays them with a scripted hero.

const Demo = preload("res://scripts/demo.gd")
const MeshLib = preload("res://scripts/mesh_lib.gd")
const AutoBuild = preload("res://scripts/autobuild.gd")
var main: Node3D
var stage: Node3D
var ed: Node
var passed := 0
var failed := 0

func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  PASS  ", what)
	else:
		failed += 1
		print("  FAIL  ", what)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func go(w: Vector3) -> void:
	var v := Vector3(w.x, 0, w.z).rotated(Vector3.UP, -main.cam_yaw)
	Ctl.test_move = Vector2(v.x, v.z)

func tap(a: String, hold := 1) -> void:
	Ctl.press(a)
	await frames(hold)
	Ctl.release(a)

func put(c: Vector3i, p: String, extra := {}) -> void:
	var d := {"p": p, "r": 0}
	d.merge(extra, true)
	stage.set_cell(c, d)

func arena() -> void:
	if main.mode == "play":
		main.stop_play()
	stage.clear_all()
	for x in range(2, 21):
		for z in range(2, 13):
			put(Vector3i(x, 0, z), "ground")
	put(Vector3i(3, 1, 7), "start")
	stage.flush()

func play() -> CharacterBody3D:
	stage.flush()
	main.start_play()
	main._restart_t = -1.0
	Ctl.clear()
	await frames(12)
	return main.hero

func drop_at(h: CharacterBody3D, p: Vector3) -> void:
	h.global_position = p
	h.velocity = Vector3.ZERO

func run(m: Node3D) -> void:
	main = m
	stage = m.stage
	ed = m.editor
	Ctl.test_mode = true
	main.cam_chase = false      # the scripted moves are in fixed stage directions
	await frames(3)
	if OS.get_environment("ONLY") != "":
		for nm in OS.get_environment("ONLY").split(","):
			await call(nm)
		print("RESULT: %d passed, %d failed" % [passed, failed])
		get_tree().quit(0)
		return
	if OS.get_environment("SWEEP") != "":
		for lv in OS.get_environment("SWEEP").split(","):
			for sd in range(100, 112):
				if main.mode == "play":
					main.stop_play()
				var inf3: Dictionary = AutoBuild.build(stage, lv, sd)
				var uq := {}
				for k in inf3["chunks"]:
					uq[k] = true
				var hs := await bot_run(inf3["route"], 4500)
				print("SWEEP ", lv, " ", sd, " ", "WIN" if hs.won else "fail at %s" % str(hs.global_position.snapped(Vector3(0.1, 0.1, 0.1))), " kinds ", uq.size(), " ", inf3["chunks"])
				main.stop_play()
		get_tree().quit(0)
		return
	if OS.get_environment("CALIB") != "":
		Demo.flat(stage)
		for x in range(2, 46):
			for z in range(4, 12):
				put(Vector3i(x, 0, z), "ground")
		var hc := await play()
		for hold in [2, 4, 6, 8, 10, 12, 16]:
			drop_at(hc, Vector3(4.5, 1.0, 7.5))
			await frames(20)
			go(Vector3.RIGHT)
			await frames(25)
			var xa: float = hc.global_position.x
			var jm: Dictionary = await jump_and_measure(hc, hold)
			go(Vector3.ZERO)
			print("CAL hold ", hold, " dist ", snappedf(jm["x"] - xa, 0.01), " top ", snappedf(jm["top"] - 1.0, 0.01))
			await frames(30)
		get_tree().quit(0)
		return
	if OS.get_environment("SEEDS") != "":
		# list what each seed builds, to pick varied ones for the ready-made stages
		for lv in ["easy", "medium", "hard"]:
			for sd in range(100, 112):
				var inf2: Dictionary = AutoBuild.build(stage, lv, sd)
				var uniq := {}
				for k in inf2["chunks"]:
					uniq[k] = true
				print("SEED ", lv, " ", sd, " kinds ", uniq.size(), " n ", inf2["chunks"].size(), " ", inf2["chunks"])
		get_tree().quit(0)
		return
	if OS.get_environment("DBG_AUTO") != "":
		var parts := OS.get_environment("DBG_AUTO").split(",")
		var inf: Dictionary = AutoBuild.build(stage, parts[0], int(parts[1]))
		print(inf["spans"])
		_trace = true
		var hh := await bot_run(inf["route"], 1500)
		print("END ", hh.global_position, " dead ", hh.dead, " won ", hh.won)
		get_tree().quit(0)
		return
	print("== Editor ==")
	await t_editor()
	print("== Save and load ==")
	await t_save()
	print("== Moves ==")
	await t_moves()
	print("== Blocks ==")
	await t_blocks()
	print("== Items and enemies ==")
	await t_items()
	print("== Rift gates, keys, switches ==")
	await t_gizmos()
	print("== Shots, enemy rules, cannon, boss ==")
	await t_batch5()
	print("== Switch, hidden, cloud, falling, spike, bounce, conveyor, burner ==")
	await t_blocks7()
	print("== Spring, checkpoint, lift, ladder, updraft, icicle, stage rules ==")
	await t_gizmos8()
	print("== Flyer, shell, chaser, plant, thrower, big, winged, stacks ==")
	await t_enemies9()
	print("== Boss types, glide, shield, blink blocks, themes ==")
	await t_v10()
	print("== Seesaw, swinging claw, rail cart, glass tube ==")
	await t_v14()
	print("== Title and ready-made stages ==")
	await t_title()
	print("== Share codes and hero sounds ==")
	await t_share()
	print("== Beat it before you share it ==")
	await t_clear()
	print("== Wall panels ==")
	await t_walls()
	print("== Aurora's link and text size ==")
	await t_aurora()
	print("== Under world ==")
	await t_under()
	print("== Noct, Veil and Nova ==")
	await t_heroes3()
	print("== Bolt and Blade ==")
	await t_bolt_blade()
	print("== Puff hero ==")
	await t_puff()
	print("== Music ==")
	await t_music()
	print("== Classic 3D moves ==")
	await t_moves64()
	print("== Chase camera ==")
	await t_cam()
	print("== Water ==")
	await t_water()
	print("== Rails carry parts ==")
	await t_rails()
	print("== Auto build ==")
	await t_auto()
	print("== Sounds ==")
	await t_sounds()
	print("== Sample stage ==")
	await t_demo()
	print("== Terrain brush and snow slide ==")
	await t_terrain()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func t_editor() -> void:
	stage.clear_all()
	ed.part = "stone"
	ed._group = []
	ok(ed.place(Vector3i(5, 1, 5)), "place a block")
	ed._commit()
	ok(stage.part_at(Vector3i(5, 1, 5)) == "stone", "block is in the stage")
	ed._group = []
	ok(not ed.place(Vector3i(5, 1, 5)), "can't place into a taken square")
	ed._commit()
	ed.select_cell(Vector3i(5, 1, 5))
	ok(ed.stretch(0, 1) and ed.stretch(0, 1), "Size + makes it longer")
	ok(stage.part_at(Vector3i(7, 1, 5)) == "stone" and ed.sel["s"] == Vector3i(3, 1, 1), "length is now 3 blocks")
	ok(ed.move_sel(Vector3i(0, 1, 0)), "Y arrow moves it up")
	ok(stage.part_at(Vector3i(6, 2, 5)) == "stone" and stage.part_at(Vector3i(6, 1, 5)) == "", "all 3 blocks moved up one")
	ok(ed.move_sel(Vector3i(0, 0, 1)) and stage.part_at(Vector3i(7, 2, 6)) == "stone", "Z arrow moves it in depth")
	ok(ed.stretch(0, -1) and stage.part_at(Vector3i(7, 2, 6)) == "", "Size - makes it shorter")
	put(Vector3i(4, 2, 6), "brick")
	ok(not ed.move_sel(Vector3i(-1, 0, 0)), "move is refused when something is in the way")
	ed.undo()
	ok(stage.part_at(Vector3i(7, 2, 6)) == "stone", "undo brings the block back")
	ed.part = "start"
	ed._group = []
	ed.place(Vector3i(2, 1, 2))
	ed.place(Vector3i(9, 1, 9))
	ed._commit()
	ok(stage.find_part("start").size() == 1, "only one start pad at a time")
	# drawing ramps by dragging
	stage.clear_all()
	ed.part = "slope"
	ed._group = []
	ed.draw_ramp(Vector3i(5, 1, 5), 0, 4)
	ed._commit()
	ok(stage.part_at(Vector3i(5, 1, 5)) == "slope" and stage.part_at(Vector3i(8, 4, 5)) == "slope", "dragging a steep slope draws a ramp: 4 long, 4 high")
	ok(stage.part_at(Vector3i(8, 1, 5)) == "ground" and stage.part_at(Vector3i(8, 3, 5)) == "ground" and stage.part_at(Vector3i(6, 1, 5)) == "ground", "the ramp is filled in with ground underneath")
	ed.undo()
	ok(stage.cells.is_empty(), "one undo takes the whole ramp back")
	ed.part = "gslope"
	ed._group = []
	ed.draw_ramp(Vector3i(5, 1, 5), 1, 6)
	ok(stage.part_at(Vector3i(5, 3, 10)) == "gslope" and stage.cells[Vector3i(5, 3, 10)].get("c", "") == "hi" and stage.cells[Vector3i(5, 3, 9)].get("c", "") == "" and stage.cells[Vector3i(5, 1, 5)]["r"] == 1, "a gentle slope rises one block every two: 6 long, 3 high, turned the way you drag")
	ed.draw_ramp(Vector3i(5, 1, 5), 1, 2)
	ed._commit()
	ok(stage.cells.size() == 2, "dragging back makes the ramp shorter again (%d parts)" % stage.cells.size())
	ed.last_shape = {"o": Vector3i(5, 1, 5), "s": Vector3i(1, 1, 2)}
	ed._set_tool("move")
	ok(ed.sel != null and ed.sel["s"] == Vector3i(1, 1, 2), "pressing Move picks up the shape you just drew")
	ok(ed.move_sel(Vector3i(0, 2, 0)) and stage.part_at(Vector3i(5, 3, 6)) == "gslope", "and the arrows move the whole shape")
	ed._set_tool("build")
	ed.last_shape = null
	stage.clear_all()
	ed.part = "slope"
	ed.turn = 0
	ed._turn()
	ok(ed.turn == 1, "Turn rotates the next slope")
	ed.part = "box"
	ed._turn()
	ok(ed.variant["box"] == "grow", "Turn on a spark box changes what it gives")
	ed.part = "door"
	ed._turn()
	ok(ed.variant["door"] == "spade", "Turn on a key door changes its suit")
	ed.variant["door"] = "heart"
	ed.variant["box"] = "coin"
	# extrude, scale and the parts limit
	stage.clear_all()
	for x in range(4, 8):
		for z in range(4, 7):
			put(Vector3i(x, 0, z), "ground")
	put(Vector3i(9, 0, 4), "ground")
	ok(ed.extrude(Vector3i(5, 0, 5), Vector3i.UP) == 12, "Extrude pulls the whole flat patch up one block (12 blocks)")
	ok(stage.part_at(Vector3i(7, 1, 6)) == "ground" and stage.part_at(Vector3i(9, 1, 4)) == "", "only the touching area is extruded")
	ok(ed.extrude(Vector3i(7, 1, 5), Vector3i(1, 0, 0)) == 6 and stage.part_at(Vector3i(8, 1, 4)) == "ground" and stage.part_at(Vector3i(8, 0, 6)) == "ground", "Extrude also works sideways (the whole 3 x 2 wall face)")
	ed.undo()
	ok(stage.part_at(Vector3i(8, 1, 4)) == "", "undo takes an extrude back in one step")
	put(Vector3i(20, 3, 20), "stone")
	ed.select_cell(Vector3i(20, 3, 20))
	ok(ed.scale_sel(1) and ed.sel["s"] == Vector3i(2, 2, 2) and stage.part_at(Vector3i(21, 4, 21)) == "stone", "Scale + grows the shape on all three sides")
	ok(ed.scale_sel(-1) and ed.sel["s"] == Vector3i.ONE and stage.part_at(Vector3i(21, 4, 21)) == "", "Scale - shrinks it back")
	ed.sel = null
	stage.clear_all()
	for i in Parts.LIMIT_TOTAL:
		put(Vector3i(i % 48, 5 + (i / 1536), (i / 48) % 32), "stone")
	ok(stage.count_parts() == Parts.LIMIT_TOTAL, "stage holds %d parts" % Parts.LIMIT_TOTAL)
	ed.part = "stone"
	ed._group = []
	ok(not ed.place(Vector3i(0, 0, 0)), "placing past the part limit is refused")
	ed._commit()
	ed._update_count()
	ok(ed._count_lbl.text.contains("%d / %d" % [Parts.LIMIT_TOTAL, Parts.LIMIT_TOTAL]), "the counter shows the limit is reached")
	stage.clear_all()
	for x in 5:
		for y in 5:
			for z in 5:
				put(Vector3i(10 + x, 2 + y, 10 + z), "stone")
	stage.flush()
	ok(stage.drawn_blocks == 98, "blocks buried inside a solid shape are not drawn (%d drawn of 125)" % stage.drawn_blocks)
	stage.clear_all()
	ed.part = "grub"
	ed._group = []
	var placed := 0
	for i in Parts.LIMIT_ENEMIES + 5:
		if ed.place(Vector3i(i % 40, 1, i / 40)):
			placed += 1
	ed._commit()
	ok(placed == Parts.LIMIT_ENEMIES, "enemy limit holds at %d" % Parts.LIMIT_ENEMIES)
	# picking through the camera, in all three views
	stage.clear_all()
	put(Vector3i(13, 0, 13), "stone")
	stage.flush()
	ed.part = "stone"
	ed.view = 0
	ed.layer = 0
	ed.focus = Vector3(13, 1, 13)
	ed._update_camera()
	var sp: Vector2 = ed.cam.unproject_position(Vector3(13.5, 1.0, 13.5))
	var pk: Dictionary = ed.pick(sp)
	ok(pk.get("hit", false) and pk["cell"] == Vector3i(13, 0, 13) and pk["place"] == Vector3i(13, 1, 13), "angled view: tapping a block top places on top of it")
	sp = ed.cam.unproject_position(Vector3(16.5, 0.0, 15.5))
	pk = ed.pick(sp)
	ok(pk.get("place") == Vector3i(16, 0, 15), "angled view: tapping open space lands on the height grid")
	ed.view = 1
	ed.layer = 3
	ed._update_camera()
	pk = ed.pick(ed.cam.unproject_position(Vector3(10.5, 3.0, 9.5)))
	ok(pk.get("place") == Vector3i(10, 3, 9), "top view: places at the chosen height")
	ed.view = 2
	ed.depth = 8
	ed._update_camera()
	pk = ed.pick(ed.cam.unproject_position(Vector3(12.5, 4.5, 8.5)))
	ok(pk.get("place") == Vector3i(12, 4, 8), "side view: places at the chosen depth")
	ed.view = 0
	ed.layer = 1
	var r: Dictionary = stage.raycast(Vector3(13.5, 9, 13.5), Vector3.DOWN)
	ok(not r.is_empty() and r["cell"] == Vector3i(13, 0, 13) and r["normal"] == Vector3i.UP, "ray finds the right block and face")
	await frames(1)

func t_save() -> void:
	Demo.build(stage)
	var a := JSON.stringify(stage.to_data())
	ok(stage.save_file("user://stages/test.json"), "stage saves")
	stage.clear_all()
	ok(stage.cells.is_empty(), "stage cleared")
	ok(stage.load_file("user://stages/test.json"), "stage loads")
	var da: Array = JSON.parse_string(a)["cells"]
	var db: Array = stage.to_data()["cells"]
	da.sort()
	db.sort()
	ok(JSON.stringify(da) == JSON.stringify(JSON.parse_string(JSON.stringify(db))), "loaded stage matches what was saved (%d parts)" % db.size())
	await frames(1)

func t_moves() -> void:
	arena()
	var h := await play()
	ok(h.is_on_floor() and absf(h.global_position.y - 1.0) < 0.05, "hero stands on the ground")
	var x0 := h.global_position.x
	go(Vector3.RIGHT)
	await frames(60)
	ok(h.global_position.x - x0 > 5.0, "runs forward (%.1f blocks in 1 s)" % (h.global_position.x - x0))
	go(Vector3.BACK)
	var z0 := h.global_position.z
	await frames(30)
	ok(h.global_position.z - z0 > 2.0, "runs sideways in depth (free 3D movement)")
	go(Vector3.ZERO)
	await frames(20)
	var top := h.global_position.y
	Ctl.press("jump")
	for i in 40:
		await frames(1)
		top = maxf(top, h.global_position.y)
	Ctl.release("jump")
	ok(top > 3.2 and top < 3.7, "full jump clears 2 blocks (peak %.2f)" % (top - 1.0))
	await frames(30)
	top = h.global_position.y
	await tap("jump", 2)
	for i in 40:
		await frames(1)
		top = maxf(top, h.global_position.y)
	ok(top < 2.6, "a quick tap makes a short hop (peak %.2f)" % (top - 1.0))
	await frames(20)
	top = 0.0
	await tap("twirl", 2)
	var air := 0
	for i in 120:
		await frames(1)
		top = maxf(top, h.global_position.y)
		if not h.is_on_floor():
			air += 1
	ok(top > 4.0, "twirl jump goes higher (peak %.2f)" % (top - 1.0))
	ok(air > 60, "twirl floats down slowly (%d frames in the air)" % air)
	main.stop_play()
	# wall jump between two pillars
	arena()
	for y in range(1, 10):
		for z in range(6, 9):
			put(Vector3i(6, y, z), "stone")
			put(Vector3i(9, y, z), "stone")
	stage.set_cell(Vector3i(3, 1, 7), null)
	put(Vector3i(7, 1, 7), "start")
	h = await play()
	var dir := 1.0
	top = 0.0
	await tap("jump", 6)
	for i in 300:
		go(Vector3(dir, 0, 0))
		await frames(1)
		top = maxf(top, h.global_position.y)
		if h.is_on_wall_only() and h.velocity.y < 3.0:
			Ctl.press("jump")
			await frames(1)
			Ctl.release("jump")
			dir = -dir
	ok(top > 6.0, "wall jumps climb between two walls (reached height %.1f)" % top)
	main.stop_play()
	# slope
	arena()
	put(Vector3i(8, 1, 7), "slope")
	for x in range(9, 14):
		put(Vector3i(x, 1, 7), "ground")
	h = await play()
	go(Vector3.RIGHT)
	await frames(75)
	go(Vector3.ZERO)
	await frames(10)
	ok(absf(h.global_position.y - 2.0) < 0.06 and h.global_position.x > 9.0, "walks up a slope onto the higher ground")
	main.stop_play()
	# gentle slope
	arena()
	put(Vector3i(7, 1, 7), "gslope")
	put(Vector3i(8, 1, 7), "gslope", {"c": "hi"})
	for x in range(9, 14):
		put(Vector3i(x, 1, 7), "ground")
	ok(absf(stage.floor_below(Vector3(7.5, 3.0, 7.5)) - 1.25) < 0.01 and absf(stage.floor_below(Vector3(8.5, 3.0, 7.5)) - 1.75) < 0.01, "a gentle slope is half as steep (two pieces to climb one block)")
	h = await play()
	go(Vector3.RIGHT)
	await frames(80)
	go(Vector3.ZERO)
	await frames(10)
	ok(absf(h.global_position.y - 2.0) < 0.06 and h.global_position.x > 9.0, "walks up a gentle slope onto the higher ground")
	main.stop_play()
	# ice
	arena()
	h = await play()
	go(Vector3.RIGHT)
	await frames(40)
	go(Vector3.ZERO)
	var xs := h.global_position.x
	await frames(60)
	var slide_ground := h.global_position.x - xs
	main.stop_play()
	arena()
	for x in range(2, 21):
		put(Vector3i(x, 0, 7), "ice")
	h = await play()
	go(Vector3.RIGHT)
	await frames(90)
	go(Vector3.ZERO)
	xs = h.global_position.x
	await frames(60)
	var slide_ice := h.global_position.x - xs
	ok(slide_ice > slide_ground + 1.5, "ice is slippery (slides %.1f blocks, ground %.1f)" % [slide_ice, slide_ground])
	main.stop_play()
	# falling off
	arena()
	h = await play()
	go(Vector3.LEFT)
	var fell := false
	for i in 150:
		await frames(1)
		if h.dead:
			fell = true
			break
	ok(fell, "falling off the stage loses the try")
	main.stop_play()

func t_blocks() -> void:
	arena()
	put(Vector3i(3, 4, 7), "brick")
	put(Vector3i(8, 4, 7), "box", {"c": "coin"})
	put(Vector3i(12, 4, 7), "box", {"c": "grow"})
	put(Vector3i(16, 1, 7), "brick")
	put(Vector3i(16, 2, 7), "brick")
	put(Vector3i(18, 1, 7), "stone")
	var h := await play()
	await tap("jump", 20)
	await frames(40)
	ok(stage.part_at(Vector3i(3, 4, 7)) == "brick", "small hero only bumps a brick")
	h.set_power(1)
	await tap("jump", 20)
	await frames(40)
	ok(stage.part_at(Vector3i(3, 4, 7)) == "", "grown hero breaks a brick from below")
	h.set_power(0)
	drop_at(h, Vector3(8.5, 1.0, 7.5))
	await frames(5)
	await tap("jump", 20)
	await frames(40)
	ok(h.coins == 1 and stage.grid[Vector3i(8, 4, 7)].get("used", false), "spark box gives a coin and is used up")
	await tap("jump", 20)
	await frames(40)
	ok(h.coins == 1, "a used box gives nothing more")
	drop_at(h, Vector3(12.5, 1.0, 7.5))
	await frames(5)
	await tap("jump", 20)
	await frames(50)
	var found := false
	for a in main.actors.get_children():
		if a.get("kind") == "grow":
			found = true
			drop_at(h, a.global_position + Vector3(0, 0.3, 0))
	await frames(10)
	ok(found and h.power == 1, "spark box releases a growth crystal and taking it makes the hero grow")
	drop_at(h, Vector3(16.5, 6.0, 7.5))
	await frames(3)
	await tap("pound", 2)
	await frames(60)
	ok(stage.part_at(Vector3i(16, 2, 7)) == "" and stage.part_at(Vector3i(16, 1, 7)) == "", "ground pound smashes down through a stack of bricks")
	ok(h.is_on_floor() and absf(h.global_position.y - 1.0) < 0.05, "and lands on the ground below")
	drop_at(h, Vector3(18.5, 5.0, 7.5))
	await frames(3)
	await tap("pound", 2)
	await frames(60)
	ok(stage.part_at(Vector3i(18, 1, 7)) == "stone", "hard blocks do not break")
	main.stop_play()
	ok(stage.part_at(Vector3i(3, 4, 7)) == "brick" and not stage.cells[Vector3i(8, 4, 7)].get("used", false), "back in the editor the stage is restored as designed")

func t_items() -> void:
	arena()
	put(Vector3i(6, 1, 7), "coin")
	put(Vector3i(9, 1, 7), "ice")
	put(Vector3i(12, 1, 7), "fcoin")
	var h := await play()
	go(Vector3.RIGHT)
	await frames(40)
	go(Vector3.ZERO)
	ok(h.coins == 1, "walking through a coin collects it")
	drop_at(h, Vector3(5.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(5)
	await tap("fire", 2)
	await frames(60)
	ok(stage.part_at(Vector3i(9, 1, 7)) == "ice", "no fire without the ember core")
	h.set_power(2)
	await tap("fire", 2)
	await frames(60)
	ok(stage.part_at(Vector3i(9, 1, 7)) == "", "ember shot melts an ice block")
	await tap("fire", 2)
	await frames(70)
	ok(stage.part_at(Vector3i(12, 1, 7)) == "", "ember shot melts a frozen coin")
	go(Vector3.RIGHT)
	await frames(80)
	go(Vector3.ZERO)
	ok(h.coins == 2, "the thawed coin can be collected")
	main.stop_play()
	# enemies
	arena()
	put(Vector3i(8, 1, 7), "grub", {"r": 1})
	put(Vector3i(14, 1, 5), "bramble", {"r": 1})
	h = await play()
	var grub: Node3D = null
	var bramble: Node3D = null
	for e in main.enemies.get_children():
		if e.kind == "grub": grub = e
		else: bramble = e
	var gz := grub.global_position.z
	await frames(60)
	ok(absf(grub.global_position.z - gz) > 0.8, "grub walks on its own (moved %.2f)" % absf(grub.global_position.z - gz))
	await frames(400)
	ok(grub.global_position.z > 2.0 and grub.global_position.z < 13.0 and absf(grub.global_position.y - 1.0) < 0.01, "grub turns round at the edge and never falls off")
	drop_at(h, grub.global_position + Vector3(0, 3.0, 0))
	await frames(40)
	ok(not is_instance_valid(grub) or not grub.alive, "stomping a grub defeats it")
	ok(not h.dead and h.power == 0, "and the hero is unharmed")
	h.set_power(1)
	drop_at(h, bramble.global_position + Vector3(0, 3.0, 0))
	await frames(40)
	ok(h.power == 0 and bramble.alive and not h.dead, "landing on a bramble hurts (grown hero shrinks)")
	await frames(110)
	drop_at(h, bramble.global_position + Vector3(0, 3.5, 0))
	await frames(3)
	await tap("twirl", 2)
	var bounced := false
	for i in 150:
		await frames(1)
		if not bounced:      # steer to stay over the moving bramble, as a player would
			h.global_position.x = bramble.global_position.x
			h.global_position.z = bramble.global_position.z
		if h.velocity.y > 8.0:
			bounced = true
	ok(bounced and not h.dead and h.power == 0 and bramble.alive, "a twirl bounces off a bramble with no damage")
	h.invuln = 0.0
	drop_at(h, Vector3(3.5, 1.0, 7.5))
	await frames(20)
	drop_at(h, bramble.global_position + Vector3(0.5, 0.0, 0))
	await frames(6)
	ok(h.dead, "touching a bramble from the side as small hero loses the try")
	main.stop_play()
	arena()
	put(Vector3i(9, 1, 7), "bramble", {"r": 1})
	put(Vector3i(8, 1, 8), "stone")
	put(Vector3i(8, 1, 6), "stone")
	put(Vector3i(10, 1, 8), "stone")
	put(Vector3i(10, 1, 6), "stone")
	put(Vector3i(9, 1, 8), "stone")
	put(Vector3i(9, 1, 6), "stone")
	put(Vector3i(15, 1, 7), "goal")
	h = await play()
	h.set_power(2)
	h.facing = 0.0
	await frames(3)
	await tap("fire", 2)
	await frames(60)
	ok(main.enemies.get_child_count() == 0, "ember shot burns an enemy")
	go(Vector3.RIGHT)
	await frames(140)
	ok(h.won, "reaching the goal beacon clears the stage")
	await frames(10)
	main.stop_play()

func t_gizmos() -> void:
	arena()
	put(Vector3i(6, 1, 7), "rift", {"c": "A"})
	put(Vector3i(17, 1, 4), "rift", {"c": "A"})
	put(Vector3i(10, 1, 7), "rift", {"c": "B"})
	var h := await play()
	go(Vector3.RIGHT)
	var jumped := false
	for i in 60:
		await frames(1)
		if h.global_position.x > 15.0:
			jumped = true
			break
	go(Vector3.ZERO)
	ok(jumped and absf(h.global_position.z - 4.5) < 0.6, "walking into a rift gate comes out at its partner")
	await frames(30)
	ok(h.global_position.x > 15.0, "and does not bounce straight back")
	go(Vector3.RIGHT)
	await frames(30)
	go(Vector3.LEFT)
	var back := false
	for i in 90:
		await frames(1)
		if h.global_position.x < 9.0:
			back = true
			break
	go(Vector3.ZERO)
	ok(back and absf(h.global_position.z - 7.5) < 0.6, "the gate works both ways")
	drop_at(h, Vector3(9.0, 1.0, 7.5))
	go(Vector3.RIGHT)
	await frames(40)
	go(Vector3.ZERO)
	ok(h.global_position.x > 10.5 and h.global_position.x < 15.0, "a gate with no partner does nothing")
	main.stop_play()
	# keys and doors
	arena()
	for z in range(2, 13):
		for y in range(1, 4):
			if not (z == 7 and y < 3):
				put(Vector3i(8, y, z), "stone")
	put(Vector3i(8, 1, 7), "door", {"c": "heart"})
	put(Vector3i(8, 2, 7), "door", {"c": "heart"})
	put(Vector3i(5, 1, 5), "key", {"c": "spade"})
	put(Vector3i(5, 1, 9), "key", {"c": "heart"})
	h = await play()
	go(Vector3.RIGHT)
	await frames(60)
	ok(h.global_position.x < 8.0 and stage.part_at(Vector3i(8, 1, 7)) == "door", "a key door blocks the way without a key")
	go(Vector3.ZERO)
	drop_at(h, Vector3(5.5, 1.0, 5.5))
	await frames(6)
	ok(int(h.keys.get("spade", 0)) == 1, "picking up a key holds it")
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	go(Vector3.RIGHT)
	await frames(40)
	ok(stage.part_at(Vector3i(8, 1, 7)) == "door" and int(h.keys.get("spade", 0)) == 1, "the wrong suit key does not open the door")
	go(Vector3.ZERO)
	drop_at(h, Vector3(5.5, 1.0, 9.5))
	await frames(6)
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	go(Vector3.RIGHT)
	await frames(60)
	go(Vector3.ZERO)
	ok(stage.part_at(Vector3i(8, 1, 7)) == "" and stage.part_at(Vector3i(8, 2, 7)) == "", "the matching key opens the whole door")
	ok(not h.keys.has("heart") and h.global_position.x > 9.0, "the key is used up and the hero walks through")
	main.stop_play()
	ok(stage.part_at(Vector3i(8, 1, 7)) == "door", "the door is back when you return to the editor")
	# power switch
	arena()
	put(Vector3i(6, 1, 7), "pswitch")
	put(Vector3i(10, 1, 7), "brick")
	put(Vector3i(10, 2, 7), "brick")
	put(Vector3i(13, 1, 7), "coin")
	h = await play()
	drop_at(h, Vector3(6.5, 2.5, 7.5))
	await frames(30)
	ok(main.switch_t > 0.0, "landing on the power switch presses it")
	ok(stage.part_at(Vector3i(10, 1, 7)) == "" and stage.part_at(Vector3i(13, 1, 7)) == "brick", "bricks turn into coins and coins into bricks")
	drop_at(h, Vector3(9.0, 1.0, 7.5))
	go(Vector3.RIGHT)
	await frames(25)
	go(Vector3.ZERO)
	ok(h.coins == 1 and h.global_position.x > 10.0, "the hero walks through the old brick wall and collects it as coins")
	drop_at(h, Vector3(4.5, 1.0, 4.5))
	main.switch_t = 0.2
	await frames(20)
	ok(stage.part_at(Vector3i(10, 2, 7)) == "brick" and stage.part_at(Vector3i(10, 1, 7)) == "" and stage.part_at(Vector3i(13, 1, 7)) != "brick", "when the switch runs out everything turns back, minus what was collected")
	main.stop_play()
	# power block
	arena()
	put(Vector3i(6, 4, 7), "powblock")
	put(Vector3i(10, 1, 5), "grub", {"r": 1})
	put(Vector3i(14, 1, 9), "bramble", {"r": 1})
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	await frames(5)
	await tap("jump", 20)
	await frames(50)
	ok(stage.part_at(Vector3i(6, 4, 7)) == "" and main.enemies.get_child_count() == 0, "hitting the power block knocks out every enemy on the ground")
	main.stop_play()

func pen(c: Vector3i) -> void:      # keeps a walker in one square so tests can aim at it
	for d in [Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		put(c + d, "stone")

func foe(k: String) -> Node3D:
	for e in main.enemies.get_children():
		if e.kind == k:
			return e
	return null

func shot() -> Node3D:
	for a in main.actors.get_children():
		if a.get("bounces") != null:
			return a
	return null

func stomp(h: CharacterBody3D, e: Node3D, up := 2.5) -> void:
	drop_at(h, e.global_position + Vector3(0, up, 0))
	for i in 60:
		await frames(1)
		if h.velocity.y > 6.0 or h.dead or not is_instance_valid(e):
			break
		h.global_position.x = e.global_position.x
		h.global_position.z = e.global_position.z

func t_batch5() -> void:
	arena()
	put(Vector3i(9, 1, 7), "grub", {"r": 1})
	pen(Vector3i(9, 1, 7))
	put(Vector3i(6, 4, 4), "box", {"c": "frost"})
	var h := await play()
	drop_at(h, Vector3(6.5, 1.0, 4.5))
	await frames(5)
	await tap("jump", 20)
	await frames(50)
	var got := false
	for a in main.actors.get_children():
		if a.get("kind") == "frost":
			got = true
			drop_at(h, a.global_position + Vector3(0, 0.3, 0))
	await frames(10)
	ok(got and h.power == 3, "a spark box can hold a frost canister, and it gives the frost power")
	drop_at(h, Vector3(5.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(6)
	await tap("fire", 2)
	await frames(3)
	var s1 := shot()
	ok(s1 != null and not s1.straight and s1.kind == "frost", "a quick tap fires a bouncing frost shot")
	await frames(45)
	var g := foe("grub")
	ok(g != null and g.alive and g.frozen_t > 0.0, "the frost shot freezes the enemy in place")
	drop_at(h, g.global_position + Vector3(0.6, 0.0, 0))
	await frames(8)
	ok(not h.dead and h.power == 3, "a frozen enemy is safe to touch")
	await stomp(h, g)
	await frames(6)
	ok(not is_instance_valid(g) or not g.alive, "stomping a frozen enemy shatters it")
	h.invuln = 0.0
	h.hurt(h.global_position + Vector3(1, 0, 0))
	ok(h.power == 1, "getting hit with a shot power drops the hero to grown, not small")
	await frames(120)
	h.set_power(2)
	drop_at(h, Vector3(3.5, 1.0, 10.5))
	h.facing = 0.0
	await frames(6)
	Ctl.press("fire")
	await frames(36)
	ok(h.charge >= h.CHARGE_TIME, "holding Fire charges the shot")
	Ctl.release("fire")
	await frames(3)
	var s2 := shot()
	var y0 := s2.global_position.y if s2 != null else -1.0
	await frames(12)
	ok(s2 != null and s2.straight and is_instance_valid(s2) and absf(s2.global_position.y - y0) < 0.01 and s2.global_position.x > 6.0, "a charged shot flies straight and level")
	main.stop_play()
	# scrap bot rebuilds, iron cap is fireproof
	arena()
	put(Vector3i(9, 1, 7), "scrapbot", {"r": 1})
	pen(Vector3i(9, 1, 7))
	put(Vector3i(9, 1, 4), "ironcap", {"r": 1})
	pen(Vector3i(9, 1, 4))
	h = await play()
	var sb := foe("scrapbot")
	var ic := foe("ironcap")
	await stomp(h, sb)
	await frames(4)
	ok(sb.alive and sb.down_t > 0.0 and not h.dead, "stomping a scrap bot only knocks it into a heap")
	drop_at(h, Vector3(4.5, 1.0, 10.5))
	await frames(270)
	ok(sb.alive and sb.down_t <= 0.0, "the scrap bot rebuilds itself after a few seconds")
	h.set_power(2)
	drop_at(h, Vector3(5.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(6)
	await tap("fire", 2)
	await frames(45)
	ok(sb.alive and sb.down_t > 0.0, "an ember shot also only knocks it down")
	drop_at(h, sb.global_position + Vector3(0, 4.0, 0))
	await frames(3)
	await tap("pound", 2)
	await frames(40)
	ok(not is_instance_valid(sb) or not sb.alive, "a ground pound finishes a scrap bot for good")
	drop_at(h, Vector3(5.5, 1.0, 4.5))
	h.facing = 0.0
	await frames(10)
	await tap("fire", 2)
	await frames(45)
	ok(ic.alive and ic.frozen_t <= 0.0, "the iron cap is fireproof")
	await stomp(h, ic)
	await frames(6)
	ok(not is_instance_valid(ic) or not ic.alive, "but a stomp defeats it")
	main.stop_play()
	# cannon
	arena()
	put(Vector3i(6, 1, 7), "cannon", {"r": 0})
	put(Vector3i(3, 1, 7), "start")
	h = await play()
	drop_at(h, Vector3(12.5, 1.0, 7.5))
	h.set_power(1)
	var hit := false
	for i in 420:
		await frames(1)
		if h.power == 0:
			hit = true
			break
	ok(hit and not h.dead, "a cannon fires along its aim and its ball hurts")
	h.invuln = 0.0
	drop_at(h, Vector3(12.5, 1.0, 3.5))
	await frames(260)
	ok(h.power == 0 and not h.dead, "standing out of the line of fire is safe")
	main.stop_play()
	# mech boss
	arena()
	put(Vector3i(10, 1, 7), "boss", {"r": 2})
	h = await play()
	var b := foe("boss")
	var bx := b.global_position.x
	await frames(90)
	ok(b.global_position.x < bx - 1.0, "the mech boss walks toward the hero")
	ok(main.boss_near() == b, "its health bar shows when it is close")
	h.set_power(2)
	h.facing = 0.0
	await tap("fire", 2)
	await frames(50)
	ok(is_equal_approx(b.hp, 2.5), "an ember shot takes half a point off the boss (%.1f left)" % b.hp)
	await frames(30)
	for i in 3:
		if is_instance_valid(b) and b.alive:
			h.invuln = 0.0
			await stomp(h, b, 4.6)
			drop_at(h, Vector3(3.5, 1.0, 3.5))
			await frames(75)
	ok(not is_instance_valid(b) or not b.alive, "three stomps on the head defeat the boss")
	ok(not h.dead, "and the hero survives the fight")
	main.stop_play()

func t_blocks7() -> void:
	# on/off switch
	arena()
	put(Vector3i(8, 1, 7), "tblock", {"c": "red"})
	put(Vector3i(10, 1, 7), "tblock", {"c": "blue"})
	put(Vector3i(6, 3, 7), "toggle")
	put(Vector3i(5, 1, 4), "toggle")
	var h := await play()
	ok(stage.solid_at(Vector3i(8, 1, 7)) and not stage.solid_at(Vector3i(10, 1, 7)), "red switch blocks start solid, blue ones start as outlines")
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	await frames(5)
	await tap("jump", 25)
	await frames(20)
	ok(stage.toggle_on and not stage.solid_at(Vector3i(8, 1, 7)) and stage.solid_at(Vector3i(10, 1, 7)), "hitting the on/off switch swaps them")
	h.set_power(2)
	drop_at(h, Vector3(3.5, 1.0, 4.5))
	h.facing = 0.0
	await frames(30)
	await tap("fire", 2)
	await frames(30)
	ok(not stage.toggle_on, "a shot flips the switch back")
	main.stop_play()
	ok(stage.cells[Vector3i(10, 1, 7)]["p"] == "tblock", "the design is untouched after playing")
	# hidden block
	arena()
	put(Vector3i(6, 3, 7), "hidden")
	h = await play()
	drop_at(h, Vector3(6.5, 5.5, 7.5))
	await frames(60)
	ok(stage.part_at(Vector3i(6, 3, 7)) == "hidden" and h.global_position.y < 1.2, "you fall straight through a hidden block from above")
	await tap("jump", 25)
	await frames(20)
	ok(stage.part_at(Vector3i(6, 3, 7)) == "box" and h.coins == 1, "hitting it from below makes it appear and gives a coin")
	main.stop_play()
	# cloud block
	arena()
	put(Vector3i(6, 2, 7), "cloud")
	put(Vector3i(7, 2, 7), "cloud")
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	await frames(5)
	await tap("jump", 26)
	await frames(50)
	ok(absf(h.global_position.y - 3.0) < 0.06 and h.is_on_floor(), "jump up through a cloud block and land on top (height %.2f)" % h.global_position.y)
	go(Vector3.RIGHT)
	await frames(8)
	go(Vector3.ZERO)
	await frames(5)
	ok(absf(h.global_position.y - 3.0) < 0.06, "and walk along the cloud")
	main.stop_play()
	# falling block
	arena()
	put(Vector3i(8, 3, 7), "falling")
	h = await play()
	drop_at(h, Vector3(8.5, 4.05, 7.5))
	await frames(12)
	ok(stage.part_at(Vector3i(8, 3, 7)) == "falling", "a falling block holds for a moment")
	await frames(50)
	ok(stage.part_at(Vector3i(8, 3, 7)) == "" and h.global_position.y < 2.0, "then it drops away under the hero")
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	await frames(250)
	ok(stage.part_at(Vector3i(8, 3, 7)) == "falling", "and comes back a few seconds later")
	main.stop_play()
	# spikes, bounce block, conveyor, burner
	arena()
	put(Vector3i(8, 0, 4), "spikes")
	put(Vector3i(8, 0, 7), "bouncer")
	for x in range(12, 18):
		put(Vector3i(x, 0, 10), "conveyor")
	put(Vector3i(5, 0, 10), "burner")
	h = await play()
	h.set_power(1)
	drop_at(h, Vector3(8.5, 1.3, 4.5))
	await frames(30)
	ok(h.power == 0 and not h.dead, "a spike block hurts")
	await frames(110)
	drop_at(h, Vector3(8.5, 1.5, 7.5))
	var top := 0.0
	for i in 70:
		await frames(1)
		top = maxf(top, h.global_position.y)
	ok(top > 2.5 and top < 3.5, "a bounce block throws the hero up (to %.1f)" % top)
	drop_at(h, Vector3(8.5, 1.5, 7.5))
	Ctl.press("jump")
	top = 0.0
	for i in 90:
		await frames(1)
		top = maxf(top, h.global_position.y)
	Ctl.release("jump")
	ok(top > 5.0, "holding Jump bounces much higher (to %.1f)" % top)
	drop_at(h, Vector3(12.5, 1.05, 10.5))
	await frames(60)
	ok(h.global_position.x > 14.8, "a conveyor carries the hero along (to x %.1f)" % h.global_position.x)
	h.set_power(1)
	h.invuln = 0.0
	while main.burner_on() or fmod(main.play_t, 3.0) > 0.5:
		await frames(1)
	drop_at(h, Vector3(5.5, 1.05, 10.5))
	await frames(40)
	ok(h.power == 1, "a burner is safe while its flame is off")
	await frames(70)
	ok(h.power == 0, "and burns when the flame comes on")
	main.stop_play()

func t_gizmos8() -> void:
	arena()
	put(Vector3i(8, 1, 7), "spring")
	put(Vector3i(12, 1, 3), "updraft")
	put(Vector3i(15, 5, 10), "stone")
	put(Vector3i(15, 4, 10), "icicle")
	put(Vector3i(18, 5, 10), "stone")
	put(Vector3i(18, 4, 10), "icicle")
	var h := await play()
	drop_at(h, Vector3(8.5, 2.0, 7.5))
	var top := 0.0
	for i in 100:
		await frames(1)
		top = maxf(top, h.global_position.y)
	ok(top > 6.5, "a spring throws the hero high (to %.1f)" % top)
	drop_at(h, Vector3(12.5, 1.05, 3.5))
	top = 0.0
	for i in 100:
		await frames(1)
		top = maxf(top, h.global_position.y)
	ok(top > 5.0, "an updraft lifts the hero (to %.1f)" % top)
	h.set_power(1)
	drop_at(h, Vector3(15.5, 1.05, 10.5))
	await frames(70)
	ok(h.power == 0 and not h.dead, "an icicle falls on a hero who walks under it")
	var still := 0
	for a in main.actors.get_children():
		if a.get("state") == "hang":
			still += 1
	ok(still == 1, "an icicle nobody walks under stays put")
	main.stop_play()
	# lifts
	arena()
	put(Vector3i(8, 1, 7), "lift", {"c": "east"})
	put(Vector3i(15, 1, 4), "lift", {"c": "up"})
	h = await play()
	drop_at(h, Vector3(8.5, 2.1, 7.5))
	while fposmod(main.play_t, 6.0) > 0.1:
		await frames(1)
	drop_at(h, Vector3(8.5, 2.05, 7.5))
	await frames(180)
	ok(absf(h.global_position.x - 12.5) < 0.5 and absf(h.global_position.y - 2.0) < 0.1, "a moving lift carries the hero 4 blocks sideways (x %.1f, y %.1f)" % [h.global_position.x, h.global_position.y])
	while fposmod(main.play_t, 6.0) > 0.1:
		await frames(1)
	drop_at(h, Vector3(15.5, 2.05, 4.5))
	await frames(180)
	ok(absf(h.global_position.y - 6.0) < 0.2, "an up-and-down lift raises him 4 blocks (y %.1f)" % h.global_position.y)
	main.stop_play()
	# ladder
	arena()
	for y in range(1, 5):
		put(Vector3i(6, y, 7), "ladder")
		for x in range(7, 14):
			put(Vector3i(x, y, 7), "stone")
	h = await play()
	drop_at(h, Vector3(6.4, 2.5, 7.5))
	await frames(30)
	ok(absf(h.global_position.y - 2.5) < 0.1, "the hero hangs on a ladder without falling")
	go(Vector3.RIGHT)
	await frames(85)
	go(Vector3.ZERO)
	await frames(20)
	ok(absf(h.global_position.y - 5.0) < 0.1 and h.global_position.x > 7.0 and h.global_position.x < 14.0, "pushing the stick climbs it and steps off on top (x %.1f, y %.1f)" % [h.global_position.x, h.global_position.y])
	drop_at(h, Vector3(6.4, 3.5, 7.5))
	await frames(5)
	await tap("pound", 2)
	await frames(40)
	ok(h.global_position.y < 1.2, "Pound lets go of the ladder")
	main.stop_play()
	# checkpoint
	arena()
	put(Vector3i(12, 1, 7), "checkpoint")
	h = await play()
	drop_at(h, Vector3(12.5, 1.05, 7.5))
	await frames(6)
	ok(main.checkpoint != null, "touching a checkpoint flag sets it")
	drop_at(h, Vector3(18.5, 1.05, 10.5))
	h.die()
	await frames(100)
	h = main.hero
	ok(h != null and not h.dead and absf(h.global_position.x - 12.5) < 0.6, "after a fall the hero restarts at the checkpoint, not the start pad")
	main.stop_play()
	ok(main.checkpoint == null, "going back to the editor clears the checkpoint")
	# stage rules
	arena()
	put(Vector3i(6, 1, 4), "coin")
	put(Vector3i(10, 1, 4), "goal")
	ed.cycle_need()
	ok(stage.rules["need"] == "coins", "the Rules panel sets what clears the stage")
	ed.cycle_time()
	ok(stage.rules["time"] == 60, "and a time limit")
	var saved: Dictionary = stage.to_data()
	stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}
	stage.from_data(saved)
	ok(stage.rules["need"] == "coins" and stage.rules["time"] == 60, "rules are saved with the stage")
	h = await play()
	drop_at(h, Vector3(10.5, 1.05, 4.5))
	await frames(10)
	ok(not h.won and main.need_left() == 1, "the goal stays shut while a coin is left")
	drop_at(h, Vector3(6.5, 1.05, 4.5))
	await frames(10)
	drop_at(h, Vector3(10.5, 1.05, 4.5))
	await frames(10)
	ok(h.won, "and opens once every coin is collected")
	main.stop_play()
	h = await play()
	main.time_left = 0.3
	await frames(30)
	ok(h.dead, "the hero is out when the timer runs down")
	main.stop_play()
	stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}

func t_enemies9() -> void:
	ed.part = "grub"
	ed.turn = 0
	ed._turn()
	ok(ed.turn == 1, "Turn still turns an enemy to face another way")
	ed._type()
	ok(ed.variant["grub"] == "big", "Type steps an enemy through normal, big, winged")
	ed.variant["grub"] = "normal"
	ed.turn = 0
	# flyer
	arena()
	put(Vector3i(8, 3, 7), "flit")
	var h := await play()
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	var f := foe("flit")
	await frames(120)
	ok(f.global_position.x > 10.5 and absf(f.global_position.y - 3.0) < 0.35, "the flyer flies along at the height it was placed")
	var lo := 99.0
	var hi := -99.0
	for i in 420:
		await frames(1)
		lo = minf(lo, f.global_position.x)
		hi = maxf(hi, f.global_position.x)
	ok(lo > 8.3 and hi < 12.8, "and patrols four blocks out and back (%.1f to %.1f)" % [lo, hi])
	await stomp(h, f, 2.0)
	await frames(8)
	ok(not is_instance_valid(f) or not f.alive, "a stomp defeats it")
	main.stop_play()
	# shell enemy
	arena()
	put(Vector3i(8, 1, 7), "shellback", {"r": 1})
	pen(Vector3i(8, 1, 7))
	put(Vector3i(13, 1, 7), "grub", {"r": 1})
	pen(Vector3i(13, 1, 7))
	put(Vector3i(17, 1, 7), "toggle")
	h = await play()
	var sb := foe("shellback")
	var g := foe("grub")
	await stomp(h, sb)
	await frames(4)
	ok(sb.alive and sb.shell == "rest", "a stomp makes the shellback tuck into its shell")
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	await frames(40)
	drop_at(h, sb.global_position + Vector3(-0.65, 0.0, 0))
	await frames(4)
	ok(sb.shell == "slide" and sb.turn == 0 and h.power == 0 and not h.dead, "walking into the shell kicks it away")
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	await frames(75)
	ok(not is_instance_valid(g) or not g.alive, "the sliding shell knocks out an enemy in its path")
	ok(stage.toggle_on, "and sets off the on/off switch it hits")
	await stomp(h, sb, 2.0)
	await frames(3)
	ok(sb.shell == "rest", "a stomp stops a sliding shell")
	main.stop_play()
	# chaser
	arena()
	put(Vector3i(12, 1, 7), "shade")
	h = await play()
	var sh := foe("shade")
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(90)
	ok(absf(sh.global_position.x - 12.5) < 0.1 and sh.hiding, "the shade stays still while the hero looks at it")
	h.facing = PI
	await frames(90)
	ok(sh.global_position.x < 11.0, "and creeps closer when his back is turned (x %.1f)" % sh.global_position.x)
	ok(not sh.shot_hits(sh.global_position + Vector3(0, 0.4, 0)), "shots pass straight through it")
	main.stop_play()
	# biting plant and thrower
	arena()
	put(Vector3i(9, 1, 4), "snapper")
	put(Vector3i(19, 1, 11), "lobber")
	h = await play()
	var sn := foe("snapper")
	h.set_power(1)
	drop_at(h, Vector3(9.5, 1.6, 4.5))
	await frames(150)
	ok(h.power == 1 and sn.up < 0.1, "the snapper stays in its pot while the hero stands on it")
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	for i in 300:
		await frames(1)
		if sn.up > 0.95:
			break
	drop_at(h, Vector3(9.5, 1.3, 4.5))
	await frames(10)
	ok(sn.up > 0.5 and h.power == 0 and not h.dead, "and bites when it is out")
	await frames(110)
	h.set_power(1)
	h.invuln = 0.0
	drop_at(h, Vector3(13.5, 1.0, 11.5))
	await frames(260)
	ok(h.power == 0 and not h.dead, "the lobber's thrown wrench hits a hero who stands still")
	main.stop_play()
	# big, winged and stacked
	arena()
	put(Vector3i(6, 1, 4), "grub", {"c": "big", "r": 1})
	pen(Vector3i(6, 1, 4))
	put(Vector3i(10, 1, 4), "grub", {"c": "winged", "r": 1})
	pen(Vector3i(10, 1, 4))
	for y in range(1, 4):
		put(Vector3i(15, y, 9), "grub" if y < 3 else "ironcap", {"r": 1})
	pen(Vector3i(15, 1, 9))
	h = await play()
	var bigg: Node3D = null
	var wing: Node3D = null
	var stack := []
	for e in main.enemies.get_children():
		if e.big:
			bigg = e
		elif e.wings:
			wing = e
		else:
			stack.append(e)
	stack.sort_custom(func(a, b): return a.home.y < b.home.y)
	ok(bigg != null and is_equal_approx(bigg.size(), 1.8), "a big enemy is nearly twice the size")
	bigg.hit_by("ember")
	ok(bigg.alive, "and takes two shots")
	bigg.hit_by("ember")
	ok(not bigg.alive, "the second one burns it")
	var wtop := 0.0
	for i in 60:
		await frames(1)
		wtop = maxf(wtop, wing.global_position.y)
	ok(wtop > 1.8, "a winged enemy hops along (up to %.1f)" % wtop)
	await stomp(h, wing, 3.0)
	await frames(3)
	ok(wing.alive and not wing.wings, "the first stomp knocks its wings off")
	h.stomp_grace = 0.0
	await stomp(h, wing, 3.0)
	await frames(8)
	ok(not is_instance_valid(wing) or not wing.alive, "the second stomp defeats it")
	drop_at(h, Vector3(3.5, 1.0, 10.5))
	await frames(20)
	ok(stack.size() == 3 and absf(stack[2].global_position.y - 3.0) < 0.1 and absf(stack[2].global_position.x - stack[0].global_position.x) < 0.05, "enemies placed on top of each other walk as a stack of three")
	stack[0].squash()
	await frames(50)
	ok(absf(stack[1].global_position.y - 1.0) < 0.1 and absf(stack[2].global_position.y - 2.0) < 0.1, "knock out the bottom one and the rest drop down")
	main.stop_play()

func t_v10() -> void:
	# charger
	arena()
	for y in range(1, 4):
		for z in range(6, 9):
			put(Vector3i(4, y, z), "stone")
	put(Vector3i(13, 1, 7), "boss", {"c": "charger", "r": 2})
	var h := await play()
	var b := foe("boss")
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	ok(main.boss_near() == b and b.title() == "Charger mech", "Type picks the boss: this one is the Charger mech")
	ok(b._anim != null and b._anim.has_animation("Walk") and b._anim.has_animation("Idle"), "the charger wears the blue-gold mech, with its walk and idle clips")
	var hb: AABB = AABB()
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		hb = hb.merge(mi.global_transform * mi.get_aabb()) if hb.size != Vector3.ZERO else mi.global_transform * mi.get_aabb()
	ok(absf(hb.size.y - 3.0) < 0.4 and absf(hb.position.y - 1.0) < 0.3, "it stands 3 blocks tall on the ground (%.1f tall, feet at %.1f)" % [hb.size.y, hb.position.y])
	var dashed := false
	for i in 200:
		await frames(1)
		if b.state == "dash":
			dashed = true
			break
	drop_at(h, Vector3(18.5, 1.0, 3.5))
	var stunned := false
	for i in 200:
		await frames(1)
		if b.state == "stun":
			stunned = true
			break
	ok(dashed and stunned and b.global_position.x < 7.0, "the charger aims, dashes in a straight line and stuns itself on a wall (x %.1f)" % b.global_position.x)
	main.stop_play()
	# jumper
	arena()
	put(Vector3i(12, 1, 7), "boss", {"c": "jumper", "r": 2})
	h = await play()
	b = foe("boss")
	h.set_power(1)
	drop_at(h, Vector3(7.5, 1.0, 7.5))
	var top := 0.0
	for i in 320:
		await frames(1)
		top = maxf(top, b.global_position.y)
		if h.power == 0:
			break
	ok(top > 2.5 and h.power == 0 and not h.dead, "the jumper leaps (to %.1f) and its landing shakes a hero on the ground" % top)
	main.stop_play()
	# gunner
	arena()
	put(Vector3i(13, 1, 7), "boss", {"c": "gunner", "r": 2})
	h = await play()
	b = foe("boss")
	h.set_power(1)
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	for i in 320:
		await frames(1)
		if h.power == 0:
			break
	ok(h.power == 0 and b.global_position.x > 12.0, "the gunner keeps its distance and its shots hurt")
	main.stop_play()
	# flyer
	arena()
	put(Vector3i(12, 1, 7), "boss", {"c": "flyer", "r": 2})
	h = await play()
	b = foe("boss")
	drop_at(h, Vector3(4.5, 1.0, 4.5))
	await frames(90)
	ok(b.global_position.y > 3.5, "the flyer hovers out of reach (height %.1f)" % b.global_position.y)
	var low := false
	for i in 500:
		await frames(1)
		h.invuln = 1.0
		if b.state == "swoop" and b.global_position.y < 1.4:
			low = true
			break
	ok(low, "then swoops down low")
	await stomp(h, b, 4.2)
	await frames(3)
	ok(is_equal_approx(b.hp, 2.0), "and can be stomped while it is down (%.1f left)" % b.hp)
	main.stop_play()
	# glide and shield
	arena()
	put(Vector3i(9, 1, 4), "grub", {"r": 1})
	pen(Vector3i(9, 1, 4))
	put(Vector3i(6, 1, 10), "glide")
	put(Vector3i(8, 1, 10), "shield")
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 10.5))
	await frames(6)
	ok(h.power == 4, "the glide canister gives the glide power")
	drop_at(h, Vector3(14.5, 9.0, 10.5))
	await frames(40)
	var y_fall := h.global_position.y
	drop_at(h, Vector3(14.5, 9.0, 10.5))
	Ctl.press("jump")
	await frames(40)
	ok(h.gliding and h.global_position.y > y_fall + 2.0, "holding Jump in the air glides down slowly (%.1f against %.1f)" % [h.global_position.y, y_fall])
	Ctl.release("jump")
	drop_at(h, Vector3(8.5, 1.0, 10.5))
	await frames(6)
	ok(h.shield_t > 11.0, "the shield canister starts the shield")
	var g := foe("grub")
	drop_at(h, g.global_position + Vector3(-0.5, 0, 0))
	await frames(10)
	ok(h.power == 4 and (not is_instance_valid(g) or not g.alive), "with the shield on, touching an enemy knocks it out and nothing hurts")
	main.stop_play()
	# blink blocks
	arena()
	put(Vector3i(8, 1, 7), "blink", {"c": "first"})
	put(Vector3i(10, 1, 7), "blink", {"c": "second"})
	h = await play()
	ok(stage.solid_at(Vector3i(8, 1, 7)) and not stage.solid_at(Vector3i(10, 1, 7)), "the first set of blink blocks starts solid")
	await frames(125)
	ok(not stage.solid_at(Vector3i(8, 1, 7)) and stage.solid_at(Vector3i(10, 1, 7)), "two seconds later the second set takes over")
	main.stop_play()
	# themes
	ed.cycle_theme()
	ok(stage.rules["theme"] == "desert" and main.MeshLib.theme == "desert", "the Rules panel changes the theme")
	var saved: Dictionary = stage.to_data()
	stage.from_data(saved)
	ok(stage.rules["theme"] == "desert", "the theme is saved with the stage")
	stage.rules["theme"] = "meadow"
	main.apply_theme()

func actor(script_name: String) -> Node3D:
	for a in main.actors.get_children():
		if a.get_script() != null and String(a.get_script().resource_path).ends_with(script_name):
			return a
	return null

func t_v14() -> void:
	# seesaw
	arena()
	put(Vector3i(10, 1, 7), "seesaw")
	var h := await play()
	var sw := actor("seesaw.gd")
	drop_at(h, Vector3(12.3, 2.3, 7.5))
	await frames(70)
	ok(sw.tilt > 0.15 and h.is_on_floor() and h.global_position.y < 1.4, "the seesaw tips down under the hero (tilt %.2f, hero at %.2f)" % [sw.tilt, h.global_position.y])
	drop_at(h, Vector3(8.7, 3.0, 7.5))
	await frames(110)
	ok(sw.tilt < -0.15 and h.is_on_floor(), "and tips the other way when he stands on the other end (tilt %.2f)" % sw.tilt)
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	await frames(80)
	ok(absf(sw.tilt) < 0.02, "it levels out when nobody is on it")
	main.stop_play()
	# swinging claw
	arena()
	put(Vector3i(10, 7, 7), "stone")
	put(Vector3i(10, 6, 7), "claw")
	h = await play()
	var cl := actor("claw.gd")
	var x0: float = cl.tip().x
	await frames(40)
	ok(absf(cl.tip().x - x0) > 0.5 and cl.tip().y < 5.2, "the claw swings on its chain")
	drop_at(h, cl.tip() - Vector3(0, 0.8, 0))
	await frames(3)
	ok(cl.holding and h.holder == cl, "it grabs the hero when he touches it")
	await frames(50)
	ok(cl.holding and h.global_position.y > 1.5 and h.global_position.distance_to(cl.tip()) < 1.6, "and carries him along as it swings")
	await tap("jump", 2)
	await frames(3)
	ok(not cl.holding and h.holder == null and h.velocity.y > 3.0, "Jump lets go and flings him")
	main.stop_play()
	# rail cart
	arena()
	put(Vector3i(8, 1, 4), "railcart")
	for x in range(9, 14):
		put(Vector3i(x, 1, 4), "rail")
	h = await play()
	var ct := actor("cart.gd")
	ok(ct.path.size() == 6 and not ct.loop, "a rail cart finds the line of rails next to it")
	drop_at(h, Vector3(8.5, 2.1, 4.5))
	var far := 0.0
	for i in 150:
		await frames(1)
		far = maxf(far, h.global_position.x)
	ok(far > 12.8 and absf(h.global_position.y - 2.0) < 0.15, "and carries the hero to the end of the rail and back (reached x %.1f)" % far)
	main.stop_play()
	# glass tube
	arena()
	for x in range(8, 13):
		put(Vector3i(x, 1, 10), "tube")
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 10.5))
	await frames(8)
	go(Vector3.RIGHT)
	var rode := false
	for i in 80:
		await frames(1)
		if h.holder == main:
			rode = true
			go(Vector3.ZERO)
		if rode and h.holder == null:
			break
	await frames(3)
	ok(rode and h.holder == null and h.global_position.x > 12.8, "walking into a glass tube carries the hero through and shoots him out the far end (x %.1f)" % h.global_position.x)
	main.stop_play()

func _snap_cells() -> Dictionary:
	var out := {}
	for c in stage.cells:
		var d: Dictionary = stage.cells[c]
		out[c] = [d["p"], d.get("r", 0), d.get("c", ""), d.get("w", false)]
	return out

func _same_rules(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k) or str(b[k]) != str(a[k]):
			return false
	return true

func _win_now() -> void:
	drop_at(main.hero, Vector3(15.5, 1.2, 7.5))
	await frames(20)
	for i in 400:
		if main._win_t <= 0.0:
			break
		await frames(1)
	await frames(3)

func t_clear() -> void:
	main.cam_chase = false
	arena()
	put(Vector3i(15, 1, 7), "goal")
	put(Vector3i(9, 1, 7), "checkpoint")
	stage.flush()
	main.cleared_sig = 0
	ok(not main.is_cleared(), "a new stage has not been beaten yet")
	main.editor._share()
	await frames(5)
	ok(main.mode == "play" and main.clear_i == 0 and main.clear_runs.size() == 2 and main.play_ui.banner.begins_with("Clear check"), "Share on an unbeaten stage starts the clear check from the Start")
	ok(main.hero.global_position.distance_to(Vector3(3.5, 1.0, 7.5)) < 1.0, "the first run begins on the Start pad")
	# losing a life starts the same run again
	main.hero.died.emit()
	for i in 90:
		await frames(1)
	ok(main.mode == "play" and main.clear_i == 0 and main.hero.global_position.distance_to(Vector3(3.5, 1.0, 7.5)) < 1.0, "losing a life starts that run over")
	await _win_now()
	ok(main.mode == "play" and main.clear_i == 1 and main.hero.global_position.distance_to(Vector3(9.5, 1.0, 7.5)) < 1.2, "after the Start run comes a run from the checkpoint flag")
	ok(not main.is_cleared(), "it is not cleared until every run is beaten")
	await _win_now()
	ok(main.mode == "edit" and main.clear_i == -1 and main.is_cleared(), "beating every run clears the stage and shares it")
	put(Vector3i(12, 1, 7), "stone")
	stage.flush()
	ok(not main.is_cleared(), "changing the stage means it must be beaten again")
	stage.set_cell(Vector3i(12, 1, 7), null)
	stage.flush()
	ok(main.is_cleared(), "putting it back as it was keeps the clear")
	# leaving half way calls it off
	main.cleared_sig = 0
	main.editor._share()
	await frames(5)
	main.stop_play()
	ok(main.clear_i == -1 and not main.is_cleared() and main.mode == "edit", "leaving in the middle calls the check off")
	main.editor._update_count()
	ok(main.editor._count_lbl.text.contains("Enemies 0 / 60") and main.editor._count_lbl.text.contains("Board 48 x 32, 16 high"), "the editor shows parts, enemies and board size limits")

func t_walls() -> void:
	main.cam_chase = false
	arena()
	# an L-shaped wall: along x at z=5, then down z at x=12
	for x in range(8, 13):
		stage.set_cell(Vector3i(x, 1, 5), {"p": "wall", "r": 0, "c": "navy"})
	for z in range(6, 10):
		stage.set_cell(Vector3i(12, 1, z), {"p": "wall", "r": 0, "c": "navy"})
	stage.flush()
	var corner: Array = stage.wall_boxes(Vector3i(12, 1, 5))
	var reach_x := false
	var reach_z := false
	for bx in corner:
		if bx[0].x < -0.1:
			reach_x = true
		if bx[0].z > 0.1:
			reach_z = true
	ok(corner.size() == 2 and reach_x and reach_z, "wall panels meet and close at a corner")
	var mid: Array = stage.wall_boxes(Vector3i(10, 1, 5))
	var thin := true
	for bx in mid:
		if bx[1].z > 0.2:
			thin = false
	ok(thin and stage._wall_mi.mesh != null, "a wall is a thin flat sheet, drawn as one mesh with the others")
	ok(stage.solid_at(Vector3i(10, 1, 5)), "a wall cell counts as solid for shots and enemies")
	var h := await play()
	# walking into the sheet from the south stops at the sheet, not at the cell edge
	drop_at(h, Vector3(10.5, 1.0, 7.5))
	await frames(5)
	go(Vector3.FORWARD)
	await frames(90)
	go(Vector3.ZERO)
	ok(h.global_position.z > 5.5 and h.global_position.z < 6.05, "the hero is stopped by the sheet itself and can stand close against it (z %.2f)" % h.global_position.z)
	# and cannot slip through the corner
	drop_at(h, Vector3(11.3, 1.0, 6.6))
	await frames(5)
	go(Vector3(1, 0, -1).normalized())
	await frames(90)
	go(Vector3.ZERO)
	ok(h.global_position.x < 12.5 and h.global_position.z > 5.5, "the corner has no gap to slip through")
	main.stop_play()
	var code: String = stage.to_code()
	stage.clear_all()
	ok(stage.from_code(code) and stage.part_at(Vector3i(12, 1, 7)) == "wall" and stage.cells[Vector3i(12, 1, 7)].get("c") == "navy", "walls and their colour travel in a share code")
	stage.clear_all()
	stage.flush()
	ok(stage._wall_mi.mesh == null, "clearing the stage clears the walls")
	ok(Parts.WALLS.size() == 8 and Parts.VARIANTS["wall"] == Parts.WALLS, "eight flat wall colours, changed with Type")

func t_aurora() -> void:
	main.cam_chase = false
	var link = main.get_node("/root/AuroraLink")
	arena()
	put(Vector3i(15, 1, 7), "goal")
	stage.flush()
	main.editor._pick_part("wall")
	main.editor._say("Build: Wall panel")
	var e: Dictionary = link.look()
	ok(e["screen"] == "edit" and e["part"] == "Wall panel" and e["words"] == "Build: Wall panel" and e["has_start"] and e["has_goal"] and e["board"] == [48, 16, 32] and e["parts"][2] == 3000, "Aurora sees the editor: the picked part, the words on screen, the limits")
	var names := []
	for b in e["buttons"]:
		names.append(b["t"])
	ok(names.has("Menu") and names.has("Parts") and names.has("PLAY") and names.has("Terrain") and names.has("Undo"), "she knows which buttons are on screen and where")
	var inside := true
	for b in e["buttons"]:
		if b["r"][0] < -0.01 or b["r"][1] < -0.01 or b["r"][0] + b["r"][2] > 1.01 or b["r"][1] + b["r"][3] > 1.01:
			inside = false
			print("   off screen: ", b)
	ok(inside, "with the bigger text every editor button still fits on the screen")
	main.editor._toggle_rules()
	await frames(3)
	var e2: Dictionary = link.look()
	var fit := true
	for b in e2["buttons"]:
		if b["r"][1] + b["r"][3] > 1.01 or b["r"][0] + b["r"][2] > 1.01:
			fit = false
			print("   off screen: ", b)
	ok(e2["open"].has("Stage rules") and fit, "the Stage rules panel fits with the bigger text")
	main.editor._toggle_rules()
	main.editor._toggle_auto()
	await frames(3)
	var e3: Dictionary = link.look()
	fit = true
	for b in e3["buttons"]:
		if b["r"][1] + b["r"][3] > 1.01 or b["r"][0] + b["r"][2] > 1.01:
			fit = false
			print("   off screen: ", b)
	ok(e3["open"].has("Auto build") and fit, "the Auto build panel fits with the bigger text")
	main.editor._toggle_auto()
	var h := await play()
	await frames(5)
	var p: Dictionary = link.look()
	ok(p["screen"] == "play" and p["hero"]["kind"] == "Runner" and p["hero"]["power"] == "small" and p["time"] == -1, "she sees the play screen: hero, power, time")
	link.do({"do": "pause", "on": true})
	ok(get_tree().paused, "the game waits while you talk with her")
	link.do({"do": "pause", "on": false})
	ok(not get_tree().paused, "and carries on when you close her")
	main.stop_play()
	ok(main.editor.make_theme().default_font_size >= 24 and main.editor._count_lbl.get_theme_font_size("font_size") >= 18, "interface text is bigger")

func t_share() -> void:
	main.cam_chase = false
	var Stages = load("res://scripts/stages.gd")
	var all_ok := true
	var longest := 0
	for e in Stages.LIST:
		stage.clear_all()
		stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}
		Stages.build(e["id"], stage)
		var before := _snap_cells()
		var rules0: Dictionary = stage.rules.duplicate()
		var code: String = stage.to_code()
		longest = maxi(longest, code.length())
		stage.clear_all()
		stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}
		var good: bool = stage.from_code("look at this " + code + " ok")
		var after := _snap_cells()
		if not good or after != before or not _same_rules(stage.rules, rules0) or stage.count_parts(1) < 1:
			all_ok = false
			var shown := 0
			for c in before:
				if after.get(c) != before[c] and shown < 4:
					shown += 1
					print("   differs ", c, " ", before[c], " -> ", after.get(c))
			print("   share mismatch on ", e["id"], " ", good, " ", before.size(), " ", after.size(), " ", rules0, " ", stage.rules)
	ok(all_ok, "every ready-made stage survives a trip through a share code: parts, colours, both worlds, hero, music, themes")
	print("   longest share code: ", longest, " letters")
	ok(longest < 12000, "a full stage code stays short enough to send as a link")
	# water marks and bad codes
	arena()
	put(Vector3i(8, 1, 7), "water")
	put(Vector3i(8, 1, 7), "coin")
	put(Vector3i(9, 1, 7), "water")
	var c2: String = stage.to_code()
	arena()
	ok(stage.from_code(c2) and stage.part_at(Vector3i(8, 1, 7)) == "coin" and stage.wet(Vector3i(8, 1, 7)) and stage.part_at(Vector3i(9, 1, 7)) == "water", "a coin sitting in water comes back as a coin in water")
	stage.clear_all()
	ok(stage.cells.is_empty(), "clearing a stage also clears the water under a coin")
	stage.from_code(c2)
	var n0: int = stage.count_parts()
	ok(not main.editor._enter_code("TTS1.notarealcode!!") and not main.editor._enter_code("hello") and not main.editor._enter_code(c2.left(c2.length() / 2)) and stage.count_parts() == n0, "a broken or cut-off code is refused and your stage is left alone")
	var evil := {"v": 2, "cells": [[999, 1, 7, "stone", 0, ""], [5, 99, 7, "stone", 0, ""], [5, 1, 200, "stone", 0, ""], [5, 1, 7, "nosuchpart", 0, ""], [6, 1, 7, "stone", 0, ""], "junk", [1, 2]], "rules": {"theme": "nowhere", "hero": "nobody", "time": -5}}
	stage.from_data(evil)
	ok(stage.count_parts() == 1 and stage.part_at(Vector3i(6, 1, 7)) == "stone" and stage.rules["theme"] == "meadow" and not stage.rules.has("hero") and stage.rules["time"] == 0, "a code with out-of-bounds or unknown parts loads only what is valid")
	# the editor entry: a code loads and can be played
	arena()
	stage.rules["hero"] = "blade"
	var c3: String = stage.to_code()
	stage.rules.erase("hero")
	ok(main.editor._enter_code(c3) and stage.rules.get("hero", "") == "blade", "Enter code loads the stage and its hero")
	# hero sounds
	var h := await play()
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	await frames(5)
	var s0 := int(Sfx.counts.get("slash", 0))
	await tap("fire", 2)
	await frames(4)
	ok(int(Sfx.counts.get("slash", 0)) == s0 + 1, "a sword stroke plays the slash sound")
	main.stop_play()
	arena()
	stage.rules["hero"] = "bolt"
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	await frames(5)
	var p0 := int(Sfx.counts.get("pew", 0))
	await tap("fire", 2)
	await frames(4)
	ok(int(Sfx.counts.get("pew", 0)) == p0 + 1, "a pellet plays the blaster sound")
	var b0 := int(Sfx.counts.get("big_blast", 0))
	Ctl.press("fire")
	await frames(80)
	Ctl.release("fire")
	await frames(6)
	ok(int(Sfx.counts.get("big_blast", 0)) == b0 + 1, "a charged shot plays the big blast sound")
	main.stop_play()
	stage.rules.erase("hero")
	for n in ["slash", "pew", "big_blast", "bomb"]:
		if not Sfx._streams.has(n):
			ok(false, "sound file loaded: " + n)
	ok(Sfx.NAMES.size() == 63, "63 sounds are in the game")

func t_title() -> void:
	arena()
	put(Vector3i(15, 3, 7), "stone")
	var mine: int = stage.count_parts()
	main.show_title()
	await frames(10)
	ok(main.title_on and main.mode == "play" and main.title_ui.visible and main.hero != null and stage.find_part("goal").is_empty(), "the title screen is a playground you are already running around in")
	var h: CharacterBody3D = main.hero
	var x0: float = h.global_position.x
	go(Vector3.RIGHT)
	await frames(40)
	go(Vector3.ZERO)
	ok(h.global_position.x > x0 + 2.0 and h.is_on_floor(), "the hero can run about on it")
	main.leave_title("make")
	await frames(3)
	ok(not main.title_on and main.mode == "edit" and not main.title_ui.visible and stage.count_parts() == mine and stage.part_at(Vector3i(15, 3, 7)) == "stone", "MAKE opens the editor with your own stage as you left it")
	main.show_title()
	await frames(5)
	main.leave_title("stage:first")
	await frames(5)
	ok(main.mode == "play" and stage.rules["hero"] == "runner" and stage.find_part("boss").size() == 1 and stage.count_parts(1) > 100, "PLAY starts a ready-made stage, with a bonus room in its Under world")
	main.stop_play()
	# every ready-made stage can be run from start to goal, and its bonus room is reachable and returns
	var Stages = load("res://scripts/stages.gd")
	for e in Stages.LIST:
		if not e.has("level"):
			continue
		if main.mode == "play":
			main.stop_play()
		var info: Dictionary = Stages.build(e["id"], stage)
		var want_hero: String = stage.rules["hero"]
		stage.rules["hero"] = "runner"
		var hh := await bot_run(info["route"], 4500)
		var won: bool = hh.won
		main.stop_play()
		stage.rules["hero"] = want_hero
		ok(won, "ready-made stage '%s' can be run from start to goal" % e["name"])
	Stages.build("picnic", stage)
	var hb := await play()
	var gate: Vector3i = Vector3i.ZERO
	for c in stage.find_part("rift"):
		if stage.area_of(c) == 0:
			gate = c
	ok(hb.kind == "puff", "a ready-made stage sets its own hero")
	drop_at(hb, stage.center(gate) - Vector3(0, 0.5, 0))
	await frames(14)
	ok(stage.area_at(hb.global_position) == 1 and hb.is_on_floor(), "its blue gate by the start leads to the bonus room")
	main.stop_play()
	arena()
	stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}
	main.apply_theme()

func t_under() -> void:
	arena()
	stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}
	main.apply_theme()
	var UZ: int = stage.UNDER_Z
	ok(stage.in_bounds(Vector3i(5, 1, UZ + 5)) and not stage.in_bounds(Vector3i(5, 1, 60)) and stage.area_of(Vector3i(5, 1, UZ + 5)) == 1, "the stage has a second world, set well away from the first")
	var n_main: int = stage.count_parts(0)
	ed.toggle_area()
	ok(ed.area == 1 and stage.count_parts(1) > 500 and stage.count_parts(0) == n_main and stage.part_at(Vector3i(10, 0, UZ + 10)) == "stone", "switching the editor to the Under world lays a stone floor to start from")
	ok(ed._inb(Vector3i(10, 1, UZ + 10)) and not ed._inb(Vector3i(10, 1, 10)), "in the Under world the editor only builds there")
	ok(ed._count_lbl.text.contains(str(stage.count_parts(1))), "each world has its own parts count")
	ed.toggle_area()
	ok(ed.area == 0 and ed._inb(Vector3i(10, 1, 10)), "and switching back builds in the Main world again")
	put(Vector3i(8, 1, 7), "rift")
	stage.cells[Vector3i(8, 1, 7)]["c"] = "E"
	stage.set_cell(Vector3i(8, 1, UZ + 7), {"p": "rift", "r": 0, "c": "E"})
	stage.set_cell(Vector3i(20, 1, UZ + 7), {"p": "rift", "r": 0, "c": "F"})
	stage.set_cell(Vector3i(18, 1, 7), {"p": "rift", "r": 0, "c": "F"})
	stage.set_cell(Vector3i(12, 1, UZ + 7), {"p": "coin", "r": 0})
	stage.rules["theme2"] = "lava"
	stage.flush()
	var h := await play()
	ok(main.world == 0 and MeshLib.theme == "meadow", "play starts in the Main world with its theme")
	drop_at(h, Vector3(8.5, 1.0, 7.5))
	await frames(12)
	ok(stage.area_at(h.global_position) == 1 and absf(h.global_position.x - 8.5) < 1.0, "a red rift gate carries the hero to the red gate in the Under world")
	await frames(3)
	ok(main.world == 1 and MeshLib.theme == "lava", "and the look changes to the Under world's theme")
	await frames(20)
	ok(h.is_on_floor() and not h.dead, "the hero stands on the Under world's floor")
	drop_at(h, Vector3(12.5, 1.0, UZ + 7.5))
	await frames(6)
	ok(h.coins == 1, "things in the Under world work as usual")
	drop_at(h, Vector3(20.5, 1.0, UZ + 7.5))
	await frames(15)
	ok(stage.area_at(h.global_position) == 0 and absf(h.global_position.x - 18.5) < 1.0 and MeshLib.theme == "meadow", "a violet gate brings him back to the Main world")
	main.stop_play()
	ok(Parts.variant_label("E") == "red pair" and Parts.RIFTS.size() == 6, "rift gates come in six colours")
	var data: Dictionary = stage.to_data()
	stage.clear_all()
	stage.from_data(data)
	ok(stage.part_at(Vector3i(8, 1, UZ + 7)) == "rift" and stage.count_parts(1) > 500, "saving and loading keeps both worlds")
	stage.rules.erase("theme2")

func t_heroes3() -> void:
	# Noct: backdash, double jump into bat flight
	arena()
	stage.rules["hero"] = "noct"
	var h := await play()
	ok(h.kind == "noct" and h._rig.cape != null and h._rig.gear_kind == "gear_sword" and h._bat_node != null, "Noct is the rigged hero with a long sword and a cape")
	drop_at(h, Vector3(10.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(8)
	var x0: float = h.global_position.x
	Ctl.press("pound")
	await frames(3)
	await tap("jump", 2)
	Ctl.release("pound")
	await frames(3)
	ok(h.guard_t > 0.0 and h.is_on_floor(), "crouch standing still then Jump is a backdash that can't be hit")
	await frames(20)
	ok(h.global_position.x < x0 - 1.5, "the backdash slips him backward (%.1f)" % (x0 - h.global_position.x))
	await frames(20)
	await tap("jump", 20)
	await frames(8)
	Ctl.press("jump")
	await frames(40)
	ok(h.bat and h._bat_node.visible and not h._rig.visible, "holding Jump after the second jump turns him into a bat")
	var y_a: float = h.global_position.y
	go(Vector3.RIGHT)
	await frames(40)
	ok(h.bat and absf(h.global_position.y - y_a) < 1.0 and h.velocity.x > 6.0, "the bat flies level where he steers")
	Ctl.release("jump")
	go(Vector3.ZERO)
	await frames(4)
	ok(not h.bat and h._rig.visible, "letting go of Jump drops out of bat form")
	await frames(60)
	main.stop_play()
	# Veil: the sword takes the enemy's power
	arena()
	stage.rules["hero"] = "veil"
	put(Vector3i(8, 1, 7), "scrapbot")
	pen(Vector3i(8, 1, 7))
	put(Vector3i(9, 1, 7), "stone")
	h = await play()
	drop_at(h, Vector3(6.6, 1.0, 7.5))
	h.facing = 0.0
	await frames(5)
	await tap("fire", 2)
	await frames(14)
	ok((foe("scrapbot") == null or not foe("scrapbot").alive) and h.power == 2, "Veil's sword cuts an enemy down and takes its power (a scrap bot gives Ember)")
	main.stop_play()
	# Nova: spin jump, ball, bombs
	arena()
	stage.rules["hero"] = "nova"
	put(Vector3i(13, 1, 7), "bramble")
	pen(Vector3i(13, 1, 7))
	put(Vector3i(14, 1, 7), "stone")
	put(Vector3i(16, 1, 4), "brick")
	h = await play()
	ok(h.kind == "nova" and h._ball_node != null and h._rig.gear_kind == "gear_blaster", "Nova is the rigged hero in orange with an arm cannon")
	drop_at(h, Vector3(4.5, 1.0, 4.5))
	await frames(5)
	go(Vector3.RIGHT)
	await frames(8)
	await tap("jump", 3)
	var spun: bool = h.spinning
	await frames(40)
	go(Vector3.ZERO)
	# come down on the spiky enemy mid-spin
	var br: Node3D = foe("bramble")
	drop_at(h, br.global_position + Vector3(0, 2.2, 0))
	h.move = "spin"
	var hit_air := false
	for i in 30:
		await frames(1)
		if not hit_air and not br.alive:
			hit_air = not h.is_on_floor()
			break
	ok(spun, "a running jump tucks Nova into a spin")
	ok(hit_air and not h.dead and h.invuln <= 0.0, "the spin knocks out a spiky enemy it touches, with no harm to Nova")
	await frames(40)
	drop_at(h, Vector3(15.3, 1.0, 4.5))
	await frames(6)
	Ctl.press("pound")
	await frames(4)
	ok(h.ball and h._ball_node.visible and not h._rig.visible, "holding Pound on the ground rolls Nova into a ball")
	go(Vector3.BACK)
	await frames(10)
	ok(Vector2(h.velocity.x, h.velocity.z).length() > 4.0, "the ball keeps rolling")
	go(Vector3.ZERO)
	drop_at(h, Vector3(15.4, 1.0, 4.5))
	await frames(8)
	await tap("fire", 2)
	await frames(55)
	ok(stage.part_at(Vector3i(16, 1, 4)) == "" and h.global_position.y > 1.3, "Fire in ball form lays a bomb: it breaks the brick and pops the ball into the air")
	Ctl.release("pound")
	await frames(40)
	await tap("fire", 2)
	await frames(3)
	ok(shot() != null and shot().kind == "pellet", "standing up, Fire shoots the arm cannon")
	main.stop_play()
	stage.rules["hero"] = "runner"

func t_bolt_blade() -> void:
	# Bolt: pellets, charged blast, dash
	arena()
	stage.rules["hero"] = "bolt"
	put(Vector3i(11, 1, 7), "grub")
	pen(Vector3i(11, 1, 7))
	put(Vector3i(12, 1, 7), "stone")
	put(Vector3i(16, 1, 7), "ironcap")
	pen(Vector3i(16, 1, 7))
	put(Vector3i(17, 1, 7), "stone")
	put(Vector3i(15, 1, 7), "stone")
	var h := await play()
	ok(h.kind == "bolt" and h._rig != null and h._rig.gear != null, "Bolt is the rigged hero in blue with an arm cannon")
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(5)
	await tap("fire", 2)
	await frames(3)
	ok(shot() != null and shot().kind == "pellet", "tapping Fire shoots a pellet with no power-up needed")
	await frames(30)
	ok(foe("grub") == null, "the pellet knocks out the enemy ahead")
	stage.set_cell(Vector3i(12, 1, 7), null)
	stage.set_cell(Vector3i(15, 1, 7), null)
	stage.flush()
	await tap("fire", 2)
	await frames(40)
	ok(foe("ironcap") != null, "a pellet does not get through a fireproof enemy")
	Ctl.press("fire")
	await frames(40)
	Ctl.release("fire")
	await frames(45)
	ok(foe("ironcap") == null, "holding Fire and letting go fires a charged blast that does")
	drop_at(h, Vector3(3.5, 1.0, 4.5))
	await frames(5)
	go(Vector3.RIGHT)
	await frames(25)
	Ctl.press("pound")
	await frames(3)
	await tap("jump", 2)
	Ctl.release("pound")
	await frames(6)
	var sp := Vector2(h.velocity.x, h.velocity.z).length()
	ok(h.dash_t > 0.0 and h.is_on_floor() and sp > 11.0, "crouch while running then Jump is a ground dash (%.1f)" % sp)
	await tap("jump", 3)
	await frames(4)
	ok(h.move == "long" and not h.is_on_floor(), "jumping out of the dash is a long flat leap")
	go(Vector3.ZERO)
	main.stop_play()
	# Blade: combo, double jump
	arena()
	stage.rules["hero"] = "blade"
	put(Vector3i(8, 1, 7), "ironcap")
	pen(Vector3i(8, 1, 7))
	put(Vector3i(9, 1, 7), "stone")
	put(Vector3i(15, 1, 4), "boss")
	h = await play()
	ok(h.kind == "blade" and h._rig != null and h._rig.gear_kind == "gear_saber", "Blade is the rigged hero in red with an energy sword")
	drop_at(h, Vector3(6.6, 1.0, 7.5))
	h.facing = 0.0
	await frames(5)
	var seen := []
	for i in 3:
		await tap("fire", 2)
		await frames(3)
		seen.append(h.slash_n)
		await frames(17)
	ok(seen == [1, 2, 3], "three taps of Fire are a three-stroke combo")
	ok(foe("ironcap") == null, "the sword cuts down the enemy in front, armour or not")
	await frames(60)
	await tap("fire", 2)
	await frames(3)
	ok(h.slash_n == 1, "after a pause the combo starts again")
	await frames(30)
	await tap("jump", 20)
	await frames(10)
	var y1: float = h.global_position.y
	await tap("jump", 20)
	ok(h.global_position.y > y1 + 0.8 and h.air_jumps == 0, "Blade can jump a second time in mid-air")
	var vy: float = h.velocity.y
	await tap("jump", 2)
	ok(h.velocity.y < vy, "but not a third")
	await frames(60)
	var boss: Node3D = foe("boss")
	var hp0: float = boss.hp
	h.invuln = 20.0
	drop_at(h, boss.global_position + Vector3(-1.6, 0.2, 0))
	h.facing = 0.0
	await frames(4)
	await tap("fire", 2)
	await frames(14)
	ok(boss.hp < hp0, "a sword stroke hurts a boss")
	main.stop_play()
	stage.rules["hero"] = "runner"

func t_puff() -> void:
	arena()
	stage.rules["hero"] = "puff"
	put(Vector3i(8, 1, 7), "grub")
	pen(Vector3i(8, 1, 7))
	put(Vector3i(7, 1, 7), "stone")
	put(Vector3i(9, 1, 7), "stone")
	var h := await play()
	ok(h.kind == "puff" and h._puff != null and h._rig == null, "choosing Puff in the rules plays as the round hero")
	# float
	drop_at(h, Vector3(4.5, 1.0, 4.5))
	await frames(5)
	await tap("jump", 20)
	await frames(18)
	var top := 0.0
	for i in 5:
		await tap("jump", 2)
		await frames(14)
		top = maxf(top, h.global_position.y)
	ok(h.puffed and h.flaps == 5 and top > 5.5, "tapping Jump in the air flaps Puff higher and higher (reached %.1f)" % (top - 1.0))
	await frames(40)
	ok(h.velocity.y >= -3.3 and not h.is_on_floor(), "puffed up, it drifts down slowly (%.1f)" % h.velocity.y)
	for i in 4:
		await tap("jump", 2)
		await frames(6)
	ok(h.flaps == 6, "six flaps is the limit until it lands")
	await tap("pound", 2)
	await frames(80)
	ok(h.is_on_floor() and not h.puffed and h.flaps == 0, "Pound drops it out of the float, and landing resets the flaps")
	# inhale and spit
	main.stop_play()
	arena()
	stage.rules["hero"] = "puff"
	put(Vector3i(9, 1, 7), "grub")
	pen(Vector3i(9, 1, 7))
	put(Vector3i(10, 1, 7), "stone")
	put(Vector3i(14, 1, 7), "ironcap")
	pen(Vector3i(14, 1, 7))
	put(Vector3i(15, 1, 7), "stone")
	put(Vector3i(13, 1, 7), "stone")
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(5)
	Ctl.press("fire")
	await frames(50)
	Ctl.release("fire")
	ok(h.mouthful == "grub" and foe("grub") == null, "holding Fire inhales the enemy in front of Puff")
	stage.set_cell(Vector3i(13, 1, 7), null)
	stage.set_cell(Vector3i(10, 1, 7), null)
	stage.flush()
	await frames(5)
	await tap("fire", 2)
	await frames(6)
	await frames(40)
	ok(h.mouthful == "" and foe("ironcap") == null, "Fire again spits it out as a star that knocks out even a fireproof enemy")
	# swallow for a power
	main.stop_play()
	arena()
	stage.rules["hero"] = "puff"
	put(Vector3i(9, 1, 7), "scrapbot")
	pen(Vector3i(9, 1, 7))
	put(Vector3i(10, 1, 7), "stone")
	h = await play()
	drop_at(h, Vector3(6.5, 1.0, 7.5))
	h.facing = 0.0
	await frames(5)
	Ctl.press("fire")
	await frames(50)
	Ctl.release("fire")
	Ctl.press("pound")
	await frames(6)
	Ctl.release("pound")
	ok(h.mouthful == "" and h.power == 2, "crouching with a mouthful swallows it and takes its power (a scrap bot gives Ember)")
	main.stop_play()
	stage.rules["hero"] = "runner"
	ed.cycle_hero()
	ok(stage.rules["hero"] == "puff", "the Rules panel switches the hero")
	stage.rules["hero"] = "runner"

func t_music() -> void:
	var all := true
	for n in ["bright_1", "bright_2", "dream_1", "dream_2", "robot_1", "robot_2", "boss_1", "boss_2"]:
		if Sfx._song(n) == null:
			all = false
			print("    missing music ", n)
	ok(all, "every style has its two tracks, and there are two boss tracks")
	arena()
	put(Vector3i(17, 1, 7), "boss")
	stage.rules["music"] = "robot"
	var h := await play()
	var first: String = Sfx.music_track
	ok(Sfx.music_style == "robot" and first.begins_with("robot_") and Sfx._mus.stream != null, "pressing Play starts the stage's music style")
	await frames(10)
	ok(not Sfx.boss_on, "far from the boss the stage track plays")
	drop_at(h, Vector3(12.5, 1.0, 7.5))
	h.invuln = 30.0
	await frames(90)
	ok(Sfx.boss_on and Sfx._boss.stream != null and Sfx._boss.volume_db > Sfx._mus.volume_db + 20.0, "meeting the boss switches to the boss music")
	for b in main.enemies.get_children():
		if b.get("kind") == "boss":
			b.alive = false
	await frames(90)
	ok(not Sfx.boss_on and Sfx._mus.volume_db > -20.0, "when the boss is gone the stage music comes back")
	main.stop_play()
	ok(Sfx.music_style == "", "back in the editor the music stops")
	h = await play()
	ok(Sfx.music_track != first and Sfx.music_track.begins_with("robot_"), "the next play uses the style's other track")
	main.stop_play()
	stage.rules["music"] = "off"
	h = await play()
	ok(Sfx.music_style == "", "music set to Off stays silent")
	main.stop_play()
	ed.cycle_music()
	ok(stage.rules["music"] == "bright", "the Rules panel cycles the music style")

## Runs the hero right, jumps, and reports the top of that jump and where it landed.
func jump_and_measure(h: CharacterBody3D, hold := 20) -> Dictionary:
	var top: float = h.global_position.y
	var kind := ""
	await tap("jump", hold)
	for i in 140:
		await frames(1)
		top = maxf(top, h.global_position.y)
		if h.move != "":
			kind = h.move
		if h.is_on_floor():
			break
	return {"top": top, "x": h.global_position.x, "move": kind}

func t_moves64() -> void:
	Demo.flat(stage)
	for x in range(2, 46):
		for z in range(4, 12):
			put(Vector3i(x, 0, z), "ground")
	put(Vector3i(3, 1, 7), "start")
	var h := await play()
	# triple jump
	drop_at(h, Vector3(4.5, 1.0, 7.5))
	await frames(5)
	go(Vector3.RIGHT)
	await frames(20)
	var j1: Dictionary = await jump_and_measure(h)
	var j2: Dictionary = await jump_and_measure(h)
	var j3: Dictionary = await jump_and_measure(h)
	go(Vector3.ZERO)
	ok(j2["top"] > j1["top"] + 0.4 and j3["top"] > j2["top"] + 0.6 and j3["move"] == "triple", "three timed running jumps climb: jump, double jump, triple jump (%.1f / %.1f / %.1f high)" % [j1["top"] - 1.0, j2["top"] - 1.0, j3["top"] - 1.0])
	await frames(30)
	var j4: Dictionary = await jump_and_measure(h)
	ok(absf(j4["top"] - j1["top"]) < 0.2, "waiting on the ground breaks the chain: the next jump is a plain one")
	# long jump
	drop_at(h, Vector3(4.5, 1.0, 7.5))
	await frames(5)
	go(Vector3.RIGHT)
	await frames(25)
	var x0: float = h.global_position.x
	var plain: Dictionary = await jump_and_measure(h)
	var plain_far: float = plain["x"] - x0
	go(Vector3.ZERO)
	drop_at(h, Vector3(4.5, 1.0, 7.5))
	await frames(40)
	go(Vector3.RIGHT)
	await frames(25)
	Ctl.press("pound")
	await frames(3)
	ok(h.crouching, "holding Pound on the ground is a crouch")
	x0 = h.global_position.x
	var lj: Dictionary = await jump_and_measure(h, 3)
	Ctl.release("pound")
	go(Vector3.ZERO)
	ok(lj["move"] == "long" and lj["x"] - x0 > plain_far + 1.0 and lj["top"] < plain["top"], "crouch while running, then jump: a long jump, lower and farther (%.1f against %.1f)" % [lj["x"] - x0, plain_far])
	# crouch slides to a stop
	drop_at(h, Vector3(4.5, 1.0, 7.5))
	await frames(30)
	go(Vector3.RIGHT)
	await frames(25)
	Ctl.press("pound")
	await frames(50)
	ok(Vector2(h.velocity.x, h.velocity.z).length() < 0.5, "a crouch while running slides to a stop")
	# backflip
	go(Vector3.ZERO)
	x0 = h.global_position.x
	var bf: Dictionary = await jump_and_measure(h, 3)
	Ctl.release("pound")
	ok(bf["move"] == "backflip" and bf["top"] - 1.0 > 4.0 and bf["x"] < x0 - 0.5, "crouch standing still, then jump: a backflip, very high and drifting back (%.1f high)" % (bf["top"] - 1.0))
	# side flip
	drop_at(h, Vector3(20.5, 1.0, 7.5))
	await frames(30)
	go(Vector3.RIGHT)
	await frames(30)
	go(Vector3.LEFT)
	await frames(3)
	x0 = h.global_position.x
	var sf: Dictionary = await jump_and_measure(h, 3)
	go(Vector3.ZERO)
	ok(sf["move"] == "sideflip" and sf["top"] - 1.0 > 3.5 and sf["x"] < x0, "slam the stick the other way and jump: a side flip, high and back the way you turned (%.1f high)" % (sf["top"] - 1.0))
	main.stop_play()

func cam_behind(h: CharacterBody3D) -> float:
	# 1 = the camera sits straight behind the way the hero is moving, -1 = straight in front
	var off: Vector3 = main.cam.global_position - h.global_position
	off.y = 0
	var v := Vector3(h.velocity.x, 0, h.velocity.z)
	return -off.normalized().dot(v.normalized())

func t_cam() -> void:
	arena()
	var h := await play()
	main.cam_chase = true
	drop_at(h, Vector3(3.5, 1.0, 11.5))
	await frames(4)
	var early := 0.0
	for i in 108:
		go(Vector3(1, 0, -1).normalized())       # keep heading the same way across the stage, like a player steering for a goal
		await frames(1)
		if i == 8:
			early = cam_behind(h)
	ok(early < 0.8 and cam_behind(h) > 0.95, "the chase camera swings round behind the hero as he runs (%.2f -> %.2f)" % [early, cam_behind(h)])
	go(Vector3.ZERO)
	await frames(10)
	var yaw0: float = main.cam_yaw
	await frames(40)
	ok(absf(main.cam_yaw - yaw0) < 0.01, "and holds still while he stands")
	# pinch zoom, with real touch events
	var ui: Control = main.play_ui
	var d0: float = main.cam_dist
	var vs: Vector2 = ui.size
	var pa := vs * Vector2(0.55, 0.3)
	var pb := vs * Vector2(0.75, 0.3)
	for t in [[5, pa], [6, pb]]:
		var ev := InputEventScreenTouch.new()
		ev.index = t[0]
		ev.position = t[1]
		ev.pressed = true
		ui._input(ev)
	var yaw_p: float = main.cam_yaw
	for i in 10:
		var dr := InputEventScreenDrag.new()
		dr.index = 6
		dr.position = pb + Vector2(12.0 * (i + 1), 0)
		dr.relative = Vector2(12, 0)
		ui._input(dr)
	await frames(2)
	var d_in: float = main.cam_dist
	for i in 10:
		var dr2 := InputEventScreenDrag.new()
		dr2.index = 6
		dr2.position = pb + Vector2(120.0 - 20.0 * (i + 1), 0)
		dr2.relative = Vector2(-20, 0)
		ui._input(dr2)
	await frames(2)
	var d_out: float = main.cam_dist
	for t in [5, 6]:
		var up := InputEventScreenTouch.new()
		up.index = t
		up.pressed = false
		ui._input(up)
	ok(d_in < d0 - 1.0 and d_out > d_in + 1.5 and absf(main.cam_yaw - yaw_p) < 0.01, "two fingers pinch the play camera in and out without turning it (%.1f -> %.1f -> %.1f)" % [d0, d_in, d_out])
	main.cam_dist = d0
	main.cam_chase = false
	drop_at(h, Vector3(10.5, 1.0, 7.5))
	yaw0 = main.cam_yaw
	go(Vector3.BACK)
	await frames(30)
	go(Vector3.ZERO)
	ok(absf(main.cam_yaw - yaw0) < 0.01, "with the camera set to Free it never turns by itself")
	main.stop_play()

func t_water() -> void:
	arena()
	for x in range(8, 13):
		for z in range(6, 9):
			for y in range(1, 6):
				put(Vector3i(x, y, z), "water")
	put(Vector3i(10, 2, 7), "coin")
	put(Vector3i(9, 1, 6), "grub")
	ok(stage.wet(Vector3i(10, 2, 7)) and stage.part_at(Vector3i(10, 2, 7)) == "coin" and stage.wet(Vector3i(9, 1, 6)), "a coin or enemy placed in water stays under water")
	put(Vector3i(12, 5, 8), "coin")
	stage.set_cell(Vector3i(12, 5, 8), null)
	ok(stage.part_at(Vector3i(12, 5, 8)) == "water", "erasing a coin that sits in water leaves the water")
	var h := await play()
	ok(stage._water_mi.mesh != null and not stage.solid_at(Vector3i(9, 1, 7)), "water is drawn and is not solid")
	drop_at(h, Vector3(10.5, 6.5, 7.5))
	await frames(45)
	ok(h.swimming and h.velocity.y >= -3.3 and h.global_position.y > 2.0, "the hero sinks slowly in water (falling at %.1f)" % h.velocity.y)
	await frames(90)
	ok(h.coins == 1 and stage.wet(Vector3i(10, 2, 7)), "collecting a coin under water leaves the water there")
	var y0: float = h.global_position.y
	await tap("jump", 2)
	await frames(8)
	ok(int(Sfx.counts.get("splash", 0)) >= 1 and int(Sfx.counts.get("swim", 0)) >= 1 and Sfx._streams.has("splash") and Sfx._streams.has("swim"), "water has its splash and swim-stroke sounds")
	ok(h.global_position.y > y0 + 0.3 and h.swimming, "tapping Jump is a swim stroke upward")
	drop_at(h, Vector3(8.8, 3.5, 7.5))
	await frames(4)
	go(Vector3.RIGHT)
	await frames(20)
	var sp := Vector2(h.velocity.x, h.velocity.z).length()
	go(Vector3.ZERO)
	ok(sp > 2.0 and sp < h.RUN * 0.7, "swimming is slower than running (%.1f)" % sp)
	drop_at(h, Vector3(10.5, 3.0, 7.5))
	var top := 0.0
	for i in 12:
		await tap("jump", 2)
		await frames(10)
		top = maxf(top, h.global_position.y)
	ok(top > 6.2, "strokes carry the hero up and out through the surface (reached %.1f)" % top)
	drop_at(h, Vector3(5.5, 1.0, 7.5))
	h.facing = 0.0
	h.set_power(3)
	await frames(30)
	await tap("fire", 2)
	await frames(60)
	var iced := 0
	for c in stage.grid:
		if stage.grid[c]["p"] == "ice":
			iced += 1
	ok(iced >= 1, "a frost shot freezes the water it hits into ice")
	main.stop_play()
	ok(stage.part_at(Vector3i(8, 1, 7)) == "water", "the design keeps its water after play")

func t_rails() -> void:
	arena()
	for x in range(8, 14):
		put(Vector3i(x, 3, 5), "rail")
		put(Vector3i(x, 1, 10), "rail")
	put(Vector3i(8, 4, 5), "grub")
	put(Vector3i(11, 4, 5), "coin")
	put(Vector3i(8, 2, 10), "stone")
	for x in range(15, 19):
		put(Vector3i(x, 1, 4), "rail")
	put(Vector3i(15, 2, 4), "spikes")
	var h := await play()
	var g := foe("grub")
	var coin: Node3D = null
	for a in main.actors.get_children():
		if a.get("kind") == "coin":
			coin = a
	var gx0: float = g.global_position.x
	var cx0: float = coin.position.x
	ok(stage.part_at(Vector3i(8, 2, 10)) == "" and stage.cells.has(Vector3i(8, 2, 10)), "a block set on a rail leaves the grid in play (and stays in the design)")
	drop_at(h, Vector3(8.5, 3.2, 10.5))
	await frames(60)
	ok(g.global_position.x > gx0 + 1.5 and absf(g.global_position.y - 4.0) < 0.1 and g.alive, "an enemy set on a rail rides along it (moved %.1f)" % (g.global_position.x - gx0))
	ok(absf(coin.position.x - cx0) > 1.5, "a coin set on a rail rides along it")
	ok(h.global_position.x > 10.0 and h.is_on_floor() and absf(h.global_position.y - 3.0) < 0.15, "a block set on a rail becomes a moving platform that carries the hero (x %.1f)" % h.global_position.x)
	var hp0: int = h.power
	h.power = 1
	drop_at(h, Vector3(3.5, 1.0, 3.5))
	await frames(5)
	var sp: Node3D = null
	for a in main.actors.get_children():
		if a.get("block") == "spikes":
			sp = a
	drop_at(h, sp.pos + Vector3(0, 0.9, 0))
	await frames(12)
	ok(h.power == 0 or h.invuln > 0.0, "spikes riding a rail still hurt")
	main.stop_play()
	ok(stage.part_at(Vector3i(8, 2, 10)) == "stone", "back in the editor the block is where it was put")

## A simple runner: heads for the goal, hops gaps, walls and hurting floor. Kept unhurt so only the layout is judged.
var _trace := false
var _stuck := 0
func bot_run(route: Array, max_frames: int) -> CharacterBody3D:
	var h := await play()
	var wp := 0
	var held := 0
	for i in max_frames:
		if h.won or h.dead or wp >= route.size():
			break
		h.invuln = 2.0
		h.jump_chain = 0           # the runner only uses plain jumps
		if h.holder != null and h.holder != main:
			await tap("jump", 2)       # a claw has him: let go
		var p: Vector3 = h.global_position
		var to: Vector3 = route[wp] - p
		to.y = 0
		if to.length() < 0.5:
			wp += 1
			continue
		var dir := to.normalized()
		go(dir)
		if not h.is_on_floor() and h.velocity.y < 0.0 and h.holder == null:
			# coming down (say after bouncing off an enemy): don't sail on into a drop when there is ground right here
			var here_ok: bool = stage.floor_below(p + Vector3(0, 0.3, 0)) > p.y - 4.0
			var ahead_pit: bool = stage.floor_below(p + dir * 1.1 + Vector3(0, 0.3, 0)) < p.y - 6.0
			if here_ok and ahead_pit:
				go(Vector3.ZERO)
		if h.is_on_floor() and held == 0:
			# look along the way ahead: where does trouble start (a drop, hurting floor, a wall) and where is it safe again?
			var bad_from := -1.0
			var safe_at := -1.0
			var wall := false
			var on_thing: bool = stage.floor_below(p + Vector3(0, 0.3, 0)) < p.y - 0.6      # riding a seesaw or a cart
			var d := 0.3
			var lift := 0.0                 # a slope ahead is walked up, not jumped
			var last_ramp := Vector3i(-99, 0, 0)
			while d < 6.0:
				var a: Vector3 = p + dir * d + Vector3(0, 0.3 + lift, 0)
				var ac: Vector3i = stage.cell_of(a)
				if Parts.wedge(stage.part_at(ac)) and ac != last_ramp:
					last_ramp = ac
					lift += 1.0
					d += 0.2
					continue
				var solid_ahead: bool = stage.solid_at(ac) and ac != last_ramp
				var under: String = stage.part_at(ac + Vector3i(0, -1, 0))
				var bad: bool = solid_ahead or stage.floor_below(a) < p.y + lift - 1.6 or under in ["spikes", "burner"]
				if bad and bad_from < 0.0:
					bad_from = d
					wall = solid_ahead
				elif not bad and bad_from >= 0.0:
					safe_at = d
					break
				d += 0.2
			var tube_near := false
			for d2 in [0.3, 0.9]:
				if stage.part_at(stage.cell_of(p + dir * d2 + Vector3(0, 0.5, 0))) == "tube":
					tube_near = true
			var jump: bool = bad_from >= 0.0 and bad_from <= (0.5 if wall else 0.9) and not tube_near
			if h.is_on_wall() and not tube_near:
				jump = true
				wall = true
			if on_thing:
				# on a seesaw or cart: keep walking and let it tip; only hop if really stuck against the far edge
				_stuck = _stuck + 1 if h.is_on_wall() else 0
				jump = _stuck > 30
				if jump:
					_stuck = 0
			else:
				_stuck = 0
			if jump:
				# the shortest hop that clears it and comes down on safe ground
				var need: float = (safe_at if safe_at > 0.0 else 4.6) + 0.45
				held = 22
				for opt in [[2, 2.9], [6, 3.35], [10, 3.9], [16, 4.35]]:
					if wall and opt[0] < 6:
						continue
					if opt[1] < need:
						continue
					var land: Vector3 = p + dir * opt[1] + Vector3(0, 0.3, 0)
					var land_ok := true
					for back in [0.0, 0.45]:
						var lp: Vector3 = land - dir * back
						if stage.floor_below(lp) < p.y - 1.6 or stage.part_at(stage.cell_of(lp) + Vector3i(0, -1, 0)) in ["spikes", "burner"]:
							land_ok = false
					if land_ok:
						held = opt[0]
						break
				Ctl.press("jump")
		if held > 0:
			held -= 1
			if held == 0:
				Ctl.release("jump")
		if _trace and i % 4 == 0:
			print("T ", i, " ", h.global_position.snapped(Vector3(0.01, 0.01, 0.01)), " fl ", h.is_on_floor(), " hold ", h.holder != null, " held ", held)
		await frames(1)
	Ctl.release("jump")
	go(Vector3.ZERO)
	return h

func t_auto() -> void:
	var foes := {}
	var all_ok := true
	var kinds := {}
	for lv in AutoBuild.LEVELS:
		foes[lv] = 0
		for sd in [1, 2, 3, 4, 5, 6]:
			if main.mode == "play":
				main.stop_play()
			var info: Dictionary = AutoBuild.build(stage, lv, sd)
			foes[lv] += stage.count_enemies()
			for k in info["chunks"]:
				kinds[k] = true
			if stage.find_part("start").size() != 1 or stage.find_part("goal").size() != 1 or stage.find_part("boss").size() != 1 or not info["checkpoint"] \
					or stage.count_parts() > Parts.LIMIT_TOTAL or stage.count_enemies() > Parts.LIMIT_ENEMIES:
				all_ok = false
				print("    bad build ", lv, " seed ", sd, " parts ", stage.count_parts(), " enemies ", stage.count_enemies())
	ok(all_ok, "every auto build has one start, a checkpoint, one boss and one goal, inside the parts limits")
	ok(foes["easy"] < foes["medium"] and foes["medium"] < foes["hard"], "Medium has more enemies than Easy, and Hard more than Medium (%d / %d / %d over six stages)" % [foes["easy"], foes["medium"], foes["hard"]])
	var len_e: int = AutoBuild.build(stage, "easy", 9)["chunks"].size()
	var len_m: int = AutoBuild.build(stage, "medium", 9)["chunks"].size()
	var len_h: int = AutoBuild.build(stage, "hard", 9)["chunks"].size()
	ok(len_m > len_e + 3 and len_h > len_m + 3, "Medium is much longer than Easy, and Hard longer again (%d / %d / %d pieces)" % [len_e, len_m, len_h])
	ok(kinds.size() >= 19, "the middle is put together from many different pieces (%d kinds seen)" % kinds.size())
	var a1: Dictionary = AutoBuild.build(stage, "medium", 77)
	var d1 := JSON.stringify(stage.to_data())
	AutoBuild.build(stage, "medium", 78)
	var d2 := JSON.stringify(stage.to_data())
	AutoBuild.build(stage, "medium", 77)
	ok(d1 != d2 and d1 == JSON.stringify(stage.to_data()) and a1["level"] == "medium", "each build is different, and the same number gives the same stage back")
	for lv in AutoBuild.LEVELS:
		var wins := 0
		var where := ""
		for sd in [11, 12, 13, 14, 15, 16]:
			if main.mode == "play":
				main.stop_play()
			var inf: Dictionary = AutoBuild.build(stage, lv, sd)
			var h := await bot_run(inf["route"], 4200)
			if h.won:
				wins += 1
			else:
				where += " seed %d stopped at %s dead %s spans %s;" % [sd, str(h.global_position), str(h.dead), str(inf["spans"])]
			main.stop_play()
		ok(wins == 6, "a scripted hero can run every %s auto build from start to goal (%d of 6)%s" % [lv, wins, where])
	ed.auto_build("hard", 5)
	ok(ed.last_auto.get("level", "") == "hard" and stage.rules["time"] == 300 and stage.find_part("boss").size() == 1, "the editor's Auto build makes a Hard stage with its time limit")

func t_sounds() -> void:
	var missing := []
	for n in Sfx.NAMES:
		if not Sfx.has(n):
			missing.append(n)
	ok(missing.is_empty(), "every sound file loads (%d sounds) %s" % [Sfx.NAMES.size(), str(missing)])
	for th in Parts.THEME_LIST:
		if not ResourceLoader.exists("res://assets/sfx/amb_%s.mp3" % th):
			missing.append(th)
	ok(missing.is_empty(), "every theme has its background sound")
	# everything the earlier tests did should have asked for its sound
	# a few sounds need their own little set-up
	arena()
	var hh := await play()
	hh.shield_t = 0.2
	main.time_left = 2.5
	await frames(80)
	main.stop_play()
	ed._toggle_parts()
	ed._toggle_parts()
	ed._save()
	arena()
	put(Vector3i(6, 1, 4), "ember")
	put(Vector3i(14, 1, 9), "boss", {"c": "jumper", "r": 2})
	ed._group = []
	ed.erase(Vector3i(6, 0, 12))
	ed._commit()
	hh = await play()
	drop_at(hh, Vector3(6.5, 1.0, 4.5))
	await frames(6)
	ok(hh.power == 2 and int(Sfx.counts.get("ember_get", 0)) > 0, "picking up the ember canister plays its flame sound")
	hh.set_power(3)
	Ctl.press("fire")
	await frames(36)
	Ctl.release("fire")
	await frames(4)
	ok(int(Sfx.counts.get("frost_blast", 0)) > 0, "a charged frost shot plays the ice blast")
	var q0 := int(Sfx.counts.get("quake", 0))
	drop_at(hh, Vector3(9.5, 1.0, 9.5))
	for i in 300:
		await frames(1)
		hh.invuln = 1.0
		if int(Sfx.counts.get("quake", 0)) > q0:
			break
	ok(int(Sfx.counts.get("quake", 0)) > q0, "the jumper boss landing plays the ground shake")
	main.stop_play()
	var silent := []
	for n in Sfx.NAMES:
		if int(Sfx.counts.get(n, 0)) == 0:
			silent.append(n)
	ok(silent.is_empty(), "each sound was triggered by its action during the tests %s" % str(silent))
	arena()
	put(Vector3i(9, 1, 7), "grub", {"r": 1})
	pen(Vector3i(9, 1, 7))
	var h := await play()
	var before := int(Sfx.counts.get("stomp", 0))
	var tw := int(Sfx.counts.get("twirl", 0))
	await stomp(h, foe("grub"))
	await frames(4)
	ok(int(Sfx.counts.get("stomp", 0)) == before + 1, "a stomp plays the stomp sound once")
	drop_at(h, Vector3(4.5, 1.0, 4.5))
	await frames(10)
	await tap("twirl", 2)
	await frames(5)
	ok(int(Sfx.counts.get("twirl", 0)) == tw + 1, "a twirl plays the twirl sound")
	main.stop_play()
	ed.toggle_sound()
	ok(not Sfx.on, "the Rules panel can turn sound off")
	ed.toggle_sound()

func t_demo() -> void:
	Demo.build(stage)
	ok(stage.find_part("start").size() == 1 and stage.find_part("goal").size() == 1, "sample stage has a start and a goal")
	var h := await play()
	var route := [Vector3(4.5, 0, 23.5), Vector3(45.5, 0, 23.5), Vector3(45.5, 0, 17.5), Vector3(36.5, 0, 17.5)]
	var wp := 0
	var held := 0
	for i in 2400:
		if h.won or h.dead or wp >= route.size():
			break
		var to: Vector3 = route[wp] - h.global_position
		to.y = 0
		if to.length() < 0.35:
			wp += 1
			continue
		go(to.normalized())
		if h.is_on_floor() and h.is_on_wall() and held == 0:
			Ctl.press("jump")
			held = 14
		if held > 0:
			held -= 1
			if held == 0:
				Ctl.release("jump")
		await frames(1)
	ok(h.won, "a scripted hero plays the sample stage from start to goal (coins %d)" % h.coins)
	if not h.won:
		print("    stopped at ", h.global_position, " waypoint ", wp, " dead ", h.dead)
	go(Vector3.ZERO)
	main.stop_play()

func t_terrain() -> void:
	arena()
	ed._set_tool("terrain")
	var tr: Node3D = stage.terrain
	ok(tr.is_flat() and tr.height_at(10.5, 7.5) < -50.0, "a new stage has flat, untouched land")
	ed.set_brush("raise")
	ed.brush_size = 3.0
	for i in 20:
		ed.brush_at(Vector2(10, 7), 0.25)
	stage.flush()
	var top: float = tr.height_at(10.0, 7.0)
	ok(top > 5.5 and tr.height_at(12.0, 7.0) < top and tr.height_at(12.0, 7.0) > 1.0, "the Raise brush pushes up a rounded hill (peak %.1f)" % top)
	ok(absf(stage.floor_below(Vector3(10, 12, 7)) - top) < 0.05, "the hill counts as floor for enemies and shadows")
	var h := await play()
	drop_at(h, Vector3(10.0, top + 2.0, 7.0))
	await frames(50)
	ok(h.is_on_floor() and absf(h.global_position.y - top) < 0.4, "the hero stands on top of the hill (%.2f)" % h.global_position.y)
	ok(not h.sliding, "grass does not make you slide")
	main.stop_play()
	ed.set_brush("smooth")
	for i in 30:
		ed.brush_at(Vector2(10, 7), 0.5)
	ok(tr.height_at(10.0, 7.0) < top - 0.3, "the Smooth brush softens the peak (%.1f)" % tr.height_at(10.0, 7.0))
	ed.set_brush("dig")
	ed._group = []
	for i in 12:
		ed.brush_at(Vector2(16, 5), 0.25)
	ed._commit()
	stage.flush()
	ok(tr.height_at(16.0, 5.0) < 0.6 and not stage.cells.has(Vector3i(16, 0, 5)), "the Dig brush cuts a valley below the floor and takes the ground with it (%.2f)" % tr.height_at(16.0, 5.0))
	ok(stage.cells.has(Vector3i(5, 0, 10)), "ground away from the brush is left alone")
	ed.set_brush("snow")
	ed.brush_at(Vector2(10, 7), 1.0)
	ok(tr.snow_at(10.0, 7.0) and not tr.snow_at(18.0, 10.0), "the Snow brush paints snow only where it touches")
	ed.set_brush("grass")
	ed.brush_at(Vector2(10, 7), 1.0)
	ok(not tr.snow_at(10.0, 7.0), "the Grass brush paints it back")
	# a real stroke on the screen, then Undo
	var before: PackedFloat32Array = tr.h.duplicate()
	ed.set_brush("raise")
	var sp: Vector2 = main.cam.unproject_position(Vector3(6, 1, 9))
	ed._stroke_begin(sp)
	for i in 20:
		ed._process(0.05)
	ed._stroke_end()
	ok(tr.height_at(6.0, 9.0) > 2.0, "holding the brush on the screen keeps raising the land (%.1f)" % tr.height_at(6.0, 9.0))
	ed.undo()
	ok(tr.h == before, "Undo puts the land back")
	var data: Dictionary = stage.to_data()
	var txt := JSON.stringify(data)
	stage.clear_all()
	ok(tr.is_flat(), "clearing the stage flattens the land")
	stage.from_data(JSON.parse_string(txt))
	ok(absf(tr.height_at(10.0, 7.0) - data["terrain"]["h"][tr._i(10, 7)]) < 0.02, "the land is saved and loaded with the stage")
	ed._set_tool("build")
	# the snow mountain: ride the slide from the summit to the goal
	Demo.snow(stage)
	main.apply_theme()
	ok(stage.rules["theme"] == "snow" and stage.find_part("start").size() == 1 and stage.find_part("goal").size() == 1, "the snow slide stage has a start on the summit and a goal")
	h = await play()
	ok(h.global_position.y > 11.0, "the hero starts on the summit (%.1f)" % h.global_position.y)
	var slid := 0
	var fast := 0.0
	var wp := 1
	for i in 2400:
		if h.won or h.dead:
			break
		wp = i
		var aim: Vector2 = Demo.slide_ahead(Vector2(h.global_position.x, h.global_position.z), 4.0)
		var to := Vector3(aim.x - h.global_position.x, 0, aim.y - h.global_position.z)
		go(to.normalized())
		if h.sliding:
			slid += 1
			fast = maxf(fast, Vector2(h.velocity.x, h.velocity.z).length())
		await frames(1)
	ok(slid > 120 and fast > 9.0, "the hero slides down the snow (%d frames, top speed %.1f)" % [slid, fast])
	ok(h.won, "the slide carries the hero from the summit to the goal (coins %d)" % h.coins)
	if not h.won:
		print("    stopped at ", h.global_position, " waypoint ", wp, " dead ", h.dead)
	go(Vector3.ZERO)
	main.stop_play()
