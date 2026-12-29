extends Node
## Aurora's eyes in Terraform Terrain Staging. Every half second it hands the web page what is going on as window.TTS
## (screen, tool, part, counts, the words on screen, where the buttons are), and does what the page asks in window.TTS_DO.
## The other half is docs/guide.js; Aurora herself is the shared aurora.js on Hova Matrix. Off the web it does nothing.

var _t := 0.0
var _save_t := 0.0
var web := OS.has_feature("web")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	if not web:
		return
	var ask = JavaScriptBridge.eval("(()=>{const q=window.TTS_DO&&window.TTS_DO.shift();return q?JSON.stringify(q):''})()", true)
	if ask is String and ask != "":
		do(JSON.parse_string(ask))
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.4
	JavaScriptBridge.eval("window.TTS=" + JSON.stringify(look()), true)
	_save_t -= 0.4
	var main := get_tree().current_scene
	if _save_t <= 0.0 and main != null and main.get("stage") != null and main.mode == "edit":
		_save_t = 6.0
		JavaScriptBridge.eval("window.TTS_SAVE=" + JSON.stringify(main.stage.to_code()), true)

## What is going on right now, in plain data.
func look() -> Dictionary:
	var main := get_tree().current_scene
	if main == null or main.get("editor") == null or main.get("stage") == null:
		return {"screen": "loading", "buttons": []}
	var ed = main.editor
	var st = main.stage
	var o := {"screen": "title" if main.title_on else str(main.mode), "buttons": buttons(main), "fps": Engine.get_frames_per_second(), "paused": get_tree().paused}
	o["rules"] = st.rules
	o["parts"] = [st.count_parts(0), st.count_parts(1), Parts.LIMIT_TOTAL]
	o["enemies"] = [st.count_enemies(), Parts.LIMIT_ENEMIES]
	o["board"] = [st.SIZE.x, st.SIZE.y, st.SIZE.z]
	o["has_start"] = not st.find_part("start").is_empty()
	o["has_goal"] = not st.find_part("goal").is_empty()
	o["flags"] = st.find_part("checkpoint").size()
	o["cleared"] = main.is_cleared() if main.mode == "edit" else false
	o["check"] = [main.clear_i + 1, main.clear_runs.size()] if main.clear_i >= 0 else []
	if main.mode == "edit":
		var p: String = ed.part
		o["tool"] = ed.tool
		o["part"] = Parts.label(p)
		o["note"] = str(Parts.DEFS[p].get("note", ""))
		o["kind"] = str(ed.variant.get(p, ""))
		o["world"] = "Under" if ed.area == 1 else "Main"
		o["height"] = ed.layer
		o["view"] = ed.VIEW_NAME[ed.view]
		o["words"] = ed._status.text
		o["count"] = ed._count_lbl.text.replace("\n", ", ")
		var open := []
		for pair in [["Menu", ed._menu_panel], ["Parts list", ed._parts_panel], ["Stage rules", ed._rules_panel], ["Auto build", ed._auto_panel], ["Terrain brush", ed.get("_brush_panel")]]:
			if pair[1] != null and pair[1].visible:
				open.append(pair[0])
		o["open"] = open
		if ed.get("brush_mode") != null:
			o["brush"] = [str(ed.brush_mode), ed.get("brush_size")]
	else:
		var h = main.hero
		if h != null and is_instance_valid(h):
			o["hero"] = {"kind": str(Parts.HERO_NAMES.get(str(st.rules.get("hero", "runner")), "Runner")), "coins": h.coins, "power": ["small", "grown", "ember", "frost"][clampi(h.power, 0, 3)], "under": st.area_at(h.global_position) == 1}
		o["time"] = ceili(main.time_left) if int(st.rules.get("time", 0)) > 0 else -1
		o["left"] = main.need_left() if str(st.rules.get("need", "goal")) != "goal" else -1
		o["words"] = main.play_ui.banner
		o["cam"] = "chase" if main.cam_chase else "free"
	return o

## What can be tapped now, and where it is on the page (0 to 1 across and down).
func buttons(root: Node) -> Array:
	var out := []
	var v := get_viewport().get_visible_rect().size
	for b in root.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree():
			continue
		var r: Rect2 = b.get_global_rect()
		var t: String = b.text if b.text != "" else b.tooltip_text
		if t == "":
			continue
		out.append({"t": t.replace("\n", " "), "off": b.disabled, "on": b.toggle_mode and b.button_pressed, "r": [snappedf(r.position.x / v.x, 0.001), snappedf(r.position.y / v.y, 0.001), snappedf(r.size.x / v.x, 0.001), snappedf(r.size.y / v.y, 0.001)]})
	var main := get_tree().current_scene
	if main != null and main.get("mode") == "play" and main.get("play_ui") != null:
		var pu = main.play_ui
		for pair in [["MAKE" if main.title_on else "EDIT", pu._edit_rect], ["CAM", pu._cam_rect]]:
			var r2: Rect2 = pair[1]
			out.append({"t": pair[0], "off": false, "on": false, "r": [snappedf(r2.position.x / v.x, 0.001), snappedf(r2.position.y / v.y, 0.001), snappedf(r2.size.x / v.x, 0.001), snappedf(r2.size.y / v.y, 0.001)]})
	return out

func do(q) -> void:
	if not q is Dictionary:
		return
	match str(q.get("do", "")):
		"pause":
			var main := get_tree().current_scene
			var on: bool = bool(q.get("on", false)) and main != null and main.get("mode") == "play"
			get_tree().paused = on
			if not on:
				Ctl.clear()
		"duck":
			AudioServer.set_bus_volume_db(0, -14.0 if q.get("on", false) else 0.0)
