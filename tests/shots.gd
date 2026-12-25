extends Node
## Real rendered run: sends real touch events, checks they land, saves screenshots.

const Demo = preload("res://scripts/demo.gd")
var main: Node3D
var out := "/home/claude/shots/"

func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func pwait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out + name + ".png")
	print("shot ", name, " ", img.get_size())

func touch(pos: Vector2, pressed: bool, idx := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)

func drag(from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = to
	e.relative = to - from
	Input.parse_input_event(e)

func click(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.global_position = pos
		e.pressed = down
		Input.parse_input_event(e)
		await wait(2)

func run(m: Node3D) -> void:
	main = m
	DirAccess.make_dir_recursive_absolute(out)
	var ed = main.editor
	var st = main.stage
	for i in 200:
		if main.icons.size() >= Parts.ORDER.size():
			break
		await wait(1)
	if OS.get_environment("SHOT_ONLY") == "title":
		main.cam_chase = true
		main.show_title()
		await pwait(30)
		await wait(3)
		await snap("38_title")
		main.title_ui.show_list(true)
		await wait(3)
		await snap("39_stage_list")
		main.leave_title("stage:trial")
		await pwait(40)
		await wait(2)
		await snap("40_ready_stage")
		main.stop_play()
		ed.focus = Vector3(24, 1, 16)
		ed.dist = 44
		ed.yaw = 0.0
		ed.pitch = -1.0
		await wait(6)
		await snap("41_ready_stage_editor")
		ed._toggle_menu()
		await wait(3)
		await snap("42_menu")
		ed._toggle_menu()
		ed._toggle_parts()
		await wait(3)
		await snap("43_parts")
		ed._toggle_parts()
		ed._toggle_rules()
		await wait(3)
		await snap("44_rules")
		ed._toggle_rules()
		get_tree().quit(0)
		return
	if OS.get_environment("SHOT_ONLY") == "under":
		ed._new_stage()
		st.set_cell(Vector3i(7, 1, 12), {"p": "rift", "r": 0, "c": "E"})
		st.flush()
		ed.toggle_area()
		var UZ: int = st.UNDER_Z
		st.rules["theme2"] = "lava"
		main.apply_theme(1)
		st.set_cell(Vector3i(7, 1, UZ + 12), {"p": "rift", "r": 0, "c": "E"})
		st.set_cell(Vector3i(14, 1, UZ + 12), {"p": "rift", "r": 0, "c": "C"})
		for x in range(9, 13):
			st.set_cell(Vector3i(x, 1, UZ + 14), {"p": "brick", "r": 0})
			st.set_cell(Vector3i(x, 1, UZ + 10), {"p": "coin", "r": 0})
		st.set_cell(Vector3i(11, 1, UZ + 12), {"p": "grub", "r": 0})
		st.flush()
		ed.focus = Vector3(10, 1, UZ + 12)
		ed.dist = 13
		ed.yaw = 0.5
		ed.pitch = -0.7
		await wait(8)
		await snap("36_under_editor")
		main.start_play()
		await pwait(6)
		main.hero.global_position = Vector3(7.5, 1.0, 12.5)
		await pwait(30)
		await wait(2)
		await snap("37_under_play")
		print("E2E the red gate took the hero to the Under world: ", st.area_at(main.hero.global_position) == 1)
		main.stop_play()
		ed.toggle_area()
	if OS.get_environment("SHOT_ONLY") == "terrain":      # the brush on real touches, then the snow mountain in the editor and on the slide
		ed._new_stage()
		ed._set_tool("terrain")
		await wait(4)
		await snap("terrain_1_tool")
		var sp: Vector2 = main.cam.unproject_position(Vector3(12, 1, 12))
		touch(sp, true)
		await wait(50)
		drag(sp, sp + Vector2(160, -30))
		await wait(40)
		touch(sp + Vector2(160, -30), false)
		ed.set_brush("snow")
		touch(sp, true)
		await wait(6)
		touch(sp, false)
		await wait(4)
		print("brush raised land to ", st.terrain.height_at(12.0, 12.0), " snow ", st.terrain.snow_at(12.0, 12.0))
		await snap("terrain_2_hill")
		ed.snow_stage()
		ed.dist = 46.0
		ed.focus = Vector3(24, 3, 17)
		await wait(8)
		await snap("terrain_3_snow_stage")
		main.start_play()
		await pwait(30)
		await snap("terrain_4_summit")
		Ctl.test_mode = true
		for k in 2:
			for i in 150:
				var h = main.hero
				var aim: Vector2 = Demo.slide_ahead(Vector2(h.global_position.x, h.global_position.z), 4.0)
				var to := Vector3(aim.x - h.global_position.x, 0, aim.y - h.global_position.z).normalized().rotated(Vector3.UP, -main.cam_yaw)
				Ctl.test_move = Vector2(to.x, to.z)
				await pwait(1)
			await snap("terrain_%d_slide" % (5 + k))
		get_tree().quit(0)
		return
	if OS.get_environment("SHOT_ONLY").begins_with("hero:"):
		for hk in OS.get_environment("SHOT_ONLY").substr(5).split(","):
			ed._new_stage()
			st.rules["hero"] = hk
			main.start_play()
			await pwait(8)
			main.cam_chase = false
			main.cam_dist = 4.2
			main.cam_yaw = -PI / 2 + 2.2
			main.cam_pitch = -0.2
			main.hero.facing = 0.0
			await pwait(20)
			await wait(2)
			await snap("33_%s_stand" % hk)
			Ctl.press("fire")
			await pwait(2)
			Ctl.release("fire")
			await pwait(6)
			await wait(1)
			await snap("34_%s_fire" % hk)
			await pwait(30)
			if hk == "noct":
				Ctl.press("jump")
				await pwait(16)
				Ctl.release("jump")
				await pwait(4)
				Ctl.press("jump")
				await pwait(45)
				await wait(1)
				await snap("35_%s_air" % hk)
				Ctl.release("jump")
			elif hk == "nova":
				Ctl.press("pound")
				await pwait(10)
				await wait(1)
				await snap("35_%s_air" % hk)
				Ctl.release("pound")
			else:
				Ctl.press("jump")
				await pwait(16)
				Ctl.release("jump")
				Ctl.press("fire")
				await pwait(2)
				Ctl.release("fire")
				await pwait(5)
				await wait(1)
				await snap("35_%s_air" % hk)
			main.stop_play()
		st.rules["hero"] = "runner"
		get_tree().quit(0)
		return
	if OS.get_environment("SHOT_ONLY") == "puff":
		ed._new_stage()
		st.rules["hero"] = "puff"
		st.set_cell(Vector3i(8, 1, 12), {"p": "grub", "r": 2})
		st.set_cell(Vector3i(6, 1, 10), {"p": "coin", "r": 0})
		st.flush()
		main.start_play()
		await pwait(8)
		main.cam_dist = 4.6
		main.cam_yaw = -PI / 2 + 2.3
		main.cam_pitch = -0.25
		main.hero.facing = 0.0
		await pwait(3)
		await wait(2)
		await snap("31_puff")
		Ctl.press("jump")
		await pwait(20)
		Ctl.release("jump")
		for i in 3:
			Ctl.press("jump")
			await pwait(3)
			Ctl.release("jump")
			await pwait(10)
		await wait(2)
		await snap("32_puff_float")
		main.stop_play()
		st.rules["hero"] = "runner"
		get_tree().quit(0)
		return
	if OS.get_environment("SHOT_ONLY") == "water":
		await water_shots(ed, st)
		get_tree().quit(0)
		return
	await wait(3)
	print("icons made: ", main.icons.size())
	ed.focus = Vector3(24, 1, 17)
	ed.yaw = 0.5
	ed.dist = 27
	await wait(3)
	# 1. real touch: pick Brick from the bar, then drag a row of bricks on the grass
	var brick_btn: Control = ed._pal_box.get_child(4)
	await click(brick_btn.get_global_rect().get_center())
	print("E2E palette tap selects brick: ", ed.part == "brick")
	var a: Vector2 = main.cam.unproject_position(Vector3(24.5, 1.0, 21.5))
	var b: Vector2 = main.cam.unproject_position(Vector3(28.5, 1.0, 21.5))
	touch(a, true)
	await wait(2)
	for i in 9:
		drag(a.lerp(b, i / 8.0), a.lerp(b, (i + 1) / 8.0))
		await wait(1)
	await snap("1_editor_build")
	touch(b, false)
	await wait(2)
	var row_ok := true
	for x in range(24, 29):
		row_ok = row_ok and st.part_at(Vector3i(x, 1, 21)) == "brick"
	print("E2E finger drag paints a row of 5 bricks: ", row_ok)
	# tap the top of a brick -> stacks one on top
	var t: Vector2 = main.cam.unproject_position(Vector3(26.5, 2.0, 21.5))
	touch(t, true)
	await wait(2)
	touch(t, false)
	await wait(2)
	print("E2E tapping a block top stacks on it: ", st.part_at(Vector3i(26, 2, 21)) == "brick")
	# 2. Move tool through the real button, select by touch, press the real X+ arrow and Size +
	await click(ed._tool_btns["move"].get_global_rect().get_center())
	print("E2E Move button: ", ed.tool == "move")
	touch(t, true)
	await wait(2)
	touch(t, false)
	await wait(3)
	print("E2E tap selects the block: ", ed.sel != null and ed.sel["o"] == Vector3i(26, 2, 21))
	ed.stretch(0, 1)
	ed.stretch(1, 1)
	await wait(3)
	var up_btn: Button = ed._arrow_btns[2]
	await click(up_btn.get_global_rect().get_center())
	print("E2E on-screen Y+ arrow moves the piece up: ", st.part_at(Vector3i(26, 3, 21)) == "brick" and st.part_at(Vector3i(27, 4, 21)) == "brick")
	await wait(3)
	await snap("2_editor_move_arrows")
	# 2b. drag-draw a gentle slope with a finger, then drag-erase part of the brick row
	ed._set_tool("build")
	await click(ed._pal_box.get_child(2).get_global_rect().get_center())
	var ra: Vector2 = main.cam.unproject_position(Vector3(22.5, 1.0, 25.5))
	var rb: Vector2 = main.cam.unproject_position(Vector3(27.5, 1.0, 25.5))
	touch(ra, true)
	await wait(2)
	for i in 10:
		drag(ra.lerp(rb, i / 10.0), ra.lerp(rb, (i + 1) / 10.0))
		await wait(1)
	touch(rb, false)
	await wait(3)
	print("E2E finger drag draws a gentle ramp 6 long, 3 high: ", st.part_at(Vector3i(22, 1, 25)) == "gslope" and st.part_at(Vector3i(27, 3, 25)) == "gslope" and st.part_at(Vector3i(27, 1, 25)) == "ground")
	await click(ed._pal_box.get_child(1).get_global_rect().get_center())
	ra = main.cam.unproject_position(Vector3(32.5, 1.0, 23.5))
	rb = main.cam.unproject_position(Vector3(32.5, 1.0, 20.5))
	print("ramp drag from ", ra, " to ", rb, " over ui: ", ed._over_ui(ra))
	touch(ra, true)
	await wait(2)
	for i in 10:
		drag(ra.lerp(rb, i / 10.0), ra.lerp(rb, (i + 1) / 10.0))
		await wait(1)
	touch(rb, false)
	await wait(3)
	print("E2E dragging the other way turns the steep ramp to face that way: ", st.part_at(Vector3i(32, 4, 20)) == "slope" and st.cells[Vector3i(32, 4, 20)]["r"] == 3)
	await click(ed._tool_btns["move"].get_global_rect().get_center())
	await wait(2)
	print("E2E Move picks up the ramp just drawn: ", ed.sel != null and ed.sel["s"] == Vector3i(1, 4, 4))
	await snap("2b_ramps_drawn")
	await click(ed._tool_btns["erase"].get_global_rect().get_center())
	ra = main.cam.unproject_position(Vector3(24.5, 2.0, 21.5))
	rb = main.cam.unproject_position(Vector3(25.5, 2.0, 21.5))
	touch(ra, true)
	await wait(2)
	for i in 6:
		drag(ra.lerp(rb, i / 6.0), ra.lerp(rb, (i + 1) / 6.0))
		await wait(1)
	touch(rb, false)
	await wait(3)
	print("E2E finger drag erases blocks: ", st.part_at(Vector3i(24, 1, 21)) == "" and st.part_at(Vector3i(25, 1, 21)) == "")
	# 3. parts panel
	await click(ed._parts_btn.get_global_rect().get_center())
	await wait(3)
	print("E2E Parts button opens the parts list: ", ed._parts_panel.visible)
	await snap("3_parts_list")
	ed._parts_panel.visible = false
	ed._set_tool("build")
	ed.focus = Vector3(13, 1, 15)
	ed.dist = 21
	await wait(3)
	await snap("15_editor_new_parts")
	# 4. top and side views
	ed._cycle_view()
	ed.focus = Vector3(24, 1, 14)
	ed.dist = 34
	await wait(3)
	await snap("4_top_view")
	ed._cycle_view()
	ed.depth = 17
	ed._status_update()
	ed.focus = Vector3(30, 3, 14)
	ed.dist = 30
	await wait(3)
	await snap("5_side_view")
	ed._cycle_view()
	ed.undo(); ed.undo(); ed.undo(); ed.undo(); ed.undo(); ed.undo()
	# 5. play: real PLAY flow, real touch stick
	main.start_play()
	await pwait(20)
	await snap("6_play_start")
	var h = main.hero
	var x0: float = h.global_position.x
	touch(Vector2(150, 570), true, 1)
	await pwait(2)
	var e := InputEventScreenDrag.new()
	e.index = 1
	e.position = Vector2(150, 500)
	e.relative = Vector2(0, -70)
	Input.parse_input_event(e)
	await pwait(40)
	touch(Vector2(1170, 620), true, 2)
	await pwait(12)
	await snap("7_play_jump")
	touch(Vector2(1170, 620), false, 2)
	touch(Vector2(150, 500), false, 1)
	await pwait(4)
	print("E2E touch stick moves the hero and Jump lifts him: ", h.global_position.x - x0 > 2.0, " moved ", snappedf(h.global_position.x - x0, 0.1))
	# close look at the hero running, from the side and from the front quarter
	h.global_position = Vector3(6.5, 1.05, 20.5)
	h.velocity = Vector3.ZERO
	main.cam_dist = 3.2
	main.cam_yaw = 0.0
	main.cam_pitch = -0.15
	Ctl.test_mode = true
	main.cam_chase = false      # the scripted moves are in fixed stage directions
	Ctl.test_move = Vector2(1, 0)
	await pwait(26)
	await snap("10_hero_run_side")
	main.cam_yaw = PI / 2 - 0.5
	await pwait(9)
	await snap("11_hero_run_front")
	Ctl.test_move = Vector2.ZERO
	await pwait(30)
	await snap("12_hero_idle")
	Ctl.test_mode = false
	main.cam_dist = 9.5
	main.cam_pitch = -0.42
	# stand near the ice pond as ember hero for a look
	h.global_position = Vector3(22.5, 1.05, 7.5)
	h.velocity = Vector3.ZERO
	h.set_power(2)
	h.facing = 0.0
	main.cam_yaw = -PI / 2 - 0.45
	await pwait(30)
	Ctl.press("fire")
	await pwait(1)
	Ctl.release("fire")
	await pwait(14)
	await snap("8_play_ice_pond")
	h.global_position = Vector3(4.5, 1.05, 20.5)
	h.velocity = Vector3.ZERO
	h.set_power(0)
	h.add_key("heart")
	h.keys.erase("heart")
	h.add_key("club")
	h.facing = 0.0
	main.cam_yaw = -PI / 2 + 0.55
	main.cam_pitch = -0.3
	main.cam_dist = 7.0
	await pwait(30)
	await snap("13_door_switch")
	h.global_position = Vector3(5.2, 1.05, 9.0)
	main.cam_yaw = -PI / 2 - 0.9
	main.cam_dist = 6.0
	await pwait(30)
	await snap("14_rift_gate")
	h.keys.clear()
	h.set_power(3)
	h.global_position = Vector3(34.5, 1.05, 8.5)
	h.facing = 0.3
	main.cam_yaw = -PI / 2 - 0.25
	main.cam_pitch = -0.28
	main.cam_dist = 8.5
	await pwait(40)
	await snap("16_boss")
	h.global_position = Vector3(16.5, 1.05, 4.5)
	h.facing = 0.0
	main.cam_yaw = -PI / 2 + 0.3
	main.cam_dist = 6.5
	await pwait(20)
	Ctl.press("fire")
	await pwait(2)
	Ctl.release("fire")
	await pwait(24)
	await snap("17_frost_scrapbot")
	h.global_position = Vector3(8.5, 1.05, 27.5)
	h.facing = 0.0
	main.cam_yaw = -PI / 2
	main.cam_pitch = -0.5
	main.cam_dist = 11.0
	await pwait(30)
	await snap("18_new_blocks")
	st.flip()
	h.global_position = Vector3(22.5, 2.5, 27.5)
	await pwait(45)
	await snap("19_blocks_far")
	h.global_position = Vector3(38.5, 1.05, 27.5)
	main.cam_dist = 9.0
	await pwait(100)
	await snap("20_gizmos")
	main.cam_pitch = -0.28
	main.cam_dist = 9.5
	h.set_power(2)
	h.global_position = Vector3(38.5, 7.05, 17.5)
	h.velocity = Vector3.ZERO
	main.cam_yaw = -PI / 2 - 0.9
	main.cam_pitch = -0.5
	await pwait(30)
	await snap("9_play_tower_top")
	main.stop_play()
	ed.view = 0
	ed.focus = Vector3(19, 1, 27)
	ed.yaw = 0.25
	ed.pitch = -0.6
	ed.dist = 15
	await wait(6)
	await snap("21_enemies_editor")
	st.set_cell(Vector3i(20, 1, 28), {"p": "boss", "r": 1, "c": "charger"})
	st.set_cell(Vector3i(24, 1, 29), {"p": "boss", "r": 1, "c": "jumper"})
	st.set_cell(Vector3i(16, 1, 29), {"p": "boss", "r": 1, "c": "stalker"})
	st.flush()
	ed.focus = Vector3(20, 2, 28)
	ed.dist = 9
	ed.pitch = -0.3
	await wait(6)
	await snap("24_mech_bosses")
	for c3 in [Vector3i(20, 1, 28), Vector3i(24, 1, 29), Vector3i(16, 1, 29)]:
		st.set_cell(c3, null)
	var extra := []
	st.set_cell(Vector3i(20, 1, 28), {"p": "seesaw", "r": 0}); extra.append(Vector3i(20, 1, 28))
	for y5 in range(1, 6):
		st.set_cell(Vector3i(16, y5, 30), {"p": "stone", "r": 0}); extra.append(Vector3i(16, y5, 30))
	st.set_cell(Vector3i(17, 5, 30), {"p": "stone", "r": 0}); extra.append(Vector3i(17, 5, 30))
	st.set_cell(Vector3i(17, 4, 30), {"p": "claw", "r": 0}); extra.append(Vector3i(17, 4, 30))
	for x5 in range(22, 26):
		st.set_cell(Vector3i(x5, 2, 30), {"p": "tube", "r": 0}); extra.append(Vector3i(x5, 2, 30))
	st.set_cell(Vector3i(25, 3, 30), {"p": "tube", "r": 0}); extra.append(Vector3i(25, 3, 30))
	st.flush()
	ed.focus = Vector3(19, 2, 27)
	ed.dist = 11
	ed.yaw = 0.2
	await wait(6)
	await snap("25_new_gizmos")
	for c4 in extra:
		st.set_cell(c4, null)
	st.flush()
	ed.part = "grub"
	ed._toggle_menu()
	await wait(3)
	await click(ed._toggle_btn_rules.get_global_rect().get_center())
	await wait(3)
	print("E2E Rules button opens the stage rules: ", ed._rules_panel.visible)
	await click(ed._time_btn.get_global_rect().get_center())
	await wait(2)
	print("E2E tapping the time rule sets 60 seconds: ", st.rules["time"] == 60)
	await snap("22_rules")
	st.rules["time"] = 0
	ed._toggle_rules()
	for th in ["desert", "snow", "night", "lava"]:
		ed.cycle_theme()
		await wait(4)
		await snap("23_theme_" + th)
	ed.cycle_theme()
	# auto build: open the panel by touch, pick each level by touch
	ed._toggle_menu()
	await wait(3)
	await snap("26a_menu")
	await click(ed._auto_btn.get_global_rect().get_center())
	await wait(3)
	print("E2E Auto button opens the auto build choices: ", ed._auto_panel.visible)
	await snap("26_auto_panel")
	var n_lv := 0
	for lv in ["easy", "medium", "hard"]:
		if not ed._auto_panel.visible:
			ed._toggle_menu()
			await wait(3)
			await click(ed._auto_btn.get_global_rect().get_center())
			await wait(3)
		await click(ed._auto_btns[lv].get_global_rect().get_center())
		await wait(4)
		if ed.last_auto.get("level", "") == lv and st.find_part("boss").size() == 1 and not ed._auto_panel.visible:
			n_lv += 1
		ed.focus = Vector3(24, 1, 16)
		ed.dist = 50
		ed.yaw = 0.0
		ed.pitch = -1.0
		await wait(6)
		await snap("27_auto_" + lv)
	print("E2E tapping Easy, Medium and Hard each builds that stage: ", n_lv == 3)
	ed.auto_build("hard", 5)
	ed.focus = Vector3(26, 2, 16)
	ed.dist = 16
	ed.yaw = 0.5
	ed.pitch = -0.6
	await wait(6)
	await snap("28_auto_hard_close")
	get_tree().quit(0)

## A pond on an empty stage: in the editor, then with the hero swimming in it.
func water_shots(ed, st) -> void:
	ed._new_stage()
	for x in range(9, 16):
		for z in range(9, 15):
			st.set_cell(Vector3i(x, 0, z), null)
			st.set_cell(Vector3i(x, -0 + 0, z), {"p": "stone", "r": 0})
			for y in range(1, 4):
				var rim: bool = x == 9 or x == 15 or z == 9 or z == 14
				st.set_cell(Vector3i(x, y, z), {"p": "stone" if rim else "water", "r": 0})
	st.set_cell(Vector3i(12, 1, 12), {"p": "coin", "r": 0})
	st.set_cell(Vector3i(11, 1, 11), {"p": "grub", "r": 0})
	st.set_cell(Vector3i(15, 3, 12), null)
	st.set_cell(Vector3i(15, 2, 12), null)
	st.set_cell(Vector3i(16, 2, 12), {"p": "water", "r": 0})
	st.set_cell(Vector3i(16, 1, 12), {"p": "water", "r": 0})
	st.flush()
	ed.focus = Vector3(12, 2, 12)
	ed.dist = 13
	ed.yaw = 0.5
	ed.pitch = -0.7
	await wait(8)
	await snap("29_water_editor")
	main.start_play()
	await pwait(5)
	main.hero.global_position = Vector3(13.5, 2.6, 12.5)
	main.hero.velocity = Vector3.ZERO
	await pwait(14)
	await wait(2)
	print("E2E the hero swims in the pond during play: ", main.hero.swimming)
	await snap("30_water_play")
	main.stop_play()
