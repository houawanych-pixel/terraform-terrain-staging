extends Control
## Play screen: touch stick on the left, action buttons on the right, drag to turn the camera.

const MeshLib = preload("res://scripts/mesh_lib.gd")
var main: Node3D
var banner := ""
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _cam_id := -1
var _cam2_id := -1          # a second free finger: the two together pinch to zoom
var _cam_pos := Vector2.ZERO
var _cam2_pos := Vector2.ZERO
var _btn_ids := {}
var _edit_rect := Rect2(12, 12, 120, 56)
var _cam_rect := Rect2(142, 12, 150, 56)
const BTNS := [["jump", "Jump", Color(0.2, 0.7, 0.4)], ["twirl", "Twirl", Color(0.3, 0.6, 0.95)],
	["pound", "Pound", Color(0.85, 0.5, 0.2)], ["fire", "Fire", Color(0.9, 0.3, 0.25)]]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _btn_pos(i: int) -> Vector2:
	var s := size
	return [Vector2(s.x - 110, s.y - 100), Vector2(s.x - 220, s.y - 70), Vector2(s.x - 80, s.y - 215), Vector2(s.x - 200, s.y - 185)][i]

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var p: Vector2 = event.position
			if _edit_rect.has_point(p):
				if main.title_on:
					main.leave_title("make")
				else:
					main.stop_play()
				get_viewport().set_input_as_handled()
				return
			if _cam_rect.has_point(p):
				main.cam_chase = not main.cam_chase
				Sfx.play("ui_tap", -10.0)
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			for i in BTNS.size():
				if p.distance_to(_btn_pos(i)) < 52:
					_btn_ids[event.index] = BTNS[i][0]
					Ctl.press(BTNS[i][0])
					queue_redraw()
					return
			if p.x < size.x * 0.42 and p.y > size.y * 0.3 and _stick_id == -1:
				_stick_id = event.index
				_stick_origin = p
				_stick_pos = p
				Ctl.touch_active = true
				Ctl.touch_move = Vector2.ZERO
			elif _cam_id == -1:
				_cam_id = event.index
				_cam_pos = p
			elif _cam2_id == -1:
				_cam2_id = event.index
				_cam2_pos = p
		else:
			if event.index == _stick_id:
				_stick_id = -1
				Ctl.touch_active = false
				Ctl.touch_move = Vector2.ZERO
			elif event.index == _cam_id:
				_cam_id = _cam2_id         # the other pinch finger carries on turning the camera
				_cam_pos = _cam2_pos
				_cam2_id = -1
			elif event.index == _cam2_id:
				_cam2_id = -1
			elif _btn_ids.has(event.index):
				Ctl.release(_btn_ids[event.index])
				_btn_ids.erase(event.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_stick_pos = event.position
			var v := (_stick_pos - _stick_origin) / 70.0
			Ctl.touch_move = v.limit_length(1.0)
			queue_redraw()
		elif event.index == _cam_id or event.index == _cam2_id:
			if _cam2_id == -1:
				_cam_pos = event.position
				Ctl.cam_delta += event.relative
			else:
				# pinch: fingers apart zooms in, together zooms out
				var before := _cam_pos.distance_to(_cam2_pos)
				if event.index == _cam_id:
					_cam_pos = event.position
				else:
					_cam2_pos = event.position
				var after := _cam_pos.distance_to(_cam2_pos)
				if before > 8.0 and after > 8.0:
					main.zoom_play(before / after)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			main.zoom_play(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			main.zoom_play(1.1)

func reset() -> void:
	_stick_id = -1
	_cam_id = -1
	_cam2_id = -1
	_btn_ids.clear()
	banner = ""
	queue_redraw()

func _draw() -> void:
	var f := get_theme_default_font()
	draw_style_box(_box(Color(0.09, 0.12, 0.19, 0.9)), _edit_rect)
	draw_string(f, _edit_rect.position + Vector2(0, 36), "MAKE" if main.title_on else "EDIT", HORIZONTAL_ALIGNMENT_CENTER, _edit_rect.size.x, 22, Color.WHITE)
	draw_style_box(_box(Color(0.09, 0.12, 0.19, 0.9)), _cam_rect)
	draw_string(f, _cam_rect.position + Vector2(0, 35), "CAM: CHASE" if main.cam_chase else "CAM: FREE", HORIZONTAL_ALIGNMENT_CENTER, _cam_rect.size.x, 18, Color(0.5, 1.0, 1.0) if main.cam_chase else Color.WHITE)
	var hero = main.hero
	if hero != null:
		var r := Rect2(size.x * 0.5 - 170, 12, 340, 48)
		draw_style_box(_box(Color(0.06, 0.08, 0.13, 0.85)), r)
		var pw: String = ["Small", "Grown", "Ember", "Frost", "Glide"][hero.power]
		draw_string(f, r.position + Vector2(0, 32), "Coins %d     Power: %s%s" % [hero.coins, pw, "  (mouth full)" if hero.mouthful != "" else ""], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(1, 0.92, 0.6))
		var kx := size.x * 0.5 + 186
		for suit in Parts.SUITS:
			var have := int(hero.keys.get(suit, 0))
			if have <= 0:
				continue
			var kr := Rect2(kx, 12, 48, 48)
			draw_style_box(_box(Color(0.06, 0.08, 0.13, 0.85)), kr)
			for poly: PackedVector2Array in MeshLib.suit_polys(suit):
				var pts := PackedVector2Array()
				for q in poly:
					pts.append(kr.get_center() + Vector2(q.x, -q.y) * 34.0)
				draw_colored_polygon(pts, Parts.SUIT_COL[suit].lightened(0.15))
			if have > 1:
				draw_string(f, kr.position + Vector2(30, 44), str(have), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
			kx += 54
		var bs = main.boss_near()
		if bs != null:
			var br2 := Rect2(size.x * 0.5 - 160, size.y - 54, 320, 40)
			draw_style_box(_box(Color(0.06, 0.08, 0.13, 0.9)), br2)
			draw_string(f, br2.position + Vector2(10, 27), bs.title(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
			for i in 3:
				var full: bool = bs.hp > i + 0.25
				var half: bool = bs.hp > i and not full
				draw_rect(Rect2(br2.position + Vector2(164 + i * 50, 9), Vector2(42, 22)), Color(0.95, 0.3, 0.25) if full else (Color(0.95, 0.6, 0.25) if half else Color(0.25, 0.25, 0.3)))
		if main.time_left > 0.0 or int(main.stage.rules.get("time", 0)) > 0:
			var tr := Rect2(size.x - 150, 12, 138, 48)
			draw_style_box(_box(Color(0.06, 0.08, 0.13, 0.85)), tr)
			draw_string(f, tr.position + Vector2(0, 32), "Time %d" % ceili(main.time_left), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 20, Color(1.0, 0.5, 0.4) if main.time_left < 20.0 else Color.WHITE)
		var need: String = main.stage.rules.get("need", "goal")
		if need != "goal":
			var nr := Rect2(146, 12, 190, 48)
			draw_style_box(_box(Color(0.06, 0.08, 0.13, 0.85)), nr)
			draw_string(f, nr.position + Vector2(0, 32), ("Coins left %d" if need == "coins" else "Enemies left %d") % main.need_left(), HORIZONTAL_ALIGNMENT_CENTER, nr.size.x, 18, Color(0.6, 1.0, 0.8))
		if hero.shield_t > 0.0:
			var shr := Rect2(size.x * 0.5 - 90, 104 if main.switch_t > 0.0 else 66, 180, 34)
			draw_style_box(_box(Color(0.7, 0.55, 0.05, 0.9)), shr)
			draw_string(f, shr.position + Vector2(0, 24), "Shield  %d" % ceili(hero.shield_t), HORIZONTAL_ALIGNMENT_CENTER, shr.size.x, 18, Color.WHITE)
		if main.switch_t > 0.0:
			var sr := Rect2(size.x * 0.5 - 90, 66, 180, 34)
			draw_style_box(_box(Color(0.1, 0.2, 0.6, 0.9)), sr)
			draw_string(f, sr.position + Vector2(0, 24), "Switch  %d" % ceili(main.switch_t), HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 18, Color.WHITE)
	var base := _stick_origin if _stick_id != -1 else Vector2(150, size.y - 150)
	draw_circle(base, 72, Color(1, 1, 1, 0.13))
	draw_arc(base, 72, 0, TAU, 40, Color(1, 1, 1, 0.5), 2.0, true)
	var knob := base + (Ctl.touch_move * 70.0 if _stick_id != -1 else Vector2.ZERO)
	draw_circle(knob, 34, Color(0.4, 1.0, 1.0, 0.55))
	for i in BTNS.size():
		var on: bool = Ctl.held[BTNS[i][0]]
		var col: Color = BTNS[i][2]
		if BTNS[i][0] == "fire":
			if hero == null or not hero.power in [2, 3]:
				col = Color(0.4, 0.4, 0.45)
			elif hero.power == 3:
				col = Color(0.25, 0.7, 0.95)
		col.a = 0.9 if on else 0.6
		draw_circle(_btn_pos(i), 48, col)
		draw_arc(_btn_pos(i), 48, 0, TAU, 32, Color(1, 1, 1, 0.8), 2.0, true)
		if BTNS[i][0] == "fire" and hero != null and hero.charge >= hero.CHARGE_TIME:
			draw_arc(_btn_pos(i), 56, 0, TAU, 32, Color(1, 1, 0.5), 5.0, true)
		draw_string(f, _btn_pos(i) + Vector2(-48, 7), BTNS[i][1], HORIZONTAL_ALIGNMENT_CENTER, 96, 18, Color.WHITE)
	if banner != "":
		var br := Rect2(size.x * 0.5 - 260, size.y * 0.36, 520, 90)
		draw_style_box(_box(Color(0.06, 0.08, 0.13, 0.92)), br)
		draw_string(f, br.position + Vector2(0, 58), banner, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 40, Color(0.4, 1.0, 1.0))

func _box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(12)
	return s
