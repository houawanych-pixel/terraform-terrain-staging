extends Control
## The title screen: the game's name over a playground you can already run around in, with big friendly buttons.

var main: Node3D
var _list: PanelContainer
var _menu: Control
const Stages = preload("res://scripts/stages.gd")

static func pill(col: Color, radius := 26) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.border_color = Color(1, 1, 1, 0.9)
	s.set_border_width_all(4)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 4)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func big_btn(text: String, col: Color, cb: Callable, parent: Node, size := Vector2(250, 84)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_stylebox_override("normal", pill(col))
	b.add_theme_stylebox_override("hover", pill(col.lightened(0.12)))
	b.add_theme_stylebox_override("pressed", pill(col.darkened(0.18)))
	b.pressed.connect(func():
		Sfx.play("ui_tap", -6.0)
		cb.call())
	parent.add_child(b)
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 70)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(top)
	for line in [["TERRAFORM", 76, Color(1.0, 0.86, 0.25)], ["TERRAIN STAGING", 50, Color(1, 1, 1)]]:
		var l := Label.new()
		l.text = line[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", line[1])
		l.add_theme_color_override("font_color", line[2])
		l.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.3))
		l.add_theme_constant_override("outline_size", 14)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(l)
	var sub := Label.new()
	sub.text = "Run around - this is your playground"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.3))
	sub.add_theme_constant_override("outline_size", 8)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 34)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu.add_child(row)
	big_btn("MAKE", Color(0.98, 0.62, 0.1), func(): main.leave_title("make"), row, Vector2(200, 80))
	big_btn("PLAY", Color(0.15, 0.7, 0.35), func(): show_list(true), row, Vector2(200, 80))
	big_btn("AUTO", Color(0.2, 0.55, 0.95), func(): main.leave_title("auto"), row, Vector2(160, 80))
	# the stage list
	_list = PanelContainer.new()
	_list.add_theme_stylebox_override("panel", pill(Color(0.1, 0.13, 0.24, 0.96), 22))
	_list.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_list.grow_vertical = Control.GROW_DIRECTION_BOTH
	_list.visible = false
	add_child(_list)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_list.add_child(vb)
	var head := Label.new()
	head.text = "Pick a stage"
	head.add_theme_font_size_override("font_size", 28)
	head.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
	vb.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var tag_col := {"Showcase": Color(0.6, 0.4, 0.9), "Easy": Color(0.15, 0.7, 0.35), "Medium": Color(0.95, 0.6, 0.1), "Hard": Color(0.9, 0.25, 0.25)}
	for e in Stages.LIST:
		var b := big_btn("%s\n%s - %s" % [e["name"], e["tag"], e["blurb"]], tag_col[e["tag"]].darkened(0.25), func(): main.leave_title("stage:" + e["id"]), grid, Vector2(430, 78))
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_constant_override("outline_size", 4)
	big_btn("Back", Color(0.35, 0.38, 0.5), func(): show_list(false), vb, Vector2(200, 58)).add_theme_font_size_override("font_size", 22)

func show_list(v: bool) -> void:
	_list.visible = v
	_menu.visible = not v
