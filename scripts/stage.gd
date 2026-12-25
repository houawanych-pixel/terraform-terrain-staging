extends Node3D
## The stage: a 3D grid of parts, drawn with one shared model per block type.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const Terrain = preload("res://scripts/terrain.gd")
const SIZE := Vector3i(48, 16, 32)
## A stage has two worlds: the Main world and an Under world of the same size, set far apart so neither is seen from the other.
## Rift gates of one colour link them.
const UNDER_Z := 400
const VIS := ["ground", "dirt", "slope", "gslope_lo", "gslope_hi", "stone", "brick", "box", "box_used", "ice", "powblock", "cannon",
	"toggle_red", "toggle_blue", "tblock_red", "tblock_blue", "tblock_first", "tblock_second", "falling", "spikes", "bouncer", "conveyor", "burner",
	"door_heart", "door_spade", "door_diamond", "door_club"]
const DIRS := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]

signal fx(kind: String, pos: Vector3)
signal box_item(kind: String, cell: Vector3i)
signal coin_freed(cell: Vector3i)
signal power(cell: Vector3i)
signal toggled

const PLAY_PROPS := ["fcoin", "cannon", "cloud", "tghost", "ladder", "updraft", "rail", "tube"]     # props that stay on screen while playing
var rules := {"time": 0, "need": "goal", "theme": "meadow"}     # stage rules: time limit in seconds (0 = none) and what clears it
var blink_on := false
var toggle_on := false     # false: red switch blocks are solid, true: blue ones are
var _flip_frame := -100

var cells := {}        # the design: Vector3i -> {"p": part, "r": turn, "c": box item}
var grid := {}         # what is live right now (the design, or a play copy)
var playing := false
var _mm := {}
var _rows := {}
var _dirty_vis := false
var _dirty_rows := {}
var _props := {}
var _props_root: Node3D
var _rows_root: Node3D
var _box_shape := {}
var terrain: Node3D          # the sculpted ground (scripts/terrain.gd)

func _ready() -> void:
	process_physics_priority = -10
	grid = cells
	_rows_root = Node3D.new()
	add_child(_rows_root)
	_props_root = Node3D.new()
	add_child(_props_root)
	terrain = Terrain.new()
	add_child(terrain)
	for p in VIS:
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if p == "slope":
			mm.mesh = MeshLib.block_mesh("ground", true)
		elif p == "gslope_lo":
			mm.mesh = MeshLib.block_mesh("ground", true, 0.0, 0.5)
		elif p == "gslope_hi":
			mm.mesh = MeshLib.block_mesh("ground", true, 0.5, 1.0)
		else:
			mm.mesh = MeshLib.block_mesh(p)
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3.ZERO, Vector3(SIZE.x, SIZE.y, UNDER_Z + SIZE.z))
		add_child(mmi)
		_mm[p] = mmi

func _process(dt: float) -> void:
	flush()
	var belt: StandardMaterial3D = MeshLib.block_mat("conveyor", 0)
	belt.uv1_offset.x = fposmod(belt.uv1_offset.x - dt * 1.5, 1.0)

func _physics_process(_dt: float) -> void:
	flush()

static func in_bounds(c: Vector3i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < SIZE.x and c.y < SIZE.y and ((c.z >= 0 and c.z < SIZE.z) or (c.z >= UNDER_Z and c.z < UNDER_Z + SIZE.z))

## 0 = Main world, 1 = Under world.
static func area_of(c: Vector3i) -> int:
	return 1 if c.z >= UNDER_Z / 2 else 0

static func area_at(p: Vector3) -> int:
	return 1 if p.z >= UNDER_Z * 0.5 else 0

static func area_z(area: int) -> int:
	return UNDER_Z * area

static func cell_of(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x), floori(p.y), floori(p.z))

static func center(c: Vector3i) -> Vector3:
	return Vector3(c) + Vector3(0.5, 0.5, 0.5)

func part_at(c: Vector3i) -> String:
	var d = grid.get(c)
	return d["p"] if d != null else ""

func solid_at(c: Vector3i) -> bool:
	return Parts.solid(part_at(c))

func _refresh_line_props(c: Vector3i) -> void:
	for nb in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
		if part_at(c + nb) in ["rail", "tube"]:
			_update_prop(c + nb)

## True when the cell is water, or holds a coin, enemy or gizmo that sits in water.
func wet(c: Vector3i) -> bool:
	var d = grid.get(c)
	return d != null and (d["p"] == "water" or d.get("w", false))

func set_cell(c: Vector3i, data) -> void:
	# water and a non-solid part can share a cell: the part keeps a "wet" mark, and leaves water behind when it goes
	var old = grid.get(c)
	if old != null and (old["p"] == "water" or old.get("w", false)):
		if data == null and old["p"] != "water":
			data = {"p": "water", "r": 0}
		elif data != null and data["p"] != "water" and not Parts.solid(data["p"]):
			data["w"] = true
	elif old != null and data != null and data["p"] == "water" and not Parts.solid(old["p"]) and old["p"] != "water":
		data = old.duplicate()
		data["w"] = true
	if data == null:
		grid.erase(c)
	else:
		grid[c] = data
	_dirty_vis = true
	_dirty_rows[Vector2i(c.y, c.z)] = true
	if (old != null and Parts.pane(old["p"])) or (data != null and Parts.pane(data["p"])) or Parts.pane(part_at(c + Vector3i(0, 0, 1))) or Parts.pane(part_at(c + Vector3i(0, 0, -1))):
		_dirty_rows[Vector2i(c.y, c.z + 1)] = true      # wall panels reach toward their neighbours
		_dirty_rows[Vector2i(c.y, c.z - 1)] = true
	_update_prop(c)
	_refresh_line_props(c)

func count_parts(area := -1) -> int:
	if area < 0:
		return cells.size()
	var n := 0
	for c in cells:
		if area_of(c) == area:
			n += 1
	return n

func count_enemies() -> int:
	var n := 0
	for c in cells:
		if Parts.DEFS[cells[c]["p"]].get("enemy", false):
			n += 1
	return n

func clear_all() -> void:
	# twice: a part that sat in water leaves the water behind on the first pass
	for i in 2:
		for c in grid.keys():
			set_cell(c, null)
	if terrain != null:
		terrain.clear()

func _update_prop(c: Vector3i) -> void:
	if _props.has(c):
		_props[c].queue_free()
		_props.erase(c)
	var d = grid.get(c)
	if d == null:
		return
	var p: String = d["p"]
	if (Parts.solid(p) and not p in ["fcoin", "cannon"]) or p == "water":
		return
	if playing and not p in PLAY_PROPS:
		return
	var n := MeshLib.prop(p, String(d.get("c", "")))
	n.position = center(c)
	if p == "rail" or p == "tube":
		# these line up with the next piece of the same kind
		var src: Dictionary = grid if playing else cells
		var dirv := Vector3i.ZERO
		for nb in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
			if src.has(c + nb) and src[c + nb]["p"] == p:
				dirv = nb
				break
		if dirv.z != 0:
			n.rotation.y = PI / 2
		elif dirv.y != 0:
			n.rotation.z = PI / 2
		elif dirv == Vector3i.ZERO:
			n.rotation.y = -d.get("r", 0) * PI / 2
	elif p != "lift":
		n.rotation.y = -d.get("r", 0) * PI / 2
	if Parts.DEFS[p].get("enemy", false):
		var form := String(d.get("c", "normal"))
		if form.ends_with("winged"):
			for sx in [-1.0, 1.0]:
				n.add_child(MeshLib._mi(MeshLib.plate([PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0.34), Vector2(0.42, 0.02), Vector2(0.2, -0.12)])], 0.03), MeshLib._mat(Color(1, 1, 1), 0.5), Vector3(-0.1, 0.22, 0.2 * sx), Vector3(0, -PI / 2 * sx, 0)))
		if form.begins_with("big"):
			n.scale = Vector3.ONE * 1.8
			n.position.y += 0.4
	_props_root.add_child(n)
	_props[c] = n

func flush() -> void:
	if terrain != null and terrain.dirty:
		terrain.rebuild()
	if _dirty_vis:
		_dirty_vis = false
		_rebuild_visuals()
	if not _dirty_rows.is_empty():
		for k in _dirty_rows:
			_rebuild_row(k)
		_dirty_rows.clear()

const _NEIGH := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
var drawn_blocks := 0

## One pass over the stage: sorts blocks by the image they wear and skips blocks buried on all six sides.
func _rebuild_visuals() -> void:
	var lists := {}
	for v in VIS:
		lists[v] = []
	for c in grid:
		var d: Dictionary = grid[c]
		var p: String = d["p"]
		if not Parts.solid(p) or Parts.pane(p):
			continue
		var buried := true
		for nb: Vector3i in _NEIGH:
			if not Parts.opaque_cube(part_at(c + nb)):
				buried = false
				break
		if buried:
			continue
		if p == "toggle":
			lists["toggle_blue" if toggle_on else "toggle_red"].append(c)
			continue
		var v: String = MeshLib.ramp_kind(p, d) if Parts.wedge(p) else MeshLib.vis_kind(p, d, solid_at(c + Vector3i.UP))
		lists[v].append(c)
	_rebuild_water()
	_rebuild_walls()
	drawn_blocks = 0
	for v in VIS:
		var list: Array = lists[v]
		var mm: MultiMesh = _mm[v].multimesh
		mm.instance_count = list.size()
		drawn_blocks += list.size()
		for i in list.size():
			var c: Vector3i = list[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -grid[c].get("r", 0) * PI / 2), center(c)))

## All the water is drawn as one see-through skin: only the faces that touch air.
var _water_mi: MeshInstance3D
func _rebuild_water() -> void:
	if _water_mi == null:
		_water_mi = MeshInstance3D.new()
		add_child(_water_mi)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for c in grid:
		if not wet(c):
			continue
		var top := 0.5 if wet(c + Vector3i.UP) else 0.38
		var o := center(c)
		for nb: Vector3i in _NEIGH:
			var np := part_at(c + nb)
			if wet(c + nb) or Parts.opaque_cube(np):
				continue
			any = true
			var n := Vector3(nb)
			var u := Vector3(n.y, n.z, n.x)
			var v := n.cross(u)
			var quad := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var q: Vector3 = n * 0.5 + u * 0.5 * k[0] + v * 0.5 * k[1]
				q.y = minf(q.y, top)
				quad.append(o + q)
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for i in tri:
					st.set_normal(n)
					st.add_vertex(quad[i])
	if any:
		st.set_material(MeshLib.water_mat())
		_water_mi.mesh = st.commit()
	else:
		_water_mi.mesh = null

# ---------- wall panels: thin flat walls that join up with the panels and blocks beside them ----------
const WALL_T := 0.16
## The boxes [centre offset, size] that make up the panel in a cell: a post plus an arm toward each neighbour.
func wall_boxes(c: Vector3i) -> Array:
	var arms := []
	for nb in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if Parts.solid(part_at(c + nb)):
			arms.append(nb)
	var out := []
	if arms.is_empty():
		# standing alone: a full-width sheet, turned by its rotation
		var along_z: bool = int(grid[c].get("r", 0)) % 2 == 1
		out.append([Vector3.ZERO, Vector3(WALL_T, 1, 1) if along_z else Vector3(1, 1, WALL_T)])
		return out
	if arms.size() == 1:
		arms.append(-arms[0])          # the end of a wall still fills its cell
	for nb: Vector3i in arms:
		var d := Vector3(nb)
		var len := 0.5 + WALL_T * 0.5
		out.append([d * (0.5 - len * 0.5), Vector3(len if nb.x != 0 else WALL_T, 1, len if nb.z != 0 else WALL_T)])
	return out

var _wall_mi: MeshInstance3D
func _rebuild_walls() -> void:
	if _wall_mi == null:
		_wall_mi = MeshInstance3D.new()
		add_child(_wall_mi)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for c in grid:
		if not Parts.pane(grid[c]["p"]):
			continue
		any = true
		var col: Color = Parts.WALL_COL.get(String(grid[c].get("c", "grey")), Parts.WALL_COL["grey"])
		var o := center(c)
		var up_wall: bool = Parts.solid(part_at(c + Vector3i.UP))
		var dn_wall: bool = Parts.solid(part_at(c + Vector3i.DOWN))
		for bx in wall_boxes(c):
			var bc: Vector3 = o + bx[0]
			var h: Vector3 = bx[1] * 0.5
			for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
				if (n == Vector3.UP and up_wall) or (n == Vector3.DOWN and dn_wall):
					continue
				var u := Vector3(n.y, n.z, n.x)
				var v := n.cross(u)
				var quad := []
				for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					quad.append(bc + n * absf(n.dot(h)) + u * absf(u.dot(h)) * k[0] + v * absf(v.dot(h)) * k[1])
				st.set_color(col * (0.82 if n.y == 0.0 and n.x != 0.0 else 1.0))
				for tri in [[0, 1, 2], [0, 2, 3]]:
					for i in tri:
						st.set_normal(n)
						st.add_vertex(quad[i])
	if any:
		st.set_material(MeshLib.wall_mat())
		_wall_mi.mesh = st.commit()
	else:
		_wall_mi.mesh = null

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
		if Parts.pane(p):
			for bx in wall_boxes(c):
				var wcs := CollisionShape3D.new()
				var wsh := BoxShape3D.new()
				wsh.size = bx[1]
				wcs.shape = wsh
				wcs.position = center(c) + bx[0]
				body.add_child(wcs)
				count += 1
			x += 1
			continue
		if Parts.wedge(p):
			var cs := CollisionShape3D.new()
			var shp := ConvexPolygonShape3D.new()
			var rh := Parts.ramp(p, grid[c])
			shp.points = MeshLib.wedge_points(rh.x, rh.y)
			cs.shape = shp
			cs.transform = Transform3D(Basis(Vector3.UP, -grid[c].get("r", 0) * PI / 2), center(c))
			body.add_child(cs)
			count += 1
			x += 1
			continue
		var x0 := x
		while x < SIZE.x and Parts.solid(part_at(Vector3i(x, k.x, k.y))) and not Parts.wedge(part_at(Vector3i(x, k.x, k.y))) and not Parts.pane(part_at(Vector3i(x, k.x, k.y))):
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
	# cloud blocks: a thin top slab on its own layer, so the hero can jump up through it
	var clouds: StaticBody3D = null
	for cx in SIZE.x:
		if part_at(Vector3i(cx, k.x, k.y)) == "cloud":
			if clouds == null:
				clouds = StaticBody3D.new()
				clouds.collision_layer = 2
				clouds.collision_mask = 0
				body.add_child(clouds)
			if not _box_shape.has(-1):
				var cb := BoxShape3D.new()
				cb.size = Vector3(1, 0.3, 1)
				_box_shape[-1] = cb
			var ccs := CollisionShape3D.new()
			ccs.shape = _box_shape[-1]
			ccs.position = Vector3(cx + 0.5, k.x + 0.85, k.y + 0.5)
			clouds.add_child(ccs)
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

## Height of the first solid top at or below a point (for shadows and enemies). Sculpted ground counts too.
func floor_below(p: Vector3) -> float:
	var f := _block_floor(p)
	var th: float = terrain.height_at(p.x, p.z) if terrain != null else -100.0
	return th if (th > f and th <= p.y + 0.6) else f

func _block_floor(p: Vector3) -> float:
	var c := cell_of(p)
	c.y = mini(c.y, SIZE.y - 1)
	while c.y >= 0:
		var part := part_at(c)
		if part == "cloud" and p.y >= c.y + 0.9:
			return c.y + 1.0
		if Parts.solid(part):
			if Parts.wedge(part):
				var r: int = grid[c].get("r", 0)
				var rh := Parts.ramp(part, grid[c])
				var f := p.x - c.x
				if r == 1: f = p.z - c.z
				elif r == 2: f = 1.0 - (p.x - c.x)
				elif r == 3: f = 1.0 - (p.z - c.z)
				return c.y + lerpf(rh.x, rh.y, clampf(f, 0.0, 1.0))
			return c.y + 1.0
		c.y -= 1
	return -100.0

# ---------- play ----------

## True when a body standing at pos (feet) with this height is inside a cloud block's slab.
func cloud_overlap(pos: Vector3, h: float) -> bool:
	for dx in [-0.3, 0.3]:
		for dz in [-0.3, 0.3]:
			for y in range(floori(pos.y), floori(pos.y + h) + 1):
				var c := Vector3i(floori(pos.x + dx), y, floori(pos.z + dz))
				if part_at(c) == "cloud" and pos.y + 0.02 < c.y + 1.0 and pos.y + h > c.y + 0.7:
					return true
	return false

## The chain of same-kind pieces starting at a cell (rails, tubes), in order.
func chain(start: Vector3i, kind: String) -> Array:
	var out := [start]
	var seen := {start: true}
	var cur := start
	while true:
		var nxt = null
		for nb in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
			var c2: Vector3i = cur + nb
			if not seen.has(c2) and part_at(c2) == kind:
				nxt = c2
				break
		if nxt == null:
			break
		seen[nxt] = true
		out.append(nxt)
		cur = nxt
	return out

func kind_neighbours(c: Vector3i, kind: String) -> int:
	var n := 0
	for nb in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
		if part_at(c + nb) == kind:
			n += 1
	return n

## Something to stand on: a solid block or the top of a cloud block.
func walkable(c: Vector3i) -> bool:
	var p := part_at(c)
	return Parts.solid(p) or p == "cloud"

## On/off switch: red and blue switch blocks trade places.
func flip() -> void:
	if Engine.get_physics_frames() - _flip_frame < 15:
		return
	_flip_frame = Engine.get_physics_frames()
	toggle_on = not toggle_on
	for c in grid.keys():
		var d: Dictionary = grid[c]
		if d["p"] == "tblock" or (d["p"] == "tghost" and d.get("c", "red") in ["red", "blue"]):
			var solid_now: bool = (d.get("c", "red") == "blue") == toggle_on
			var want := "tblock" if solid_now else "tghost"
			if d["p"] != want:
				set_cell(c, {"p": want, "r": 0, "c": d.get("c", "red")})
	_dirty_vis = true
	toggled.emit()

## Blink blocks: the first and second sets trade places.
func blink() -> void:
	blink_on = not blink_on
	for c in grid.keys():
		var d: Dictionary = grid[c]
		if d["p"] == "blink" or (d["p"] == "tghost" and d.get("c", "") in ["first", "second"]):
			var solid_now: bool = (d.get("c", "first") == "second") == blink_on
			var want := "blink" if solid_now else "tghost"
			if d["p"] != want:
				set_cell(c, {"p": want, "r": 0, "c": d.get("c", "first")})
	toggled.emit()

## A hidden block appears when hit from below, and gives a coin.
func reveal_hidden(c: Vector3i) -> void:
	set_cell(c, {"p": "box", "r": 0, "c": "coin", "used": true})
	fx.emit("bump", center(c))
	box_item.emit("coin", c)

func begin_play() -> void:
	playing = true
	toggle_on = false
	_flip_frame = -100
	grid = cells.duplicate(true)
	for c in grid.keys():
		if grid[c]["p"] == "tblock" and grid[c].get("c", "red") == "blue":
			grid[c] = {"p": "tghost", "r": 0, "c": "blue"}
		elif grid[c]["p"] == "blink" and grid[c].get("c", "first") == "second":
			grid[c] = {"p": "tghost", "r": 0, "c": "second"}
	blink_on = false
	_refresh_all()

func end_play() -> void:
	playing = false
	toggle_on = false
	grid = cells
	_refresh_all()

func _refresh_all() -> void:
	for c in _props.keys():
		_props[c].queue_free()
	_props.clear()
	for k in _rows.keys():
		_rows[k].free()
	_rows.clear()
	_dirty_vis = true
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
	elif p == "powblock":
		use_power(c)
	elif p == "toggle":
		flip()
	else:
		fx.emit("bump", center(c))

func use_power(c: Vector3i) -> void:
	set_cell(c, null)
	fx.emit("power", center(c))
	power.emit(c)

## Opens a key door: every touching door block of the same suit goes with it.
func open_door(c: Vector3i) -> int:
	var suit: String = grid[c].get("c", "heart")
	var todo := [c]
	var n := 0
	while not todo.is_empty():
		var k: Vector3i = todo.pop_back()
		var d = grid.get(k)
		if d == null or d["p"] != "door" or d.get("c", "heart") != suit:
			continue
		set_cell(k, null)
		fx.emit("door", center(k))
		n += 1
		for nb: Vector3i in _NEIGH:
			todo.append(k + nb)
	return n

func open_box(c: Vector3i) -> void:
	var d: Dictionary = grid[c]
	if d.get("used", false):
		fx.emit("bump", center(c))
		return
	d["used"] = true
	_dirty_vis = true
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
	elif p == "powblock":
		use_power(c)
	elif p == "toggle":
		flip()
	return false

func melt(c: Vector3i) -> bool:
	var p := part_at(c)
	if p == "toggle":
		flip()
		return true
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
		var e := [c.x, c.y, c.z, d["p"], d.get("r", 0), d.get("c", "")]
		if d.get("w", false):
			e.append(1)
		list.append(e)
	var out := {"v": 2, "name": "Stage", "cells": list, "rules": rules}
	if not terrain.is_flat():
		out["terrain"] = terrain.to_data()
	return out

func _in_any_world(c: Vector3i) -> bool:
	if c.x < 0 or c.x >= SIZE.x or c.y < 0 or c.y >= SIZE.y:
		return false
	return (c.z >= 0 and c.z < SIZE.z) or (c.z >= UNDER_Z and c.z < UNDER_Z + SIZE.z)

func from_data(data: Dictionary) -> void:
	clear_all()
	rules = {"time": 0, "need": "goal", "theme": "meadow"}
	var rd = data.get("rules")
	if typeof(rd) == TYPE_DICTIONARY:
		if Parts.THEME_LIST.has(String(rd.get("theme", "meadow"))):
			rules["theme"] = String(rd.get("theme", "meadow"))
		if Parts.THEME_LIST.has(String(rd.get("theme2", ""))):
			rules["theme2"] = String(rd["theme2"])
		rules["time"] = clampi(int(rd.get("time", 0)), 0, 999)
		if Parts.NEEDS.has(String(rd.get("need", "goal"))):
			rules["need"] = String(rd.get("need", "goal"))
		if Parts.HEROES.has(String(rd.get("hero", ""))):
			rules["hero"] = String(rd["hero"])
		if ["bright", "dream", "robot", "off"].has(String(rd.get("music", ""))):
			rules["music"] = String(rd["music"])
	var per := [0, 0]
	var cl = data.get("cells", [])
	if typeof(cl) != TYPE_ARRAY:
		cl = []
	for e in cl:
		if typeof(e) != TYPE_ARRAY or e.size() < 6:
			continue
		var c := Vector3i(int(e[0]), int(e[1]), int(e[2]))
		var d := {"p": String(e[3]), "r": int(e[4]) & 3}
		if String(e[5]) != "":
			d["c"] = String(e[5]).left(24)
		if e.size() > 6 and int(e[6]) == 1:
			d["w"] = true
		if not Parts.DEFS.has(d["p"]) or not _in_any_world(c):
			continue
		var a := 1 if c.z >= UNDER_Z else 0
		if per[a] >= Parts.LIMIT_TOTAL:
			continue
		per[a] += 1
		set_cell(c, d)
	terrain.from_data(data.get("terrain"))
	flush()

## A stage as a short text code that can be sent to a friend (no server needed).
const CODE_HEAD := "TTS1."
func to_code() -> String:
	var raw := JSON.stringify(to_data()).to_utf8_buffer()
	var z := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return CODE_HEAD + Marshalls.raw_to_base64(z).replace("+", "-").replace("/", "_").replace("=", "")

func from_code(code: String) -> bool:
	code = code.strip_edges()
	var at := code.find(CODE_HEAD)
	if at < 0:
		return false
	var b := code.substr(at + CODE_HEAD.length())
	var clean := ""
	for ch in b:
		if (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "-" or ch == "_":
			clean += ch
		else:
			break
	if clean.length() < 8 or clean.length() > 400000:
		return false
	clean = clean.replace("-", "+").replace("_", "/")
	while clean.length() % 4 != 0:
		clean += "="
	var z := Marshalls.base64_to_raw(clean)
	if z.is_empty():
		return false
	var raw := z.decompress_dynamic(4000000, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return false
	var parsed = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("cells")) != TYPE_ARRAY:
		return false
	from_data(parsed)
	return true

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
