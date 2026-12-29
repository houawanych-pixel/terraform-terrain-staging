extends Node
## Stage editor: parts bar on top, tools on the sides, build straight into the 3D stage.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const Demo = preload("res://scripts/demo.gd")
const AutoBuild = preload("res://scripts/autobuild.gd")
const SAVE_PATH := "user://stages/stage1.json"
const AXIS_COL := [Color(0.93, 0.26, 0.26), Color(0.3, 0.8, 0.3), Color(0.25, 0.5, 0.98)]
const AXIS_NAME := ["X", "Y", "Z"]
const VIEW_NAME := ["Angled", "Top", "Side"]

var main: Node3D
var stage: Node3D
var cam: Camera3D
var active := true
var tool := "build"
var part := "ground"
var turn := 0
var variant := {"boss": "stalker", "blink": "first", "grub": "normal", "bramble": "normal", "scrapbot": "normal", "ironcap": "normal", "shellback": "normal", "lobber": "normal", "flit": "normal", "shade": "normal", "snapper": "normal", "lift": "east", "tblock": "red", "box": "coin", "door": "heart", "key": "heart", "rift": "A", "wall": "grey"}
var layer := 1
var depth := 13
var view := 0
var focus := Vector3(13, 1, 13)
var yaw := 0.55
var pitch := -0.72
var dist := 24.0
var palette := ["ground", "slope", "gslope", "stone", "brick", "box", "ice", "coin", "fcoin", "grub"]
var sel = null
var undo_stack := []
var pad_cell := Vector3i(6, 1, 13)

var ui: CanvasLayer
var _panels := []
var _pal_box: HBoxContainer
var _status: Label
var _layer_lbl: Label
var _view_btn: Button
var _tool_btns := {}
var _parts_panel: PanelContainer
var _size_panel: PanelContainer
var _size_lbl: Label
var _count_lbl: Label
var _part_btns := {}
var _cat_btns := {}
var _rules_panel: PanelContainer
var _music_btn: Button
var _menu_panel: PanelContainer
var _parts_btn: Button
var area := 0               # which world is being built: 0 Main, 1 Under
var _area_btn: Button
var _theme2_btn: Button
var _bounds: MeshInstance3D
var _hero_btn: Button
var _auto_panel: PanelContainer
var _auto_btn: Button
var _auto_btns := {}
var last_auto := {}
var _toggle_btn_rules: Button
var _time_btn: Button
var _need_btn: Button
var _theme_btn: Button
var _sound_btn: Button
var _cat_boxes := {}
var _pal_btns := {}
var _arrow_btns := []
var _arrows := []
var _ghost: Node3D
var _ghost_part := ""
var _ghost_vis: Node3D
var _drop: MeshInstance3D
var _sel_box: MeshInstance3D
var _plane: MeshInstance3D
var _gizmo_root: Node3D
var _touches := {}
var _stroking := false
var _group := []
var _plane_val := 0
var _last_cell := Vector3i(-1, -1, -1)
var _erase_y := 0
var _ramp_from = null          # where a slope drag started
var _ramp_len := 0
var _ramp_dir := -1
var last_shape = null          # the box around the shape drawn last, ready for Move
var _g_dist := 0.0
var _g_mid := Vector2.ZERO
var _g_ang := 0.0
var _pad_t := 0.0
var _pad_on := false
# terrain brush
const BRUSHES := ["raise", "dig", "smooth", "snow", "grass"]
var brush_mode := "raise"
var brush_size := 3.0
var _brush_at = null           # where the brush is touching the land right now
var _brush_btns := {}
var _brush_panel: PanelContainer
var _brush_lbl: Label
var _brush_ring: MeshInstance3D
var _brush_snap = null

func setup() -> void:
	_build_3d()
	_build_ui()
	_refresh_palette()
	_set_tool("build")
	_status_update()

# ---------------------------------------------------------------- 3D helpers

func _build_3d() -> void:
	_gizmo_root = Node3D.new()
	main.add_child(_gizmo_root)
	var bounds := MeshInstance3D.new()
	bounds.mesh = MeshLib.line_box()
	bounds.scale = Vector3(stage.SIZE)
	bounds.material_override = MeshLib.unlit(Color(1, 1, 1, 0.25))
	_gizmo_root.add_child(bounds)
	_bounds = bounds
	_plane = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_plane.mesh = q
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec2 cells = vec2(48.0, 32.0);
void fragment() {
	vec2 g = UV * cells;
	vec2 f = abs(fract(g - 0.5) - 0.5) / fwidth(g);
	float line = 1.0 - min(min(f.x, f.y), 1.0);
	ALBEDO = vec3(0.35, 0.9, 0.95);
	ALPHA = line * 0.32 + 0.03;
}
"""
	var pm := ShaderMaterial.new()
	pm.shader = sh
	_plane.material_override = pm
	_gizmo_root.add_child(_plane)
	_ghost = Node3D.new()
	var gb := MeshInstance3D.new()
	gb.mesh = MeshLib.line_box()
	gb.position = Vector3(-0.5, -0.5, -0.5)
	gb.material_override = MeshLib.unlit(Color(0.4, 1.0, 1.0), true)
	_ghost.add_child(gb)
	_ghost.visible = false
	_gizmo_root.add_child(_ghost)
	_drop = MeshInstance3D.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0, -1, 0)])
	var lm := ArrayMesh.new()
	lm.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	_drop.mesh = lm
	_drop.material_override = MeshLib.unlit(Color(0.4, 1.0, 1.0, 0.9))
	_drop.visible = false
	_gizmo_root.add_child(_drop)
	_sel_box = MeshInstance3D.new()
	_sel_box.mesh = MeshLib.line_box()
	_sel_box.material_override = MeshLib.unlit(Color(1.0, 0.9, 0.2), true)
	_sel_box.visible = false
	_gizmo_root.add_child(_sel_box)
	_brush_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 6
	_brush_ring.mesh = ring
	_brush_ring.material_override = MeshLib.unlit(Color(1.0, 0.95, 0.4), true)
	_brush_ring.visible = false
	_gizmo_root.add_child(_brush_ring)
	for a in 3:
		for s in [1, -1]:
			var m := MeshInstance3D.new()
			m.mesh = MeshLib.arrow()
			m.material_override = MeshLib.unlit(AXIS_COL[a], true)
			var d := Vector3.ZERO
			d[a] = s
			if a == 1:
				m.basis = Basis.IDENTITY if s > 0 else Basis(Vector3.RIGHT, PI)
			else:
				m.basis = Basis(Quaternion(Vector3.UP, d))
			m.scale = Vector3.ONE * 1.5
			m.visible = false
			_gizmo_root.add_child(m)
			_arrows.append({"node": m, "dir": Vector3i(d)})

# ---------------------------------------------------------------- UI

func _style(col: Color, border := Color(0, 0, 0, 0), radius := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(8)
	if border.a > 0.0:
		s.set_border_width_all(3)
		s.border_color = border
	return s

## Soft raised button: a rounded shape with a little shadow under it.
func _soft(col: Color, border := Color(0.1, 0.16, 0.36), pushed := false) -> StyleBoxFlat:
	var s := _style(col, border)
	s.shadow_color = Color(0, 0, 0, 0.28)
	s.shadow_size = 0 if pushed else 3
	s.shadow_offset = Vector2(0, 0 if pushed else 3)
	return s

const CREAM := Color(0.99, 0.97, 0.9)
const INK := Color(0.1, 0.14, 0.32)
const SUN := Color(1.0, 0.75, 0.2)

## The look of the whole interface: cream rounded buttons with dark lettering on bright blue rounded panels,
## and a sunny orange for whatever is switched on.
func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 24
	t.set_stylebox("normal", "Button", _soft(CREAM))
	t.set_stylebox("hover", "Button", _soft(Color(1.0, 0.95, 0.75)))
	t.set_stylebox("pressed", "Button", _soft(SUN, Color(1, 1, 1), true))
	t.set_stylebox("disabled", "Button", _soft(Color(0.8, 0.8, 0.78, 0.6)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	var panel := _style(Color(0.13, 0.3, 0.68, 0.9), Color(1, 1, 1, 0.85), 20)
	panel.set_content_margin_all(10)
	t.set_stylebox("panel", "PanelContainer", panel)
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_color", "Label", Color(1, 1, 1))
	t.set_color("font_outline_color", "Label", Color(0.05, 0.1, 0.3, 0.8))
	t.set_constant("outline_size", "Label", 4)
	return t

## A big coloured pill button for the main choices.
func _pill(text: String, col: Color, cb: Callable, parent: Node, size := Vector2(300, 60)) -> Button:
	var b := _btn(text, cb, parent, size)
	b.add_theme_stylebox_override("normal", _soft(col, Color(1, 1, 1)))
	b.add_theme_stylebox_override("hover", _soft(col.lightened(0.12), Color(1, 1, 1)))
	b.add_theme_stylebox_override("pressed", _soft(col.darkened(0.15), Color(1, 1, 1), true))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	b.add_theme_constant_override("outline_size", 5)
	b.add_theme_font_size_override("font_size", 26)
	return b

func _btn(text: String, cb: Callable, parent: Node, size := Vector2(124, 54)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _panel(anchor: int, parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(anchor, Control.PRESET_MODE_MINSIZE, 8)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panels.append(p)
	return p

func _build_ui() -> void:
	ui = CanvasLayer.new()
	main.add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	ui.add_child(root)

	var top := _panel(Control.PRESET_TOP_WIDE, root)
	top.grow_vertical = Control.GROW_DIRECTION_END
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 6)
	top.add_child(th)
	_pill("Menu", Color(0.95, 0.45, 0.2), _toggle_menu, th, Vector2(92, 64))
	_parts_btn = _pill("Parts", Color(0.15, 0.68, 0.38), _toggle_parts, th, Vector2(92, 64))
	_pal_box = HBoxContainer.new()
	_pal_box.add_theme_constant_override("separation", 4)
	th.add_child(_pal_box)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(sp)
	_count_lbl = Label.new()
	_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_lbl.custom_minimum_size = Vector2(225, 0)
	_count_lbl.add_theme_font_size_override("font_size", 18)
	th.add_child(_count_lbl)
	# the menu: everything that is not building
	_menu_panel = PanelContainer.new()
	root.add_child(_menu_panel)
	_menu_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_menu_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panels.append(_menu_panel)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 8)
	_menu_panel.add_child(mvb)
	var ml := Label.new()
	ml.text = "Menu"
	ml.add_theme_font_size_override("font_size", 26)
	ml.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	mvb.add_child(ml)
	var mg := GridContainer.new()
	mg.columns = 2
	mg.add_theme_constant_override("h_separation", 8)
	mg.add_theme_constant_override("v_separation", 8)
	mvb.add_child(mg)
	_pill("Home", Color(0.55, 0.4, 0.9), func():
		_menu_panel.visible = false
		main.show_title(), mg, Vector2(250, 62))
	_auto_btn = _pill("Auto build", Color(0.2, 0.55, 0.95), func():
		_menu_panel.visible = false
		_toggle_auto(), mg, Vector2(250, 62))
	_toggle_btn_rules = _pill("Stage rules", Color(0.15, 0.68, 0.38), func():
		_menu_panel.visible = false
		_toggle_rules(), mg, Vector2(250, 62))
	_pill("New stage", Color(0.95, 0.6, 0.1), func():
		_menu_panel.visible = false
		_new_stage(), mg, Vector2(250, 62))
	_pill("Save", Color(0.2, 0.62, 0.7), func():
		_menu_panel.visible = false
		_save(), mg, Vector2(250, 62))
	_pill("Load", Color(0.2, 0.62, 0.7), func():
		_menu_panel.visible = false
		_load(), mg, Vector2(250, 62))
	_pill("Share stage", Color(0.9, 0.35, 0.55), func():
		_menu_panel.visible = false
		_share(), mg, Vector2(250, 62))
	_pill("Enter code", Color(0.9, 0.35, 0.55), func():
		_menu_panel.visible = false
		_enter_code(main.ask_code()), mg, Vector2(250, 62))
	_btn("Close", _toggle_menu, mvb, Vector2(200, 50))
	_menu_panel.visible = false

	var left := _panel(Control.PRESET_CENTER_LEFT, root)
	left.grow_horizontal = Control.GROW_DIRECTION_END
	var lv := VBoxContainer.new()
	left.add_child(lv)
	_area_btn = _btn("World: Main", toggle_area, lv, Vector2(176, 50))
	_view_btn = _btn("View: Angled", _cycle_view, lv, Vector2(176, 50))
	var cr := HBoxContainer.new()
	lv.add_child(cr)
	_btn("Turn L", func(): yaw -= PI / 8, cr, Vector2(86, 50))
	_btn("Turn R", func(): yaw += PI / 8, cr, Vector2(86, 50))
	var zr := HBoxContainer.new()
	lv.add_child(zr)
	_btn("Zoom +", func(): dist = maxf(6.0, dist * 0.82), zr, Vector2(86, 50))
	_btn("Zoom -", func(): dist = minf(70.0, dist * 1.22), zr, Vector2(86, 50))
	_btn("Up", func(): _layer_step(1), lv, Vector2(176, 50))
	_layer_lbl = Label.new()
	_layer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_layer_lbl)
	_btn("Down", func(): _layer_step(-1), lv, Vector2(176, 50))

	var right := _panel(Control.PRESET_CENTER_RIGHT, root)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var rv := VBoxContainer.new()
	right.add_child(rv)
	for t in ["build", "move", "extrude", "erase", "terrain"]:
		var b := _btn(t.capitalize(), _set_tool.bind(t), rv, Vector2(124, 54))
		b.toggle_mode = true
		_tool_btns[t] = b
	_btn("Turn", _turn, rv, Vector2(124, 54))
	_btn("Type", _type, rv, Vector2(124, 54))
	_btn("Undo", undo, rv, Vector2(124, 54))

	var play := _panel(Control.PRESET_BOTTOM_LEFT, root)
	play.grow_horizontal = Control.GROW_DIRECTION_END
	play.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var pb := _pill("PLAY", Color(0.12, 0.72, 0.32), func(): main.start_play(), play, Vector2(150, 70))
	pb.add_theme_font_size_override("font_size", 30)

	var st := _panel(Control.PRESET_CENTER_BOTTOM, root)
	st.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_child(_status)

	_brush_panel = _panel(Control.PRESET_BOTTOM_RIGHT, root)
	_brush_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_brush_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_brush_panel.offset_left = -136
	_brush_panel.offset_right = -136
	_brush_panel.offset_top = -58
	_brush_panel.offset_bottom = -58
	var bv := VBoxContainer.new()
	_brush_panel.add_child(bv)
	var brow := HBoxContainer.new()
	bv.add_child(brow)
	for m in BRUSHES:
		var bb := _btn(m.capitalize(), set_brush.bind(m), brow, Vector2(106, 50))
		bb.toggle_mode = true
		_brush_btns[m] = bb
	var zrow := HBoxContainer.new()
	bv.add_child(zrow)
	_btn("Brush -", brush_step.bind(-1), zrow, Vector2(116, 48))
	_brush_lbl = Label.new()
	_brush_lbl.custom_minimum_size = Vector2(120, 0)
	_brush_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zrow.add_child(_brush_lbl)
	_btn("Brush +", brush_step.bind(1), zrow, Vector2(116, 48))
	_btn("Snow slide stage", snow_stage, zrow, Vector2(216, 48))
	_brush_panel.visible = false
	_brush_btns["raise"].button_pressed = true

	_size_panel = _panel(Control.PRESET_BOTTOM_RIGHT, root)
	_size_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_size_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_size_panel.offset_left = -136
	_size_panel.offset_right = -136
	var sv := VBoxContainer.new()
	_size_panel.add_child(sv)
	_size_lbl = Label.new()
	_size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(_size_lbl)
	for a in 3:
		var row := HBoxContainer.new()
		sv.add_child(row)
		var l := Label.new()
		l.text = "Size " + AXIS_NAME[a]
		l.custom_minimum_size = Vector2(62, 0)
		l.add_theme_color_override("font_color", AXIS_COL[a].lightened(0.3))
		row.add_child(l)
		_btn("-", stretch.bind(a, -1), row, Vector2(50, 44))
		_btn("+", stretch.bind(a, 1), row, Vector2(50, 44))
	var srow := HBoxContainer.new()
	sv.add_child(srow)
	_btn("Scale -", scale_sel.bind(-1), srow, Vector2(104, 48))
	_btn("Scale +", scale_sel.bind(1), srow, Vector2(104, 48))
	_size_panel.visible = false

	for i in 6:
		var info: Dictionary = _arrows[i]
		var a := 0 if info["dir"].x != 0 else (1 if info["dir"].y != 0 else 2)
		var sgn: int = info["dir"][a]
		var b := Button.new()
		b.text = AXIS_NAME[a] + ("+" if sgn > 0 else "-")
		b.custom_minimum_size = Vector2(52, 52)
		b.focus_mode = Control.FOCUS_NONE
		var sb := _style(AXIS_COL[a].darkened(0.25), Color.WHITE)
		sb.set_corner_radius_all(26)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", _style(AXIS_COL[a], Color.WHITE))
		b.pressed.connect(move_sel.bind(info["dir"]))
		b.visible = false
		root.add_child(b)
		_arrow_btns.append(b)
		_panels.append(b)

	_rules_panel = PanelContainer.new()
	root.add_child(_rules_panel)
	_rules_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_rules_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rules_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panels.append(_rules_panel)
	var rvb := VBoxContainer.new()
	_rules_panel.add_child(rvb)
	var rl := Label.new()
	rl.text = "Stage rules"
	rl.add_theme_color_override("font_color", Color(0.4, 1.0, 1.0))
	rvb.add_child(rl)
	var lim := Label.new()
	lim.text = "Stage limits: %d x %d x %d blocks per world (wide, tall, deep), two worlds,\n%d parts per world, %d enemies. Beat your stage to share it." % [stage.SIZE.x, stage.SIZE.y, stage.SIZE.z, Parts.LIMIT_TOTAL, Parts.LIMIT_ENEMIES]
	lim.add_theme_font_size_override("font_size", 19)
	lim.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	rvb.add_child(lim)
	_time_btn = _btn("", cycle_time, rvb, Vector2(460, 56))
	_need_btn = _btn("", cycle_need, rvb, Vector2(460, 56))
	_theme_btn = _btn("", cycle_theme, rvb, Vector2(460, 56))
	_theme2_btn = _btn("", cycle_theme2, rvb, Vector2(460, 56))
	_hero_btn = _btn("", cycle_hero, rvb, Vector2(460, 56))
	_music_btn = _btn("", cycle_music, rvb, Vector2(460, 56))
	_sound_btn = _btn("", toggle_sound, rvb, Vector2(460, 56))
	_btn("Done", _toggle_rules, rvb, Vector2(460, 50))
	_rules_panel.visible = false
	_rules_refresh()

	_auto_panel = PanelContainer.new()
	root.add_child(_auto_panel)
	_auto_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_auto_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_auto_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panels.append(_auto_panel)
	var avb := VBoxContainer.new()
	_auto_panel.add_child(avb)
	var al := Label.new()
	al.text = "Auto build - makes a whole stage for you (replaces this one)"
	al.add_theme_color_override("font_color", Color(0.4, 1.0, 1.0))
	avb.add_child(al)
	_auto_btns["easy"] = _btn("Easy - a short, straightforward run to a boss", auto_build.bind("easy"), avb, Vector2(640, 56))
	_auto_btns["medium"] = _btn("Medium - twice as long, a lot more in the way", auto_build.bind("medium"), avb, Vector2(640, 56))
	_auto_btns["hard"] = _btn("Hard - three times as long, narrow and nasty", auto_build.bind("hard"), avb, Vector2(640, 56))
	_btn("Cancel", _toggle_auto, avb, Vector2(640, 54))
	_auto_panel.visible = false

	_parts_panel = PanelContainer.new()
	root.add_child(_parts_panel)
	_parts_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_parts_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_parts_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panels.append(_parts_panel)
	var pv := VBoxContainer.new()
	_parts_panel.add_child(pv)
	var tabs := HBoxContainer.new()
	pv.add_child(tabs)
	for cat in Parts.CATS:
		var tb := _btn(cat, _show_cat.bind(cat), tabs, Vector2(150, 48))
		tb.toggle_mode = true
		_cat_btns[cat] = tb
		var flow := HFlowContainer.new()
		flow.custom_minimum_size = Vector2(760, 330)
		pv.add_child(flow)
		_cat_boxes[cat] = flow
		for p in Parts.ORDER:
			if Parts.DEFS[p]["cat"] == cat:
				var b := _btn(Parts.label(p), _pick_part.bind(p), flow, Vector2(134, 122))
				b.icon = main.icons.get(p)
				_part_btns[p] = b
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.expand_icon = true
				b.add_theme_font_size_override("font_size", 16)
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_show_cat("Terrain")
	_parts_panel.visible = false

func _refresh_palette() -> void:
	for c in _pal_box.get_children():
		c.queue_free()
	_pal_btns.clear()
	for p in palette:
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 64)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = p == part
		b.tooltip_text = Parts.label(p)
		if main.icons.has(p):
			b.icon = main.icons[p]
			b.expand_icon = true
		else:
			b.text = Parts.label(p).left(5)
			b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_pick_part.bind(p))
		_pal_box.add_child(b)
		_pal_btns[p] = b

func icon_ready(p: String) -> void:
	if _part_btns.has(p):
		_part_btns[p].icon = main.icons[p]
	if _pal_btns.has(p):
		_pal_btns[p].text = ""
		_pal_btns[p].icon = main.icons[p]
		_pal_btns[p].expand_icon = true

func _show_cat(cat: String) -> void:
	Sfx.play("ui_open", -12.0)
	for k in _cat_boxes:
		_cat_boxes[k].visible = k == cat
		_cat_btns[k].button_pressed = k == cat

func _toggle_rules() -> void:
	Sfx.play("ui_open", -12.0)
	_rules_panel.visible = not _rules_panel.visible
	_parts_panel.visible = false
	_auto_panel.visible = false
	_rules_refresh()

func _rules_refresh() -> void:
	var t := int(stage.rules.get("time", 0))
	_time_btn.text = "Time limit: " + ("none" if t == 0 else "%d seconds" % t)
	_need_btn.text = "To clear: " + Parts.NEED_TEXT[stage.rules.get("need", "goal")]
	_theme_btn.text = "Theme: " + MeshLib.THEMES[stage.rules.get("theme", "meadow")]["name"]
	_theme2_btn.text = "Under world theme: " + MeshLib.THEMES[stage.rules.get("theme2", "night")]["name"]
	_hero_btn.text = "Hero: " + Parts.HERO_NAMES[stage.rules.get("hero", "runner")]
	_music_btn.text = "Music: " + Sfx.MUSIC_NAMES[stage.rules.get("music", "bright")]
	_sound_btn.text = "Sound: " + ("on" if Sfx.on else "off")

func cycle_time() -> void:
	Sfx.play("ui_tap", -10.0)
	var i: int = Parts.TIMES.find(int(stage.rules.get("time", 0)))
	stage.rules["time"] = Parts.TIMES[(i + 1) % Parts.TIMES.size()]
	_rules_refresh()

func toggle_sound() -> void:
	Sfx.set_on(not Sfx.on)
	_rules_refresh()

func cycle_theme() -> void:
	Sfx.play("ui_tap", -10.0)
	var i: int = Parts.THEME_LIST.find(stage.rules.get("theme", "meadow"))
	stage.rules["theme"] = Parts.THEME_LIST[(i + 1) % Parts.THEME_LIST.size()]
	main.apply_theme(area)
	_rules_refresh()

func cycle_theme2() -> void:
	Sfx.play("ui_tap", -10.0)
	var i: int = Parts.THEME_LIST.find(stage.rules.get("theme2", "night"))
	stage.rules["theme2"] = Parts.THEME_LIST[(i + 1) % Parts.THEME_LIST.size()]
	main.apply_theme(area)
	_rules_refresh()

## A cell the editor may build in: inside the stage, and in the world being worked on.
func _inb(c: Vector3i) -> bool:
	return stage.in_bounds(c) and stage.area_of(c) == area

## Switches between building the Main world and the Under world. An empty Under world gets a stone floor to start from.
func toggle_area() -> void:
	set_area(1 - area)
	Sfx.play("ui_turn", -8.0)

func set_area(a: int) -> void:
	if a == area:
		return
	var dz: int = (a - area) * stage.UNDER_Z
	area = a
	focus.z += dz
	depth += dz
	pad_cell.z += dz
	sel = null
	last_shape = null
	_bounds.position.z = stage.area_z(area)
	_area_btn.text = "World: " + ("Main" if area == 0 else "Under")
	if area == 1 and stage.count_parts(1) == 0:
		for x in range(2, 46):
			for z in range(4, 24):
				stage.set_cell(Vector3i(x, 0, stage.UNDER_Z + z), {"p": "stone", "r": 0})
		stage.flush()
		_say("Under world: link it to the Main world with two rift gates of the same colour")
	else:
		_say("Building the %s world" % ("Main" if area == 0 else "Under"))
	main.apply_theme(area)
	_update_count()

func cycle_hero() -> void:
	Sfx.play("ui_tap", -10.0)
	var i: int = Parts.HEROES.find(stage.rules.get("hero", "runner"))
	stage.rules["hero"] = Parts.HEROES[(i + 1) % Parts.HEROES.size()]
	_rules_refresh()

func cycle_music() -> void:
	Sfx.play("ui_tap", -10.0)
	var i: int = Sfx.MUSIC_STYLES.find(stage.rules.get("music", "bright"))
	stage.rules["music"] = Sfx.MUSIC_STYLES[(i + 1) % Sfx.MUSIC_STYLES.size()]
	_rules_refresh()

func cycle_need() -> void:
	Sfx.play("ui_tap", -10.0)
	var i: int = Parts.NEEDS.find(stage.rules.get("need", "goal"))
	stage.rules["need"] = Parts.NEEDS[(i + 1) % Parts.NEEDS.size()]
	_rules_refresh()

func _toggle_parts() -> void:
	Sfx.play("ui_open", -12.0)
	_parts_panel.visible = not _parts_panel.visible

func _pick_part(p: String) -> void:
	Sfx.play("ui_tap", -10.0)
	part = p
	if not palette.has(p):
		palette.push_front(p)
		palette.resize(10)
	_parts_panel.visible = false
	_set_tool("build")
	_refresh_palette()

func _set_tool(t: String) -> void:
	if t != tool:
		Sfx.play("ui_tap", -10.0)
	tool = t
	for k in _tool_btns:
		_tool_btns[k].button_pressed = k == t
	if t != "move":
		sel = null
	elif sel == null and last_shape != null:
		# the shape you just drew is picked up straight away
		var any := false
		sel = last_shape.duplicate()
		for c: Vector3i in _sel_cells():
			if stage.cells.has(c):
				any = true
				break
		if not any:
			sel = null
	_ghost.visible = false
	_drop.visible = false
	_brush_ring.visible = false
	_brush_at = null
	_status_update()

func _status_update() -> void:
	if _status == null:
		return
	var where := ("Depth %d" % depth) if view == 2 else ("Height %d" % layer)
	_layer_lbl.text = where
	var s := ""
	match tool:
		"build":
			s = "Build: " + Parts.label(part)
			if variant.has(part):
				s += " (" + Parts.variant_label(variant[part]) + ", " + ("Type" if _turns(part) else "Turn") + " changes it)"
			if Parts.DEFS[part].has("note") and not Parts.wedge(part):
				s += " (" + Parts.DEFS[part]["note"] + ")"
			s += "  -  drag to draw a ramp" if Parts.wedge(part) else "  -  tap or drag to place"
		"extrude":
			s = "Extrude  -  tap a face to pull that whole flat area out one block"
		"erase":
			s = "Erase  -  tap or drag over parts"
		"terrain":
			s = "Terrain: " + brush_mode.capitalize() + "  -  " + {"raise": "hold or drag to push the land up", "dig": "hold or drag to dig a valley", "smooth": "drag to soften bumps", "snow": "drag to paint snow (steep snow is a slide)", "grass": "drag to paint grass"}[brush_mode]
		"move":
			if sel == null:
				s = "Move  -  tap a part, or drag across a shape, to select it"
			else:
				s = "Move  -  arrows move it, Size makes it longer"
	_status.text = s + "   [" + where + "]"
	_view_btn.text = "View: " + VIEW_NAME[view]
	_update_count()
	_size_panel.visible = tool == "move" and sel != null
	_brush_panel.visible = tool == "terrain"
	_brush_lbl.text = "Size %d" % int(brush_size)
	if sel != null:
		_size_lbl.text = "%d x %d x %d" % [sel["s"].x, sel["s"].y, sel["s"].z]

func _update_count() -> void:
	if _count_lbl == null:
		return
	var n: int = stage.count_parts(area)
	_count_lbl.text = "Parts %d / %d\nEnemies %d / %d\nBoard %d x %d, %d high" % [n, Parts.LIMIT_TOTAL, stage.count_enemies(), Parts.LIMIT_ENEMIES, stage.SIZE.x, stage.SIZE.z, stage.SIZE.y]
	var full := n >= Parts.LIMIT_TOTAL
	_count_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if full else (Color(1.0, 0.85, 0.4) if n > Parts.LIMIT_TOTAL * 0.9 else Color(0.92, 0.96, 1.0)))

## True when there is room for n more parts; says why not otherwise.
func _room(n: int, part_name := "") -> bool:
	if stage.count_parts(area) + n > Parts.LIMIT_TOTAL:
		Sfx.play("ui_error")
		_say("Part limit reached (%d). Erase something first." % Parts.LIMIT_TOTAL)
		return false
	if part_name != "" and Parts.DEFS[part_name].get("enemy", false) and stage.count_enemies() + n > Parts.LIMIT_ENEMIES:
		_say("Enemy limit reached (%d)." % Parts.LIMIT_ENEMIES)
		return false
	return true

func _say(msg: String) -> void:
	_status.text = msg

func _cycle_view() -> void:
	view = (view + 1) % 3
	_status_update()

func _layer_step(d: int) -> void:
	if view == 2:
		depth = clampi(depth + d, stage.area_z(area), stage.area_z(area) + stage.SIZE.z - 1)
	else:
		layer = clampi(layer + d, 0, stage.SIZE.y - 1)
	pad_cell.y = layer
	_status_update()

func set_active(on: bool) -> void:
	active = on
	ui.visible = on
	_gizmo_root.visible = on
	_touches.clear()
	_stroking = false
	if on:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE

# ---------------------------------------------------------------- picking

func _over_ui(pos: Vector2) -> bool:
	for p in _panels:
		if p.is_visible_in_tree() and p.get_global_rect().has_point(pos):
			return true
	return false

# ---------------------------------------------------------------- terrain brush

func set_brush(m: String) -> void:
	brush_mode = m
	for k in _brush_btns:
		_brush_btns[k].button_pressed = k == m
	_status_update()

func brush_step(d: int) -> void:
	brush_size = clampf(brush_size + d, 1.0, 8.0)
	Sfx.play("ui_tap", -10.0)
	_status_update()

## One touch of the brush at a map point. Digging below the floor takes the plain ground there with it, so the valley shows.
func brush_at(p: Vector2, amount: float) -> bool:
	var t: Node3D = stage.terrain
	if not t.brush(brush_mode, p, brush_size, amount):
		return false
	if brush_mode == "dig":
		var r := int(ceil(brush_size))
		for cz in range(int(p.y) - r, int(p.y) + r + 1):
			for cx in range(int(p.x) - r, int(p.x) + r + 1):
				var c := Vector3i(cx, 0, cz)
				if stage.in_bounds(c) and stage.cells.has(c) and stage.cells[c]["p"] in ["ground", "dirt"]:
					var low: float = minf(minf(t.h[t._i(cx, cz)], t.h[t._i(cx + 1, cz)]), minf(t.h[t._i(cx + 1, cz + 1)], t.h[t._i(cx, cz + 1)]))
					if low < t.BASE - 0.05:
						_put(c, null)
	return true

func _brush_pick(pos: Vector2) -> void:
	var hit = stage.terrain.ray_hit(cam.project_ray_origin(pos), cam.project_ray_normal(pos))
	_brush_at = hit
	_brush_ring.visible = hit != null
	if hit != null:
		_brush_ring.position = hit + Vector3(0, 0.15, 0)
		_brush_ring.scale = Vector3(brush_size, 1.0, brush_size)

## A ready-made snow mountain with a slide, to play or to reshape.
func snow_stage() -> void:
	Demo.snow(stage)
	main.apply_theme()
	undo_stack.clear()
	sel = null
	_update_count()
	_say("Snow slide stage: press PLAY, or reshape it with the brush")

func _plane_axis() -> int:
	return 2 if view == 2 else 1

func _pick_plane(pos: Vector2, axis: int, value: float) -> Variant:
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	if absf(d[axis]) < 1e-5:
		return null
	var t := (value - o[axis]) / d[axis]
	if t <= 0.0:
		return null
	var p := o + d * t
	p[axis] = value + 0.001
	var c: Vector3i = stage.cell_of(p)
	if axis == 2:
		c.z = int(floor(value))
	else:
		c.y = int(round(value))
	return c if _inb(c) else null

## Finds what a screen point means: the part under it and where a new part would go.
func pick(pos: Vector2) -> Dictionary:
	if view != 0:
		var c = _pick_plane(pos, _plane_axis(), (depth + 0.5) if view == 2 else float(layer))
		if c == null:
			return {}
		return {"place": c, "cell": c, "hit": stage.part_at(c) != ""}
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	var r: Dictionary = stage.raycast(o, d)
	var pc = _pick_plane(pos, 1, float(layer))
	var plane_t := INF
	if pc != null:
		plane_t = (layer - o.y) / d.y
	if not r.is_empty() and r["dist"] <= plane_t + 0.01:
		var place: Vector3i = r["cell"] + r["normal"]
		var out := {"cell": r["cell"], "hit": true}
		if _inb(place):
			out["place"] = place
		return out
	if pc != null:
		return {"place": pc, "hit": false}
	return {}

func _show_ghost(c: Variant) -> void:
	if c == null:
		_ghost.visible = false
		_drop.visible = false
		return
	if _ghost_part != part + variant.get(part, ""):
		if _ghost_vis != null:
			_ghost_vis.queue_free()
		_ghost_vis = MeshLib.display(part, variant.get(part, ""))
		_ghost.add_child(_ghost_vis)
		_ghost_part = part + variant.get(part, "")
	_ghost_vis.rotation.y = -turn * PI / 2
	_ghost.visible = true
	_ghost.position = stage.center(c)
	var fy: float = stage.floor_below(Vector3(c.x + 0.5, c.y - 0.01, c.z + 0.5))
	if fy < -50.0:
		fy = 0.0
	var gap: float = c.y - fy
	_drop.visible = gap > 0.01
	_drop.position = Vector3(c.x + 0.5, c.y, c.z + 0.5)
	_drop.scale = Vector3(1, gap, 1)

# ---------------------------------------------------------------- editing

func _data_for(p: String) -> Dictionary:
	var d := {"p": p, "r": turn}
	if variant.has(p):
		d["c"] = variant[p]
	return d

func _put(c: Vector3i, data) -> void:
	var old = stage.cells.get(c)
	_group.append([c, old.duplicate() if old != null else null, data.duplicate() if data != null else null])
	stage.set_cell(c, data)
	_update_count()

func _commit() -> void:
	if not _group.is_empty():
		undo_stack.append(_group)
		if undo_stack.size() > 200:
			undo_stack.pop_front()
	_group = []

func place(c: Vector3i) -> bool:
	if not _inb(c) or stage.part_at(c) != "":
		return false
	var single: bool = Parts.DEFS[part].get("single", false)
	if not _room(0 if (single and not stage.find_part(part).is_empty()) else 1, part):
		return false
	if single:
		for o in stage.find_part(part):
			_put(o, null)
	_put(c, _data_for(part))
	Sfx.play("ui_place", -12.0)
	return true

## Draws a ramp from a start cell: n cells long, rising in direction dir (0..3), ground filled in under it.
## Used live while a finger drags, so it first takes back what the stroke drew before.
func draw_ramp(from: Vector3i, dir: int, n: int) -> int:
	for i in range(_group.size() - 1, -1, -1):
		stage.set_cell(_group[i][0], _group[i][1])
	_group = []
	var step: Vector3i = stage.DIRS[dir]
	var gentle := part == "gslope"
	var todo := []
	for i in n:
		var rise := (i / 2) if gentle else i
		var c := from + step * i + Vector3i(0, rise, 0)
		if not _inb(c):
			break
		for y in range(from.y, c.y):
			var u := Vector3i(c.x, y, c.z)
			if stage.part_at(u) == "":
				todo.append([u, {"p": "ground", "r": 0}])
		if stage.part_at(c) == "":
			var d := {"p": part, "r": dir}
			if gentle and i % 2 == 1:
				d["c"] = "hi"
			todo.append([c, d])
	if not _room(todo.size()):
		todo.clear()
	for e in todo:
		_put(e[0], e[1])
	_update_count()
	return todo.size()

func _ramp_drag(c: Vector3i) -> void:
	var d: Vector3i = c - _ramp_from
	if view == 2:
		d.z = 0
	var dir := 0
	var n := 0
	if absi(d.x) >= absi(d.z):
		dir = 0 if d.x >= 0 else 2
		n = absi(d.x) + 1
	else:
		dir = 1 if d.z >= 0 else 3
		n = absi(d.z) + 1
	if n == 1:
		dir = turn
	if n == _ramp_len and dir == _ramp_dir:
		return
	_ramp_len = n
	_ramp_dir = dir
	draw_ramp(_ramp_from, dir, n)
	_say("%s: %d long, %d high" % [Parts.label(part), n, ((n + 1) / 2) if part == "gslope" else n])

func erase(c: Vector3i) -> bool:
	if stage.part_at(c) == "":
		return false
	_put(c, null)
	Sfx.play("ui_erase", -12.0)
	return true

func undo() -> void:
	Sfx.play("ui_tap", -10.0)
	if undo_stack.is_empty():
		_say("Nothing to undo")
		return
	var g: Array = undo_stack.pop_back()
	for i in range(g.size() - 1, -1, -1):
		if g[i][0] is String:
			stage.terrain.restore(g[i][1])      # a brush stroke: the land goes back to how it was
		else:
			stage.set_cell(g[i][0], g[i][1])
	sel = null
	_status_update()

## Extrude: the whole flat, touching area of the same part on that face is pulled out one block.
func extrude(cell: Vector3i, normal: Vector3i) -> int:
	var p: String = stage.part_at(cell)
	if p == "" or not Parts.solid(p) or normal == Vector3i.ZERO:
		_say("Tap the face of a block to extrude it")
		return 0
	var axis := 0 if normal.x != 0 else (1 if normal.y != 0 else 2)
	var steps := []
	for a in 3:
		if a != axis:
			for sgn in [1, -1]:
				var v := Vector3i.ZERO
				v[a] = sgn
				steps.append(v)
	var seen := {cell: true}
	var todo := [cell]
	var region := []
	while not todo.is_empty() and region.size() < 600:
		var c: Vector3i = todo.pop_back()
		var out := c + normal
		if stage.part_at(c) != p or not _inb(out) or stage.part_at(out) != "":
			continue
		region.append(c)
		for v: Vector3i in steps:
			if not seen.has(c + v):
				seen[c + v] = true
				todo.append(c + v)
	if region.is_empty():
		_say("No room to extrude that way")
		return 0
	if not _room(region.size()):
		return 0
	for c: Vector3i in region:
		_put(c + normal, stage.cells[c].duplicate())
	_commit()
	_say("Extruded %d blocks" % region.size())
	return region.size()

## Scale: the selected shape grows (or shrinks) one block on all three sides at once.
func scale_sel(dir: int) -> bool:
	if sel == null:
		return false
	var ok := false
	for a in 3:
		if stretch(a, dir):
			ok = true
	return ok

func _sel_cells() -> Array:
	var out := []
	if sel == null:
		return out
	var o: Vector3i = sel["o"]
	var s: Vector3i = sel["s"]
	for x in s.x:
		for y in s.y:
			for z in s.z:
				out.append(o + Vector3i(x, y, z))
	return out

func _in_sel(c: Vector3i) -> bool:
	var o: Vector3i = sel["o"]
	var s: Vector3i = sel["s"]
	return c.x >= o.x and c.y >= o.y and c.z >= o.z and c.x < o.x + s.x and c.y < o.y + s.y and c.z < o.z + s.z

func move_sel(d: Vector3i) -> bool:
	if sel == null:
		return false
	var list := _sel_cells()
	for c: Vector3i in list:
		var t := c + d
		if not _inb(t) or (stage.part_at(t) != "" and not _in_sel(t)):
			Sfx.play("ui_error")
			_say("Can't move there - something is in the way")
			return false
	var datas := []
	for c: Vector3i in list:
		datas.append(stage.cells.get(c))
		if stage.cells.has(c):
			_put(c, null)
	for i in list.size():
		if datas[i] != null:
			_put(list[i] + d, datas[i])
	sel["o"] += d
	_commit()
	_status_update()
	return true

func stretch(axis: int, dir: int) -> bool:
	if sel == null:
		return false
	var o: Vector3i = sel["o"]
	var s: Vector3i = sel["s"]
	if dir < 0:
		if s[axis] <= 1:
			_say("Already one block on that side")
			return false
		for c: Vector3i in _sel_cells():
			if c[axis] == o[axis] + s[axis] - 1 and stage.cells.has(c):
				_put(c, null)
		sel["s"][axis] -= 1
	else:
		var add := []
		for c: Vector3i in _sel_cells():
			if c[axis] == o[axis] + s[axis] - 1:
				var t := c
				t[axis] += 1
				if not _inb(t) or stage.part_at(t) != "":
					_say("No room to grow that way")
					return false
				add.append([t, stage.cells.get(c)])
		if not _room(add.size()):
			return false
		for e in add:
			if e[1] != null:
				_put(e[0], e[1].duplicate())
		sel["s"][axis] += 1
	_commit()
	_status_update()
	return true

## Type: steps a part through its kinds (what a box holds, a door's suit, normal / big / winged enemies).
func _type() -> void:
	_turn(true)

func _turns(p: String) -> bool:
	return not Parts.VARIANTS.has(p) or Parts.DEFS[p].get("enemy", false)

func _turn(kind_only := false) -> void:
	Sfx.play("ui_turn", -10.0)
	if tool == "move" and sel != null:
		for c: Vector3i in _sel_cells():
			var d = stage.cells.get(c)
			if d == null:
				continue
			var nd: Dictionary = d.duplicate()
			if kind_only and not Parts.VARIANTS.has(nd["p"]):
				continue
			if Parts.VARIANTS.has(nd["p"]) and (kind_only or not _turns(nd["p"])):
				var list: Array = Parts.VARIANTS[nd["p"]]
				nd["c"] = list[(list.find(nd.get("c", list[0])) + 1) % list.size()]
				_put(c, nd)
				_say(Parts.label(nd["p"]) + " is now: " + Parts.variant_label(nd["c"]))
			else:
				nd["r"] = (nd.get("r", 0) + 1) % 4
				_put(c, nd)
		_commit()
		return
	if variant.has(part) and (kind_only or not _turns(part)):
		var list: Array = Parts.VARIANTS[part]
		variant[part] = list[(list.find(variant[part]) + 1) % list.size()]
	elif not kind_only:
		turn = (turn + 1) % 4
	else:
		_say(Parts.label(part) + " has only one kind")
		return
	_status_update()

func select_cell(c: Vector3i) -> void:
	sel = {"o": c, "s": Vector3i.ONE}
	_status_update()

func _toggle_menu() -> void:
	Sfx.play("ui_open", -12.0)
	_menu_panel.visible = not _menu_panel.visible
	_parts_panel.visible = false
	_rules_panel.visible = false
	_auto_panel.visible = false

func _toggle_auto() -> void:
	Sfx.play("ui_open", -12.0)
	_auto_panel.visible = not _auto_panel.visible
	_parts_panel.visible = false
	_rules_panel.visible = false

## Builds a fresh random stage at the chosen level. Tap again for a different one.
func auto_build(level: String, seed_n := -1) -> void:
	if seed_n < 0:
		seed_n = randi() % 1000000
	set_area(0)
	last_auto = AutoBuild.build(stage, level, seed_n)
	main.apply_theme()
	undo_stack.clear()
	sel = null
	_auto_panel.visible = false
	focus = last_auto["start"] + Vector3(5, 0, 0)
	_update_count()
	_rules_refresh()
	Sfx.play("rebuild", -8.0)
	_say("Auto build: %s stage made - press PLAY (tap Auto again for another)" % AutoBuild.NAMES[level])

func _new_stage() -> void:
	set_area(0)
	Demo.flat(stage)
	stage.rules = {"time": 0, "need": "goal", "theme": "meadow"}
	main.apply_theme()
	undo_stack.clear()
	sel = null
	_update_count()
	_say("New empty stage")

func _save() -> void:
	var ok: bool = stage.save_file(SAVE_PATH)
	Sfx.play("ui_save" if ok else "ui_error")
	_say("Saved" if ok else "Could not save")

func _share() -> void:
	if stage.find_part("start").is_empty() or stage.find_part("goal").is_empty():
		Sfx.play("ui_error")
		_say("Add a Start and a Goal before sharing")
		return
	if not main.is_cleared():
		_say("Beat your stage first, then it can be shared")
		main.begin_clear_check()
		return
	var code: String = main.share_stage()
	Sfx.play("ui_save")
	_say("Stage link ready to send" if OS.has_feature("web") else "Stage code copied (%d letters)" % code.length())

func _enter_code(code: String) -> bool:
	if code.strip_edges() == "":
		return false
	var keep: Dictionary = stage.to_data()
	set_area(0)
	if not stage.from_code(code):
		stage.from_data(keep)
		Sfx.play("ui_error")
		_say("That stage code did not work")
		return false
	main.apply_theme()
	undo_stack.clear()
	sel = null
	_update_count()
	_rules_refresh()
	Sfx.play("ui_open")
	_say("Stage loaded from code")
	return true

func _load() -> void:
	set_area(0)
	if stage.load_file(SAVE_PATH):
		main.apply_theme()
		undo_stack.clear()
		sel = null
		_update_count()
		_say("Loaded your saved stage")
	else:
		_say("No saved stage yet")

# ---------------------------------------------------------------- input

func _stroke_begin(pos: Vector2) -> void:
	var pk := pick(pos)
	_group = []
	_stroking = true
	_last_cell = Vector3i(-1, -1, -1)
	match tool:
		"build":
			if pk.has("place"):
				var c: Vector3i = pk["place"]
				if view != 0 and pk["hit"]:
					return
				_plane_val = c[_plane_axis()]
				_last_cell = c
				if Parts.wedge(part):
					_ramp_from = c
					_ramp_len = 0
					_ramp_dir = -1
					_ramp_drag(c)
					return
				place(c)
				_show_ghost(c)
		"erase":
			if pk.get("hit", false):
				_erase_y = pk["cell"].y
				erase(pk["cell"])
		"terrain":
			_brush_snap = stage.terrain.snapshot()
			_brush_pick(pos)
			if _brush_at != null:
				brush_at(Vector2(_brush_at.x, _brush_at.z), 0.25 if brush_mode != "smooth" else 0.5)
		"extrude":
			if pk.get("hit", false):
				var nrm: Vector3i = Vector3i.UP if view == 1 else (Vector3i(0, 0, 1) if view == 2 else (pk.get("place", pk["cell"]) - pk["cell"]))
				extrude(pk["cell"], nrm)
		"move":
			if pk.get("hit", false):
				select_cell(pk["cell"])
				_last_cell = pk["cell"]
			else:
				sel = null
				_last_cell = Vector3i(-1, -1, -1)
				_status_update()

func _stroke_move(pos: Vector2) -> void:
	match tool:
		"terrain":
			_brush_pick(pos)
		"build":
			var axis := _plane_axis()
			var c = _pick_plane(pos, axis, (_plane_val + 0.5) if axis == 2 else float(_plane_val))
			if c != null and c != _last_cell and _ramp_from != null:
				_last_cell = c
				_ramp_drag(c)
			elif c != null and c != _last_cell:
				_last_cell = c
				place(c)
				_show_ghost(c)
		"move":
			# dragging across blocks stretches the selection box over the whole shape
			var pk := pick(pos)
			if _last_cell.x >= 0 and pk.get("hit", false) and sel != null:
				var a: Vector3i = _last_cell
				var b: Vector3i = pk["cell"]
				var lo := Vector3i(mini(a.x, b.x), mini(a.y, b.y), mini(a.z, b.z))
				var hi := Vector3i(maxi(a.x, b.x), maxi(a.y, b.y), maxi(a.z, b.z))
				if sel["o"] != lo or sel["s"] != hi - lo + Vector3i.ONE:
					sel = {"o": lo, "s": hi - lo + Vector3i.ONE}
					_status_update()
		"erase":
			var pk := pick(pos)
			if pk.get("hit", false) and (view != 0 or pk["cell"].y == _erase_y):
				erase(pk["cell"])

func _stroke_end() -> void:
	_stroking = false
	_ramp_from = null
	if tool == "terrain":
		if _brush_snap != null and (_brush_snap[0] != stage.terrain.h or _brush_snap[1] != stage.terrain.paint):
			_group.append(["terrain", _brush_snap])
		_brush_snap = null
		_brush_at = null
		_brush_ring.visible = false
	if tool == "build" and not _group.is_empty():
		var lo := Vector3i(999, 999, 999)
		var hi := Vector3i(-999, -999, -999)
		for e in _group:
			if e[2] != null:
				var c: Vector3i = e[0]
				lo = Vector3i(mini(lo.x, c.x), mini(lo.y, c.y), mini(lo.z, c.z))
				hi = Vector3i(maxi(hi.x, c.x), maxi(hi.y, c.y), maxi(hi.z, c.z))
		if hi.x >= lo.x:
			last_shape = {"o": lo, "s": hi - lo + Vector3i.ONE}
	_commit()
	_ghost.visible = false
	_drop.visible = false

func _stroke_cancel() -> void:
	if not _stroking:
		return
	_stroking = false
	_ramp_from = null
	for i in range(_group.size() - 1, -1, -1):
		stage.set_cell(_group[i][0], _group[i][1])
	_group = []
	if _brush_snap != null:
		stage.terrain.restore(_brush_snap)
		_brush_snap = null
	_brush_at = null
	_brush_ring.visible = false
	_ghost.visible = false
	_drop.visible = false

func _pan(delta: Vector2) -> void:
	var k := dist / 620.0
	var right := cam.global_transform.basis.x
	var fwd := cam.global_transform.basis.y
	if view == 0:
		fwd = Vector3(-sin(yaw), 0, -cos(yaw))
		right.y = 0
	focus += (-right.normalized() * delta.x + fwd.normalized() * delta.y) * k
	var zo := Vector3(0, 0, stage.area_z(area))
	focus = focus.clamp(Vector3(-4, -2, -4) + zo, Vector3(stage.SIZE) + Vector3(4, 4, 4) + zo)

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _over_ui(event.position):
				return
			if _parts_panel.visible:
				_parts_panel.visible = false
				return
			_touches[event.index] = event.position
			if _touches.size() == 1:
				_stroke_begin(event.position)
			elif _touches.size() == 2:
				_stroke_cancel()
				var v: Array = _touches.values()
				_g_dist = v[0].distance_to(v[1])
				_g_mid = (v[0] + v[1]) * 0.5
				_g_ang = (v[1] - v[0]).angle()
		elif _touches.has(event.index):
			_touches.erase(event.index)
			if _touches.is_empty() and _stroking:
				_stroke_end()
	elif event is InputEventScreenDrag:
		if not _touches.has(event.index):
			return
		_touches[event.index] = event.position
		if _touches.size() == 1 and _stroking:
			_stroke_move(event.position)
		elif _touches.size() >= 2:
			var v: Array = _touches.values()
			var nd: float = v[0].distance_to(v[1])
			var mid: Vector2 = (v[0] + v[1]) * 0.5
			var ang: float = (v[1] - v[0]).angle()
			if _g_dist > 1.0:
				dist = clampf(dist * _g_dist / maxf(nd, 1.0), 6.0, 70.0)
			_pan(mid - _g_mid)
			if view == 0:
				yaw -= angle_difference(_g_ang, ang)
			_g_dist = nd
			_g_mid = mid
			_g_ang = ang
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yaw -= event.relative.x * 0.008
			pitch = clampf(pitch - event.relative.y * 0.006, -1.5, -0.15)
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan(event.relative)
		elif event.button_mask == 0 and tool == "build" and _touches.is_empty() and not _over_ui(event.position):
			var pk := pick(event.position)
			_show_ghost(pk.get("place"))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(6.0, dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(70.0, dist * 1.1)
	elif event.is_action_pressed("pad_start"):
		main.start_play()
	elif event.is_action_pressed("pad_back"):
		_cycle_view()
	elif event is InputEventJoypadButton and event.pressed:
		_pad_on = true
		if event.is_action("pad_a"):
			_group = []
			if tool == "erase":
				erase(pad_cell)
			elif tool == "move":
				if stage.part_at(pad_cell) != "":
					select_cell(pad_cell)
			else:
				place(pad_cell)
			_commit()
		elif event.is_action("pad_b"):
			_group = []
			erase(pad_cell)
			_commit()
		elif event.is_action("pad_y"):
			_layer_step(1)
		elif event.is_action("pad_x"):
			_layer_step(-1)
		elif event.is_action("pad_lb") or event.is_action("pad_rb"):
			var i := palette.find(part) + (1 if event.is_action("pad_rb") else -1)
			_pick_part(palette[posmod(i, palette.size())])

func _process(dt: float) -> void:
	if not active:
		return
	if _stroking and tool == "terrain" and _brush_at != null:      # the brush keeps working while it is held
		brush_at(Vector2(_brush_at.x, _brush_at.z), minf(dt, 0.05) * (4.0 if brush_mode != "smooth" else 6.0))
	# camera
	var c2 := Ctl.get_cam()
	yaw -= c2.x * dt * 2.0
	pitch = clampf(pitch + c2.y * dt * 1.2, -1.5, -0.15)
	var kv := Input.get_vector("mv_l", "mv_r", "mv_u", "mv_d")
	if kv.length() > 0.3 and Input.get_connected_joypads().is_empty():
		_pan(Vector2(-kv.x, -kv.y) * dt * 500.0)
	elif kv.length() > 0.5:
		_pad_on = true
		_pad_t -= dt
		if _pad_t <= 0.0:
			_pad_t = 0.13
			var f := Vector3(kv.x, 0, kv.y).rotated(Vector3.UP, yaw if view == 0 else 0.0)
			var stepv := Vector3i(roundi(f.x), 0, roundi(f.z))
			if view == 2:
				stepv = Vector3i(roundi(kv.x), -roundi(kv.y), 0)
			pad_cell = (pad_cell + stepv).clamp(Vector3i(0, 0, stage.area_z(area)), stage.SIZE - Vector3i.ONE + Vector3i(0, 0, stage.area_z(area)))
			if view == 2:
				pad_cell.z = depth
			else:
				pad_cell.y = layer
			focus = focus.lerp(stage.center(pad_cell), 0.3)
	else:
		_pad_t = 0.0
	if _pad_on and tool == "build" and _touches.is_empty():
		_show_ghost(pad_cell)
	_update_camera()
	# working plane
	if view == 2:
		_plane.rotation = Vector3.ZERO
		_plane.scale = Vector3(stage.SIZE.x, stage.SIZE.y, 1)
		_plane.position = Vector3(stage.SIZE.x * 0.5, stage.SIZE.y * 0.5, depth + 0.5)
		_plane.material_override.set_shader_parameter("cells", Vector2(stage.SIZE.x, stage.SIZE.y))
	else:
		_plane.rotation = Vector3(-PI / 2, 0, 0)
		_plane.scale = Vector3(stage.SIZE.x, stage.SIZE.z, 1)
		_plane.position = Vector3(stage.SIZE.x * 0.5, layer + 0.02, stage.SIZE.z * 0.5 + stage.area_z(area))
		_plane.material_override.set_shader_parameter("cells", Vector2(stage.SIZE.x, stage.SIZE.z))
	# selection gizmo
	var show: bool = tool == "move" and sel != null
	_sel_box.visible = show
	for i in 6:
		_arrows[i]["node"].visible = show
		_arrow_btns[i].visible = show
	if show:
		var o := Vector3(sel["o"])
		var s := Vector3(sel["s"])
		_sel_box.position = o - Vector3.ONE * 0.03
		_sel_box.scale = s + Vector3.ONE * 0.06
		var mid := o + s * 0.5
		for i in 6:
			var d := Vector3(_arrows[i]["dir"])
			var base := mid + d * (absf(d.dot(s)) * 0.5 + 0.1)
			_arrows[i]["node"].position = base
			var tip: Vector3 = base + d * 1.75
			var b: Button = _arrow_btns[i]
			if cam.is_position_behind(tip):
				b.visible = false
			else:
				b.position = cam.unproject_position(tip) - b.size * 0.5

func _update_camera() -> void:
	if view == 0:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 55
		var off := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, dist)
		cam.global_position = focus + off
		cam.look_at(focus, Vector3.UP)
	elif view == 1:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = dist * 1.1
		cam.global_position = Vector3(focus.x, 60, focus.z)
		cam.global_transform.basis = Basis(Vector3.RIGHT, Vector3(0, 0, -1), Vector3.UP)
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = dist * 0.8
		cam.global_position = Vector3(focus.x, focus.y + 2.0, 80)
		cam.global_transform.basis = Basis.IDENTITY
