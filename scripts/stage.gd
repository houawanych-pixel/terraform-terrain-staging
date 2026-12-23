extends Node3D
## The stage: a 3D grid of parts, drawn with one shared model per block type.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const SIZE := Vector3i(48, 16, 32)
const VIS := ["ground", "slope", "stone", "brick", "box", "ice"]
const DIRS := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]

signal fx(kind: String, pos: Vector3)
signal box_item(kind: String, cell: Vector3i)
signal coin_freed(cell: Vector3i)

var cells := {}        # the design: Vector3i -> {"p": part, "r": turn, "c": box item}
var grid := {}         # what is live right now (the design, or a play copy)
var playing := false
var _mm := {}
var _rows := {}
var _dirty_parts := {}
var _dirty_rows := {}
var _props := {}
var _props_root: Node3D
var _rows_root: Node3D
var _box_shape := {}

func _ready() -> void:
	process_physics_priority = -10
	grid = cells
	_rows_root = Node3D.new()
	add_child(_rows_root)
	_props_root = Node3D.new()
	add_child(_props_root)
	for p in VIS:
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = MeshLib.wedge() if p == "slope" else MeshLib.rounded_box()
		mmi.multimesh = mm
		mmi.material_override = MeshLib.block_material(p)
		mmi.custom_aabb = AABB(Vector3.ZERO, Vector3(SIZE))
		add_child(mmi)
		_mm[p] = mmi

func _process(_dt: float) -> void:
	flush()

func _physics_process(_dt: float) -> void:
	flush()

static func in_bounds(c: Vector3i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.z >= 0 and c.x < SIZE.x and c.y < SIZE.y and c.z < SIZE.z

static func cell_of(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x), floori(p.y), floori(p.z))

static func center(c: Vector3i) -> Vector3:
	return Vector3(c) + Vector3(0.5, 0.5, 0.5)

func part_at(c: Vector3i) -> String:
	var d = grid.get(c)
	return d["p"] if d != null else ""

func solid_at(c: Vector3i) -> bool:
	return Parts.solid(part_at(c))

func set_cell(c: Vector3i, data) -> void:
	var old = grid.get(c)
	if old != null:
		_dirty_parts[Parts.vis(old["p"])] = true
	if data == null:
		grid.erase(c)
	else:
		grid[c] = data
		_dirty_parts[Parts.vis(data["p"])] = true
	_dirty_parts["ground"] = true
	_dirty_parts["slope"] = true
	_dirty_rows[Vector2i(c.y, c.z)] = true
	_update_prop(c)

func clear_all() -> void:
	for c in grid.keys():
		set_cell(c, null)

func _update_prop(c: Vector3i) -> void:
	if _props.has(c):
		_props[c].queue_free()
		_props.erase(c)
	var d = grid.get(c)
	if d == null:
		return
	var p: String = d["p"]
	if Parts.solid(p) and p != "fcoin":
		return
	if playing and p != "fcoin":
		return
	var n := MeshLib.prop(p)
	n.position = center(c)
	n.rotation.y = -d.get("r", 0) * PI / 2
	_props_root.add_child(n)
	_props[c] = n

func flush() -> void:
	if not _dirty_parts.is_empty():
		for p in _dirty_parts:
			if _mm.has(p):
				_rebuild_mm(p)
		_dirty_parts.clear()
	if not _dirty_rows.is_empty():
		for k in _dirty_rows:
			_rebuild_row(k)
		_dirty_rows.clear()

func _rebuild_mm(p: String) -> void:
	var list := []
	for c in grid:
		if Parts.vis(grid[c]["p"]) == p:
			list.append(c)
	var mm: MultiMesh = _mm[p].multimesh
	mm.instance_count = list.size()
	for i in list.size():
		var c: Vector3i = list[i]
		var d: Dictionary = grid[c]
		var t := Transform3D(Basis(Vector3.UP, -d.get("r", 0) * PI / 2), center(c))
		mm.set_instance_transform(i, t)
		var top := 0.0 if solid_at(c + Vector3i.UP) else 1.0
		mm.set_instance_custom_data(i, Color(top, 1.0 if d.get("used", false) else 0.0, 0, 0))

func _rebuild_row(k: Vector2i) -> void:
	if _rows.has(k):
		_rows[k].free()
		_rows.erase(k)
	var body := StaticBody3D.new()
	var count := 0
	var x := 0
	while x < SIZE.x:
		var c := Vector3i(x, k.x, k.y)
		var p := part_at(c)
		if not Parts.solid(p):
			x += 1
			continue
		if p == "slope":
			var cs := CollisionShape3D.new()
			var shp := ConvexPolygonShape3D.new()
			shp.points = MeshLib.wedge_points()
			cs.shape = shp
			cs.transform = Transform3D(Basis(Vector3.UP, -grid[c].get("r", 0) * PI / 2), center(c))
			body.add_child(cs)
			count += 1
			x += 1
			continue
		var x0 := x
		while x < SIZE.x and Parts.solid(part_at(Vector3i(x, k.x, k.y))) and part_at(Vector3i(x, k.x, k.y)) != "slope":
			x += 1
		var n := x - x0
		if not _box_shape.has(n):
			var b := BoxShape3D.new()
			b.size = Vector3(n, 1, 1)
			_box_shape[n] = b
		var cs2 := CollisionShape3D.new()
		cs2.shape = _box_shape[n]
		cs2.position = Vector3(x0 + n * 0.5, k.x + 0.5, k.y + 0.5)
		body.add_child(cs2)
		count += 1
	if count == 0:
		body.free()
		return
	_rows_root.add_child(body)
	_rows[k] = body

## Steps a ray through the grid. Returns {} or {cell, normal, dist}.
func raycast(o: Vector3, d: Vector3, maxd := 200.0, solid_only := false) -> Dictionary:
	d = d.normalized()
	var c := cell_of(o)
	var stp := Vector3i(signi(int(signf(d.x))), signi(int(signf(d.y))), signi(int(signf(d.z))))
	var tmax := Vector3.ZERO
	var tdel := Vector3.ZERO
	for a in 3:
		if absf(d[a]) < 1e-6:
			tmax[a] = INF
			tdel[a] = INF
		else:
			var nxt: float = (c[a] + (1 if d[a] > 0 else 0)) - o[a]
			tmax[a] = nxt / d[a]
			tdel[a] = 1.0 / absf(d[a])
	var normal := Vector3i.ZERO
	var t := 0.0
	for _i in 600:
		if in_bounds(c):
			var p := part_at(c)
			if p != "" and (not solid_only or Parts.solid(p)):
				return {"cell": c, "normal": normal, "dist": t}
		var a := 0
		if tmax.y < tmax.x and tmax.y <= tmax.z:
			a = 1
		elif tmax.z < tmax.x and tmax.z < tmax.y:
			a = 2
		t = tmax[a]
		if t > maxd:
			break
		tmax[a] += tdel[a]
		c[a] += stp[a]
		normal = Vector3i.ZERO
		normal[a] = -stp[a]
	return {}

## Height of the first solid top at or below a point (for shadows and enemies).
func floor_below(p: Vector3) -> float:
	var c := cell_of(p)
	c.y = mini(c.y, SIZE.y - 1)
	while c.y >= 0:
		var part := part_at(c)
		if Parts.solid(part):
			if part == "slope":
				var r: int = grid[c].get("r", 0)
				var f := p.x - c.x
				if r == 1: f = p.z - c.z
				elif r == 2: f = 1.0 - (p.x - c.x)
				elif r == 3: f = 1.0 - (p.z - c.z)
				return c.y + clampf(f, 0.0, 1.0)
			return c.y + 1.0
		c.y -= 1
	return -100.0

# ---------- play ----------

func begin_play() -> void:
	playing = true
	grid = cells.duplicate(true)
	_refresh_all()

func end_play() -> void:
	playing = false
	grid = cells
	_refresh_all()

func _refresh_all() -> void:
	for c in _props.keys():
		_props[c].queue_free()
	_props.clear()
	for k in _rows.keys():
		_rows[k].free()
	_rows.clear()
	for p in VIS:
		_dirty_parts[p] = true
	for c in grid:
		_dirty_rows[Vector2i(c.y, c.z)] = true
		_update_prop(c)
	flush()

func hit_from_below(c: Vector3i, big: bool) -> void:
	var p := part_at(c)
	if p == "brick":
		if big:
			break_block(c)
		else:
			fx.emit("bump", center(c))
	elif p == "box":
		open_box(c)

func open_box(c: Vector3i) -> void:
	var d: Dictionary = grid[c]
	if d.get("used", false):
		fx.emit("bump", center(c))
		return
	d["used"] = true
	_dirty_parts["box"] = true
	box_item.emit(d.get("c", "coin"), c)

func break_block(c: Vector3i) -> void:
	set_cell(c, null)
	fx.emit("break", center(c))

## Ground pound on a cell. Returns true if the cell broke.
func pound(c: Vector3i, big: bool) -> bool:
	var p := part_at(c)
	if p == "brick" and big:
		break_block(c)
		return true
	if p == "box":
		open_box(c)
	return false

func melt(c: Vector3i) -> bool:
	var p := part_at(c)
	if p == "" or not Parts.DEFS[p].get("melts", false):
		return false
	set_cell(c, null)
	fx.emit("melt", center(c))
	if p == "fcoin":
		coin_freed.emit(c)
	return true

# ---------- save / load ----------

func to_data() -> Dictionary:
	var list := []
	for c in cells:
		var d: Dictionary = cells[c]
		list.append([c.x, c.y, c.z, d["p"], d.get("r", 0), d.get("c", "")])
	return {"v": 1, "name": "Stage", "cells": list}

func from_data(data: Dictionary) -> void:
	clear_all()
	for e in data.get("cells", []):
		var d := {"p": String(e[3]), "r": int(e[4])}
		if String(e[5]) != "":
			d["c"] = String(e[5])
		if Parts.DEFS.has(d["p"]):
			set_cell(Vector3i(int(e[0]), int(e[1]), int(e[2])), d)
	flush()

func save_file(path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_data()))
	return true

func load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_data(parsed)
	return true

func find_part(p: String) -> Array:
	var out := []
	for c in grid:
		if grid[c]["p"] == p:
			out.append(c)
	return out
