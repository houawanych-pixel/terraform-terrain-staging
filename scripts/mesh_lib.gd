extends RefCounted
## Builds every shape in code: rounded blocks, wedges and lathe-turned props.

const TEX := 64
static var _cache := {}
static var _noise: FastNoiseLite

# ---------------------------------------------------------------- cheap blocks
# Every block is a plain 12-triangle cube wearing a small flat image, baked once at start.

const THEMES := {
	"meadow": {"name": "Meadow", "top": Color(0.19, 0.42, 0.13), "col": Color(0.46, 0.31, 0.19), "sky": Color(0.2, 0.42, 0.8), "hor": Color(0.8, 0.86, 0.92), "sea": Color(0.13, 0.42, 0.66), "sun": 1.15, "amb": 0.55},
	"desert": {"name": "Desert", "top": Color(0.52, 0.42, 0.22), "col": Color(0.5, 0.34, 0.2), "sky": Color(0.22, 0.48, 0.85), "hor": Color(0.96, 0.88, 0.7), "sea": Color(0.7, 0.55, 0.3), "sun": 1.3, "amb": 0.6},
	"snow": {"name": "Snow", "top": Color(0.62, 0.66, 0.72), "col": Color(0.36, 0.4, 0.5), "sky": Color(0.42, 0.58, 0.8), "hor": Color(0.9, 0.93, 0.97), "sea": Color(0.5, 0.66, 0.8), "sun": 1.0, "amb": 0.65},
	"night": {"name": "Night", "top": Color(0.1, 0.25, 0.2), "col": Color(0.25, 0.2, 0.25), "sky": Color(0.02, 0.03, 0.1), "hor": Color(0.1, 0.12, 0.28), "sea": Color(0.03, 0.08, 0.18), "sun": 0.5, "amb": 0.4},
	"lava": {"name": "Lava", "top": Color(0.2, 0.18, 0.18), "col": Color(0.2, 0.12, 0.1), "sky": Color(0.12, 0.03, 0.03), "hor": Color(0.55, 0.2, 0.08), "sea": Color(1.0, 0.38, 0.05), "sun": 0.85, "amb": 0.5},
}
static var theme := "meadow"

## Switches the ground images to a theme. The same materials are kept, so every block changes at once.
static func set_theme(t: String) -> void:
	if not THEMES.has(t) or t == theme:
		return
	theme = t
	for kind in ["ground", "dirt"]:
		for face in 3:
			_cache.erase("tex_%s_%d" % [kind, face])
	for kind in ["ground", "dirt"]:
		for face in 3:
			var mk := "mat_%s_%d" % [kind, face]
			if _cache.has(mk):
				_cache[mk].albedo_texture = block_tex(kind, face)

static func _n(u: float, v: float, f: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7
		_noise.frequency = 1.0
	return _noise.get_noise_2d(u * f, v * f) * 0.5 + 0.5

static func suit_polys(s: String) -> Array:
	var out := []
	var heart := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		heart.append(Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)) / 17.0 * 0.42 + Vector2(0, 0.06))
	match s:
		"heart":
			out.append(heart)
		"diamond":
			out.append(PackedVector2Array([Vector2(0, 0.46), Vector2(0.33, 0), Vector2(0, -0.46), Vector2(-0.33, 0)]))
		"spade":
			var sp := PackedVector2Array()
			for q in heart:
				sp.append(Vector2(q.x, -q.y + 0.1))
			out.append(sp)
			out.append(PackedVector2Array([Vector2(-0.17, -0.46), Vector2(0.17, -0.46), Vector2(0, -0.05)]))
		"club":
			for c in [Vector2(0, 0.22), Vector2(-0.22, -0.06), Vector2(0.22, -0.06)]:
				var circ := PackedVector2Array()
				for i in 14:
					circ.append(c + Vector2(cos(TAU * i / 14.0), sin(TAU * i / 14.0)) * 0.2)
				out.append(circ)
			out.append(PackedVector2Array([Vector2(-0.17, -0.46), Vector2(0.17, -0.46), Vector2(0, 0.05)]))
	return out

static func _in_polys(polys: Array, p: Vector2) -> bool:
	for poly in polys:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false

## One pixel of a block face. face: 0 top, 1 side, 2 bottom. u, v in 0..1 (v runs down).
static func _px(kind: String, face: int, u: float, v: float, polys: Array) -> Color:
	var n := _n(u, v, 6.0) * 0.6 + _n(u + 3.0, v, 19.0) * 0.4
	var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
	var c := Color(0.5, 0.5, 0.5)
	if kind == "ground" or kind == "dirt":
		var d: Dictionary = THEMES[theme]
		var dirt: Color = d["col"] * (0.78 + 0.4 * n)
		if _n(u, v, 11.0) > 0.72:
			dirt = dirt * 0.78
		var grass: Color = d["top"] * (0.82 + 0.34 * n)
		if kind == "dirt" or face == 2:
			c = dirt
		elif face == 0:
			c = grass
		else:
			c = grass * 0.94 if v < 0.2 + 0.06 * sin(u * 25.0) + 0.07 * _n(u, 0.0, 9.0) else dirt
	elif kind == "stone":
		c = Parts.DEFS["stone"]["col"] * (0.84 + 0.22 * n)
		c = c * lerpf(0.62, 1.0, smoothstep(0.0, 0.07, edge))
		if absf(edge - 0.17) < 0.018:
			c = c * 0.78
	elif kind == "brick":
		var vv := v * 3.0
		var row := floorf(vv)
		var uu := u * 2.0 + 0.5 * fmod(row, 2.0)
		var fx := fposmod(uu, 1.0)
		var fy := fposmod(vv, 1.0)
		var m := minf(minf(fx, 1.0 - fx) * 0.5, minf(fy, 1.0 - fy) * 0.33)
		var tone := 0.82 + 0.26 * _n(floorf(uu) * 7.3, row * 3.1, 1.0)
		c = Color(0.80, 0.74, 0.64) if m < 0.035 else Parts.DEFS["brick"]["col"] * tone * (0.9 + 0.2 * n)
	elif kind == "box" or kind == "box_used":
		var used := kind == "box_used"
		c = (Color(0.36, 0.33, 0.32) if used else Parts.DEFS["box"]["col"]) * (0.9 + 0.15 * n)
		c = c * lerpf(0.55, 1.0, smoothstep(0.0, 0.08, edge))
		var dd := absf(u - 0.5) + absf(v - 0.5)
		if absf(dd - 0.27) < 0.045 or dd < 0.09:
			c = Color(0.5, 0.5, 0.5) if used else Color(1.0, 0.82, 0.25)
	elif kind == "ice":
		c = Parts.DEFS["ice"]["col"]
		if sin((u + v) * 9.0 + n * 2.0) > 0.86:
			c = c.lightened(0.3)
		c = c.lerp(Color(0.92, 0.97, 1.0), 1.0 - smoothstep(0.0, 0.07, edge))
		c.a = 0.68
	elif kind == "powblock":
		c = Parts.DEFS["powblock"]["col"] * (0.9 + 0.15 * n)
		c = c * lerpf(0.5, 1.0, smoothstep(0.0, 0.08, edge))
		var q := Vector2(u - 0.5, v - 0.5)
		var ang := atan2(q.y, q.x)
		var burst := 0.2 + 0.12 * absf(cos(ang * 4.0))
		if q.length() < burst:
			c = Color(1.0, 0.86, 0.2) if q.length() > 0.09 else Color(1, 1, 1)
	elif kind == "cannon":
		c = Parts.DEFS["cannon"]["col"] * (0.9 + 0.2 * n)
		c = c * lerpf(0.55, 1.0, smoothstep(0.0, 0.08, edge))
		var rr := Vector2(u - 0.5, v - 0.5).length()
		if absf(rr - 0.3) < 0.035:
			c = Color(0.85, 0.3, 0.2)
		elif rr < 0.2:
			c = Color(0.03, 0.03, 0.04)
	elif kind.begins_with("toggle_") or kind.begins_with("tblock_"):
		var tc: Color = Parts.TOGGLE_COL[kind.get_slice("_", 1)]
		c = tc * (0.9 + 0.15 * n)
		c = c * lerpf(0.5, 1.0, smoothstep(0.0, 0.08, edge))
		var tr := Vector2(u - 0.5, v - 0.5).length()
		if kind.begins_with("toggle_"):
			if absf(tr - 0.3) < 0.05 or tr < 0.12:
				c = Color(1, 1, 1)
		elif absf(edge - 0.16) < 0.03:
			c = tc.lightened(0.45)
	elif kind == "falling":
		c = Parts.DEFS["falling"]["col"] * (0.9 + 0.15 * n)
		c = c * lerpf(0.55, 1.0, smoothstep(0.0, 0.08, edge))
		# three dots, like a block holding its breath
		for dx in [0.28, 0.5, 0.72]:
			if Vector2(u - dx, v - 0.5).length() < 0.075:
				c = Color(0.45, 0.25, 0.08)
		if absf(edge - 0.15) < 0.02:
			c = Color(1.0, 0.9, 0.6)
	elif kind == "spikes":
		c = Parts.DEFS["spikes"]["col"] * (0.85 + 0.2 * n)
		var su := fposmod(u * 3.0, 1.0)
		var sv := fposmod(v * 3.0, 1.0)
		if sv > absf(su - 0.5) * 2.0 + 0.12:
			c = Color(0.92, 0.94, 0.98) * (0.75 + 0.25 * (1.0 - absf(su - 0.5) * 2.0))
	elif kind == "bouncer":
		c = Parts.DEFS["bouncer"]["col"] * (0.9 + 0.15 * n)
		c = c * lerpf(0.55, 1.0, smoothstep(0.0, 0.08, edge))
		var br := Vector2(u - 0.5, v - 0.5).length()
		if fposmod(br * 7.0, 1.0) < 0.3 and br < 0.4:
			c = Color(1, 1, 1)
	elif kind == "conveyor":
		c = Parts.DEFS["conveyor"]["col"] * (0.9 + 0.2 * n)
		var ev := minf(v, 1.0 - v)
		c = c * lerpf(0.6, 1.0, smoothstep(0.0, 0.08, ev))
		var cu := fposmod(u * 2.0 + absf(v - 0.5) * 1.1, 1.0)     # arrows point to +X and repeat, so the belt can scroll
		if cu > 0.7 and ev > 0.12:
			c = Color(1.0, 0.8, 0.2)
	elif kind == "burner":
		c = Parts.DEFS["burner"]["col"] * (0.9 + 0.2 * n)
		c = c * lerpf(0.55, 1.0, smoothstep(0.0, 0.08, edge))
		var rr2 := Vector2(u - 0.5, v - 0.5).length()
		if rr2 < 0.14:
			c = Color(1.0, 0.6, 0.1)
		elif rr2 < 0.24:
			c = Color(0.08, 0.06, 0.06)
	elif kind.begins_with("door_"):
		var col: Color = Parts.SUIT_COL[kind.substr(5)]
		c = col.darkened(0.25) * (0.92 + 0.12 * n)
		c = c * lerpf(0.45, 1.0, smoothstep(0.0, 0.07, edge))
		if absf(edge - 0.13) < 0.02:
			c = col.lightened(0.35)
		if _in_polys(polys, Vector2(u - 0.5, 0.5 - v) * 1.45):
			c = Color(1, 1, 1)
	if kind != "ice":
		c.a = 1.0
	return c

static func block_tex(kind: String, face: int) -> ImageTexture:
	var key := "tex_%s_%d" % [kind, face]
	if _cache.has(key):
		return _cache[key]
	var same := kind != "ground"      # only ground looks different on top, side and bottom
	if same and face != 0:
		_cache[key] = block_tex(kind, 0)
		return _cache[key]
	var polys := suit_polys(kind.substr(5)) if kind.begins_with("door_") else []
	var img := Image.create(TEX, TEX, true, Image.FORMAT_RGBA8)
	for y in TEX:
		for x in TEX:
			img.set_pixel(x, y, _px(kind, face, (x + 0.5) / TEX, (y + 0.5) / TEX, polys))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static var _water_mat: StandardMaterial3D
static func water_mat() -> StandardMaterial3D:
	if _water_mat == null:
		_water_mat = StandardMaterial3D.new()
		_water_mat.albedo_color = Color(0.1, 0.42, 0.95, 0.62)
		_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_water_mat.roughness = 0.35
		_water_mat.metallic_specular = 0.3
	return _water_mat

static func block_mat(kind: String, face: int) -> StandardMaterial3D:
	var key := "mat_%s_%d" % [kind, face]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = block_tex(kind, face)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if kind == "ice":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.2
		m.metallic_specular = 0.5
	_cache[key] = m
	return m

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var out := (na + nb + nc)
	if (b - a).cross(c - a).dot(out) > 0.0:
		st.set_normal(na); st.set_uv(ua); st.add_vertex(a)
		st.set_normal(nc); st.set_uv(uc); st.add_vertex(c)
		st.set_normal(nb); st.set_uv(ub); st.add_vertex(b)
	else:
		st.set_normal(na); st.set_uv(ua); st.add_vertex(a)
		st.set_normal(nb); st.set_uv(ub); st.add_vertex(b)
		st.set_normal(nc); st.set_uv(uc); st.add_vertex(c)

static func _flat(st: SurfaceTool, pts: Array, n: Vector3, uvs: Array = []) -> void:
	for i in range(1, pts.size() - 1):
		if uvs.is_empty():
			_tri(st, pts[0], pts[i], pts[i + 1], n, n, n)
		else:
			_tri(st, pts[0], pts[i], pts[i + 1], n, n, n, uvs[0], uvs[i], uvs[i + 1])

static func _side_uv(p: Vector3, n: Vector3) -> Vector2:
	var u := p.z if absf(n.x) > 0.5 else p.x
	return Vector2(u + 0.5, 0.5 - p.y)

## Plain cube (or wedge) with three surfaces: top, sides, bottom, each with its flat image.
static func block_mesh(kind: String, is_wedge := false, y0 := 0.0, y1 := 1.0) -> ArrayMesh:
	var key := "mesh_%s_%s_%s_%s" % [kind, is_wedge, y0, y1]
	if _cache.has(key):
		return _cache[key]
	var mesh := ArrayMesh.new()
	var h := 0.5
	for face in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if not is_wedge:
			if face == 0:
				_flat(st, [Vector3(-h, h, -h), Vector3(h, h, -h), Vector3(h, h, h), Vector3(-h, h, h)], Vector3.UP,
					[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			elif face == 2:
				_flat(st, [Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, -h, h), Vector3(-h, -h, h)], Vector3.DOWN,
					[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			else:
				for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
					var t := Vector3.UP.cross(n)
					var ps := [n * h - t * h + Vector3.UP * h, n * h + t * h + Vector3.UP * h, n * h + t * h - Vector3.UP * h, n * h - t * h - Vector3.UP * h]
					_flat(st, ps, n, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		else:
			# a ramp that is y0 high at its low end (-X) and y1 high at its high end (+X)
			var a := Vector3(-h, -h, -h); var b := Vector3(h, -h, -h); var c := Vector3(h, y1 - h, -h); var d := Vector3(-h, y0 - h, -h)
			var a2 := Vector3(-h, -h, h); var b2 := Vector3(h, -h, h); var c2 := Vector3(h, y1 - h, h); var d2 := Vector3(-h, y0 - h, h)
			if face == 0:
				_flat(st, [d, d2, c2, c], Vector3(y0 - y1, 1, 0).normalized(), [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
			elif face == 2:
				_flat(st, [a, b, b2, a2], Vector3.DOWN, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			else:
				_flat(st, [b, c, c2, b2], Vector3.RIGHT, [_side_uv(b, Vector3.RIGHT), _side_uv(c, Vector3.RIGHT), _side_uv(c2, Vector3.RIGHT), _side_uv(b2, Vector3.RIGHT)])
				if y0 > 0.0:
					_flat(st, [a2, d2, d, a], Vector3.LEFT, [_side_uv(a2, Vector3.LEFT), _side_uv(d2, Vector3.LEFT), _side_uv(d, Vector3.LEFT), _side_uv(a, Vector3.LEFT)])
					_flat(st, [a, b, c, d], Vector3.FORWARD, [_side_uv(a, Vector3.FORWARD), _side_uv(b, Vector3.FORWARD), _side_uv(c, Vector3.FORWARD), _side_uv(d, Vector3.FORWARD)])
					_flat(st, [a2, b2, c2, d2], Vector3.BACK, [_side_uv(a2, Vector3.BACK), _side_uv(b2, Vector3.BACK), _side_uv(c2, Vector3.BACK), _side_uv(d2, Vector3.BACK)])
				else:
					_flat(st, [a, b, c], Vector3.FORWARD, [_side_uv(a, Vector3.FORWARD), _side_uv(b, Vector3.FORWARD), _side_uv(c, Vector3.FORWARD)])
					_flat(st, [a2, b2, c2], Vector3.BACK, [_side_uv(a2, Vector3.BACK), _side_uv(b2, Vector3.BACK), _side_uv(c2, Vector3.BACK)])
		st.commit(mesh)
		# ramp sides are plain dirt so the grass fringe does not run along the slanted edge
		var mk := "dirt" if (is_wedge and face == 1) else kind
		mesh.surface_set_material(face, block_mat(mk, face))
	_cache[key] = mesh
	return mesh

static func wedge_points(y0 := 0.0, y1 := 1.0) -> PackedVector3Array:
	var pts := PackedVector3Array([Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, y1 - 0.5, -0.5),
		Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, y1 - 0.5, 0.5)])
	if y0 > 0.0:
		pts.append(Vector3(-0.5, y0 - 0.5, -0.5))
		pts.append(Vector3(-0.5, y0 - 0.5, 0.5))
	return pts

## Which shared model a ramp piece uses.
static func ramp_kind(part: String, data: Dictionary) -> String:
	if part == "gslope":
		return "gslope_hi" if data.get("c", "") == "hi" else "gslope_lo"
	return "slope"

## Which image set a placed part wears.
static func vis_kind(part: String, data: Dictionary = {}, covered := false) -> String:
	match part:
		"ground":
			return "dirt" if covered else "ground"
		"slope", "gslope":
			return "ground"
		"box":
			return "box_used" if data.get("used", false) else "box"
		"fcoin":
			return "ice"
		"door":
			return "door_" + String(data.get("c", "heart"))
		"toggle":
			return "toggle_red"
		"tblock":
			return "tblock_" + String(data.get("c", "red"))
		"blink":
			return "tblock_" + String(data.get("c", "first"))
	return part

## Flat shape cut from an outline and given a little thickness (keys, rift stars).
static func plate(polys: Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := thick * 0.5
	for poly: PackedVector2Array in polys:
		var tris := Geometry2D.triangulate_polygon(poly)
		for i in range(0, tris.size(), 3):
			var p0 := poly[tris[i]]; var p1 := poly[tris[i + 1]]; var p2 := poly[tris[i + 2]]
			_tri(st, Vector3(p0.x, p0.y, z), Vector3(p1.x, p1.y, z), Vector3(p2.x, p2.y, z), Vector3.BACK, Vector3.BACK, Vector3.BACK)
			_tri(st, Vector3(p0.x, p0.y, -z), Vector3(p1.x, p1.y, -z), Vector3(p2.x, p2.y, -z), Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
		var centre := Vector2.ZERO
		for q in poly:
			centre += q
		centre /= poly.size()
		for i in poly.size():
			var q0 := poly[i]; var q1 := poly[(i + 1) % poly.size()]
			var nn := Vector3((q0 + q1).x * 0.5 - centre.x, (q0 + q1).y * 0.5 - centre.y, 0).normalized()
			_flat(st, [Vector3(q0.x, q0.y, z), Vector3(q1.x, q1.y, z), Vector3(q1.x, q1.y, -z), Vector3(q0.x, q0.y, -z)], nn)
	return st.commit()

## Turns a 2D outline (radius, height) around the Y axis.
static func lathe(profile: Array, segs: int, smooth := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_n := []
	for i in profile.size() - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		seg_n.append(Vector2(d.y, -d.x).normalized())
	var vert_n := []
	for i in profile.size():
		var acc := Vector2.ZERO
		if i > 0:
			acc += seg_n[i - 1]
		if i < seg_n.size():
			acc += seg_n[i]
		vert_n.append(acc.normalized())
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		for i in profile.size() - 1:
			var p0: Vector2 = profile[i]
			var p1: Vector2 = profile[i + 1]
			var n0: Vector2 = vert_n[i] if smooth else seg_n[i]
			var n1: Vector2 = vert_n[i + 1] if smooth else seg_n[i]
			var am := (a0 + a1) * 0.5
			var v00 := _rev(p0, a0); var v01 := _rev(p0, a1)
			var v10 := _rev(p1, a0); var v11 := _rev(p1, a1)
			var m00 := _rev(n0, a0 if smooth else am); var m01 := _rev(n0, a1 if smooth else am)
			var m10 := _rev(n1, a0 if smooth else am); var m11 := _rev(n1, a1 if smooth else am)
			if p0.x > 0.0001:
				_tri(st, v00, v01, v11, m00, m01, m11)
			if p1.x > 0.0001:
				_tri(st, v00, v11, v10, m00, m11, m10)
	return st.commit()

static func _rev(p: Vector2, a: float) -> Vector3:
	return Vector3(p.x * cos(a), p.y, p.x * sin(a))

const BOSS_LOOK := {
	"stalker": {"model": "mecha", "scale": 1.0, "tint": Color(1, 1, 1)},
	"charger": {"model": "mecha_blue", "scale": 1.0, "tint": Color(1, 1, 1)},
	"jumper": {"model": "mecha_blue", "scale": 0.85, "tint": Color(0.55, 1.0, 0.6)},
	"gunner": {"model": "mecha", "scale": 0.9, "tint": Color(1.0, 0.8, 0.35)},
	"flyer": {"model": "mecha", "scale": 0.8, "tint": Color(0.55, 0.75, 1.0)},
}

## Paints every surface of a model with a colour wash (so one mech body can be five bosses).
static func _tint(n: Node, col: Color) -> void:
	if n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			var src: Material = n.get_active_material(i)
			if src is BaseMaterial3D:
				var key := "tint_%d_%s" % [src.get_instance_id(), col]
				if not _cache.has(key):
					var m2: BaseMaterial3D = src.duplicate()
					m2.albedo_color = col
					_cache[key] = m2
				n.set_surface_override_material(i, _cache[key])
	for c in n.get_children():
		_tint(c, col)

static func _mat(col: Color, rough := 0.6, emit := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	return mi

static func _ball(r: float, segs := 12) -> ArrayMesh:
	var key := "ball%d" % segs
	if not _cache.has(key):
		var prof := []
		for i in 9:
			var a := -PI / 2 + PI * i / 8.0
			prof.append(Vector2(cos(a), sin(a)))
		prof[0].x = 0.0
		prof[8].x = 0.0
		_cache[key] = lathe(prof, segs)
	return _cache[key]

static func coin_node() -> Node3D:
	if not _cache.has("coin"):
		_cache["coin"] = lathe([Vector2(0, -0.055), Vector2(0.27, -0.055), Vector2(0.33, -0.02), Vector2(0.33, 0.02),
			Vector2(0.27, 0.055), Vector2(0.2, 0.03), Vector2(0, 0.03)], 18)
		_cache["coin_m"] = _mat(Color(1.0, 0.78, 0.16), 0.3, 0.25, 0.7)
	var n := Node3D.new()
	n.add_child(_mi(_cache["coin"], _cache["coin_m"], Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	n.add_child(_mi(_cache["coin"], _cache["coin_m"], Vector3.ZERO, Vector3(-PI / 2, 0, 0)))
	return n

## Visual for any non-block part, centred on the cell centre.
static func prop(part: String, variant := "") -> Node3D:
	var n := Node3D.new()
	match part:
		"gear_sword":
			# a steel long sword along +Y from the hand
			n.add_child(_mi(lathe([Vector2(0.0, -0.12), Vector2(0.03, -0.11), Vector2(0.018, -0.09), Vector2(0.018, 0.03), Vector2(0.0, 0.035)], 8), _mat(Color(0.3, 0.2, 0.12), 0.7)))
			var guard := PackedVector2Array([Vector2(-0.11, 0.03), Vector2(0.11, 0.03), Vector2(0.13, 0.07), Vector2(0.03, 0.06), Vector2(-0.03, 0.06), Vector2(-0.13, 0.07)])
			n.add_child(_mi(plate([guard], 0.03), _mat(Color(0.85, 0.7, 0.25), 0.3, 0.0, 0.8), Vector3(0, 0, -0.015)))
			n.add_child(_mi(lathe([Vector2(0.0, 0.05), Vector2(0.034, 0.06), Vector2(0.03, 0.5), Vector2(0.0, 0.64)], 8), _mat(Color(0.82, 0.86, 0.92), 0.15, 0.15, 0.9), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.3)))
		"cape":
			# hangs from the shoulders behind the hero (hero faces +X): narrow at the top, wide and ragged at the hem
			var cp := PackedVector2Array([Vector2(-0.1, 0.0), Vector2(0.1, 0.0), Vector2(0.2, -0.28), Vector2(0.23, -0.52), Vector2(0.12, -0.47), Vector2(0.04, -0.55), Vector2(-0.05, -0.48), Vector2(-0.14, -0.55), Vector2(-0.23, -0.5), Vector2(-0.2, -0.28)])
			var cm := _mat(Color(1, 1, 1), 0.8)
			cm.cull_mode = BaseMaterial3D.CULL_DISABLED
			n.add_child(_mi(plate([cp], 0.012), cm, Vector3.ZERO, Vector3(0, PI / 2, 0)))
		"bat_form":
			# a little bat: round body, ears, two wings the hero script flaps
			var dark := _mat(Color(0.16, 0.1, 0.24), 0.7)
			n.add_child(_mi(_ball(1.0), dark, Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(0.2, 0.17, 0.17)))
			for sz in [-1.0, 1.0]:
				n.add_child(_mi(plate([PackedVector2Array([Vector2(0, 0), Vector2(0.07, 0.0), Vector2(0.04, 0.12)])], 0.02), dark, Vector3(0.08, 0.62, 0.07 * sz)))
				n.add_child(_mi(_ball(1.0), _mat(Color(1.0, 0.25, 0.25), 0.3, 1.5), Vector3(0.17, 0.54, 0.06 * sz), Vector3.ZERO, Vector3.ONE * 0.025))
				var wing := Node3D.new()
				wing.name = "WingL" if sz < 0 else "WingR"
				wing.position = Vector3(0, 0.52, 0.12 * sz)
				var wp := PackedVector2Array([Vector2(0, 0.05), Vector2(0.2, 0.16), Vector2(0.48, 0.1), Vector2(0.4, -0.02), Vector2(0.3, 0.02), Vector2(0.22, -0.06), Vector2(0.12, 0.0), Vector2(0.0, -0.07)])
				wing.add_child(_mi(plate([wp], 0.012), dark, Vector3.ZERO, Vector3(0, -PI / 2 * sz, 0)))
				n.add_child(wing)
		"ball_form":
			# the hero curled into an armoured ball: orange shell with a glowing band
			n.add_child(_mi(_ball(1.0, 14), _mat(Color(1.0, 0.55, 0.12), 0.35, 0.0, 0.4), Vector3(0, 0.3, 0), Vector3.ZERO, Vector3.ONE * 0.3))
			n.add_child(_mi(lathe([Vector2(0.295, -0.035), Vector2(0.31, 0.0), Vector2(0.295, 0.035)], 14), _mat(Color(0.4, 1.0, 0.9), 0.2, 2.0), Vector3(0, 0.3, 0), Vector3(PI / 2, 0, 0)))
			n.add_child(_mi(lathe([Vector2(0.295, -0.035), Vector2(0.31, 0.0), Vector2(0.295, 0.035)], 14), _mat(Color(0.75, 0.2, 0.1), 0.4), Vector3(0, 0.3, 0)))
		"bomb":
			n.add_child(_mi(_ball(1.0), _mat(Color(0.5, 1.0, 0.95), 0.2, 2.5), Vector3(0, 0.15, 0), Vector3.ZERO, Vector3.ONE * 0.13))
			n.add_child(_mi(lathe([Vector2(0.15, -0.02), Vector2(0.17, 0.0), Vector2(0.15, 0.02)], 10), _mat(Color(1.0, 0.6, 0.15), 0.4), Vector3(0, 0.15, 0)))
		"gear_blaster":
			# an arm cannon, built along +Y from the elbow: fat sleeve, ribbed muzzle, glowing core
			var shell := _mat(Color(0.2, 0.45, 0.95), 0.35, 0.0, 0.4)
			n.add_child(_mi(lathe([Vector2(0.0, -0.02), Vector2(0.075, 0.0), Vector2(0.095, 0.06), Vector2(0.1, 0.2), Vector2(0.085, 0.27), Vector2(0.1, 0.29), Vector2(0.1, 0.34), Vector2(0.07, 0.36), Vector2(0.0, 0.36)], 12), shell))
			n.add_child(_mi(lathe([Vector2(0.0, 0.33), Vector2(0.055, 0.34), Vector2(0.055, 0.375), Vector2(0.0, 0.38)], 10), _mat(Color(0.5, 1.0, 1.0), 0.2, 2.5)))
			n.add_child(_mi(lathe([Vector2(0.101, 0.1), Vector2(0.108, 0.12), Vector2(0.101, 0.14)], 12), _mat(Color(0.95, 0.85, 0.2), 0.3, 0.6)))
		"gear_saber":
			# an energy sword along +Y from the hand: grip, guard, long glowing blade
			n.add_child(_mi(lathe([Vector2(0.0, -0.1), Vector2(0.022, -0.09), Vector2(0.02, 0.03), Vector2(0.045, 0.04), Vector2(0.045, 0.06), Vector2(0.0, 0.065)], 8), _mat(Color(0.25, 0.27, 0.33), 0.3, 0.0, 0.7)))
			var glow := _mat(Color(0.3, 0.95, 0.5), 0.3, 1.1)
			n.add_child(_mi(lathe([Vector2(0.0, 0.06), Vector2(0.024, 0.065), Vector2(0.028, 0.2), Vector2(0.024, 0.5), Vector2(0.0, 0.6)], 8), glow))
		"slash_arc":
			# the sweep of a sword stroke: a thin glowing crescent lying flat, opening toward +X
			var pts := PackedVector2Array()
			for i in 13:
				var a := -1.1 + 2.2 * i / 12.0
				pts.append(Vector2(cos(a), sin(a)) * 0.85)
			for i in 13:
				var a2 := 1.1 - 2.2 * i / 12.0
				pts.append(Vector2(cos(a2) * 0.7 + 0.06, sin(a2) * 0.8))
			var am := _mat(Color(0.5, 1.0, 0.7, 0.5), 0.3, 0.8)
			am.cull_mode = BaseMaterial3D.CULL_DISABLED
			n.add_child(_mi(plate([pts], 0.015), am, Vector3.ZERO, Vector3(-PI / 2, 0, 0)))
		"puff_hero":
			# an original round hero: mint body, leaf tuft, orange feet. Faces +X. Parts are named so the hero script can move them.
			var body := Node3D.new()
			body.name = "Body"
			n.add_child(body)
			var skin := _mat(Color(0.42, 0.88, 0.72), 0.55)
			var prof := [Vector2(0, 0.04), Vector2(0.24, 0.07), Vector2(0.41, 0.2), Vector2(0.49, 0.42), Vector2(0.47, 0.66), Vector2(0.36, 0.86), Vector2(0.17, 0.97), Vector2(0, 1.0)]
			body.add_child(_mi(lathe(prof, 16), skin))
			body.add_child(_mi(_ball(1.0), _mat(Color(0.96, 0.95, 0.82), 0.6), Vector3(0.3, 0.36, 0), Vector3.ZERO, Vector3(0.22, 0.26, 0.3)))
			for sz in [-0.15, 0.15]:
				body.add_child(_mi(_ball(1.0), _mat(Color(1, 1, 1), 0.3), Vector3(0.4, 0.62, sz), Vector3.ZERO, Vector3(0.09, 0.11, 0.09)))
				body.add_child(_mi(_ball(1.0), _mat(Color(0.08, 0.1, 0.16), 0.2), Vector3(0.46, 0.61, sz), Vector3.ZERO, Vector3(0.05, 0.07, 0.055)))
			var mouth := _mi(_ball(1.0), _mat(Color(0.25, 0.06, 0.1), 0.5), Vector3(0.43, 0.4, 0), Vector3.ZERO, Vector3(0.1, 0.13, 0.15))
			mouth.name = "Mouth"
			mouth.visible = false
			body.add_child(mouth)
			var leaf := PackedVector2Array([Vector2(0, 0), Vector2(0.1, 0.1), Vector2(0.12, 0.26), Vector2(0.0, 0.38), Vector2(-0.1, 0.24), Vector2(-0.07, 0.1)])
			body.add_child(_mi(plate([leaf], 0.03), _mat(Color(0.2, 0.62, 0.3), 0.6), Vector3(-0.04, 0.96, 0), Vector3(0, 0, 0.5)))
			body.add_child(_mi(plate([leaf], 0.03), _mat(Color(0.26, 0.7, 0.34), 0.6), Vector3(0.02, 0.97, 0), Vector3(0, 0, -0.35), Vector3.ONE * 0.75))
			for side in [["L", -1.0], ["R", 1.0]]:
				var foot := _mi(_ball(1.0), _mat(Color(0.98, 0.58, 0.18), 0.6), Vector3(0.06, 0.08, 0.2 * side[1]), Vector3.ZERO, Vector3(0.2, 0.1, 0.14))
				foot.name = "Foot" + side[0]
				n.add_child(foot)
				var arm := _mi(_ball(1.0), skin, Vector3(0.08, 0.46, 0.47 * side[1]), Vector3.ZERO, Vector3(0.13, 0.11, 0.11))
				arm.name = "Arm" + side[0]
				body.add_child(arm)
		"wall":
			var wc: Color = Parts.WALL_COL.get(variant, Parts.WALL_COL["grey"])
			var wb := BoxMesh.new()
			wb.size = Vector3(1.0, 1.0, 0.16)
			n.add_child(_mi(wb, _mat(wc, 0.85)))
		"water":
			var wm := _mat(Color(0.15, 0.5, 0.95, 0.55), 0.1, 0.1)
			n.add_child(_mi(plate([PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])], 0.9), wm, Vector3(0, 0.4, 0), Vector3(-PI / 2, 0, 0)))
		"seesaw", "seesaw_plank":
			var plank := PackedVector2Array([Vector2(-2.5, -0.5), Vector2(-2.3, -0.5), Vector2(2.3, -0.5), Vector2(2.5, -0.5), Vector2(2.5, 0.5), Vector2(-2.5, 0.5)])
			n.add_child(_mi(plate([plank], 0.2), _mat(Color(0.8, 0.55, 0.25), 0.7), Vector3(0, -0.1, 0), Vector3(-PI / 2, 0, 0)))
			for sx in [-2.3, 2.3]:
				n.add_child(_mi(plate([PackedVector2Array([Vector2(-0.16, -0.5), Vector2(0.16, -0.5), Vector2(0.16, 0.5), Vector2(-0.16, 0.5)])], 0.03), _mat(Color(0.9, 0.25, 0.25), 0.6), Vector3(sx, 0.01, 0), Vector3(-PI / 2, 0, 0)))
			if part == "seesaw":
				n.add_child(_mi(plate([PackedVector2Array([Vector2(-0.45, -0.5), Vector2(0.45, -0.5), Vector2(0.12, -0.2), Vector2(-0.12, -0.2)])], 0.7), _mat(Color(0.35, 0.37, 0.45), 0.4, 0.0, 0.5)))
		"seesaw_base":
			n.add_child(_mi(plate([PackedVector2Array([Vector2(-0.45, -0.5), Vector2(0.45, -0.5), Vector2(0.12, -0.2), Vector2(-0.12, -0.2)])], 0.7), _mat(Color(0.35, 0.37, 0.45), 0.4, 0.0, 0.5)))
		"claw", "claw_arm":
			if part == "claw":
				n.add_child(_mi(lathe([Vector2(0, 0.5), Vector2(0.3, 0.5), Vector2(0.3, 0.38), Vector2(0.14, 0.3), Vector2(0, 0.3)], 8), _mat(Color(0.3, 0.32, 0.4), 0.4, 0.0, 0.6)))
			var arm := Node3D.new()
			arm.position.y = 0.0 if part == "claw_arm" else 0.3
			var chain_len := 3.0 if part == "claw_arm" else 1.1
			for i in int(chain_len / 0.3):
				arm.add_child(_mi(lathe([Vector2(0.05, -0.1), Vector2(0.09, 0.0), Vector2(0.05, 0.1), Vector2(0.05, -0.1)], 6), _mat(Color(0.75, 0.77, 0.82), 0.3, 0.0, 0.8), Vector3(0, -0.15 - i * 0.3, 0)))
			var cy := -chain_len
			arm.add_child(_mi(lathe([Vector2(0, 0.25), Vector2(0.2, 0.2), Vector2(0.22, 0.05), Vector2(0, 0.0)], 8), _mat(Color(0.9, 0.7, 0.15), 0.4, 0.0, 0.5), Vector3(0, cy, 0)))
			for k in 3:
				var fa := TAU * k / 3.0
				arm.add_child(_mi(plate([PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.3, -0.1), Vector2(0.32, -0.42), Vector2(0.12, -0.55), Vector2(0.2, -0.36), Vector2(0.16, -0.14), Vector2(0.0, -0.08)])], 0.07), _mat(Color(0.75, 0.77, 0.82), 0.3, 0.0, 0.8), Vector3(0, cy, 0), Vector3(0, fa, 0)))
			n.add_child(arm)
		"rail":
			for sz in [-0.22, 0.22]:
				n.add_child(_mi(plate([PackedVector2Array([Vector2(-0.5, -0.04), Vector2(0.5, -0.04), Vector2(0.5, 0.04), Vector2(-0.5, 0.04)])], 0.06), _mat(Color(0.7, 0.72, 0.78), 0.3, 0.0, 0.8), Vector3(0, 0.0, sz)))
			for tx in [-0.3, 0.0, 0.3]:
				n.add_child(_mi(plate([PackedVector2Array([Vector2(-0.06, -0.32), Vector2(0.06, -0.32), Vector2(0.06, 0.32), Vector2(-0.06, 0.32)])], 0.05), _mat(Color(0.5, 0.35, 0.2), 0.8), Vector3(tx, -0.06, 0), Vector3(-PI / 2, 0, 0)))
		"railcart":
			var cslab := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
			n.add_child(_mi(plate([cslab], 0.3), _mat(Color(0.3, 0.75, 0.85), 0.5), Vector3(0, 0.35, 0), Vector3(-PI / 2, 0, 0)))
			for wx in [-0.3, 0.3]:
				for wz in [-0.25, 0.25]:
					n.add_child(_mi(lathe([Vector2(0, -0.05), Vector2(0.13, -0.05), Vector2(0.13, 0.05), Vector2(0, 0.05)], 8), _mat(Color(0.2, 0.2, 0.25), 0.4, 0.0, 0.6), Vector3(wx, 0.12, wz), Vector3(PI / 2, 0, 0)))
		"tube":
			var glass := _mat(Color(0.6, 0.9, 1.0, 0.28), 0.1, 0.15)
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			n.add_child(_mi(lathe([Vector2(0.46, -0.5), Vector2(0.46, 0.5)], 12, false), glass, Vector3.ZERO, Vector3(0, 0, PI / 2)))
			for ex in [-0.47, 0.47]:
				n.add_child(_mi(lathe([Vector2(0.44, -0.03), Vector2(0.5, 0.0), Vector2(0.44, 0.03), Vector2(0.44, -0.03)], 12), _mat(Color(0.3, 0.75, 0.9), 0.3, 0.3), Vector3(ex, 0, 0), Vector3(0, 0, PI / 2)))
		"shellback":
			var sbody := Node3D.new()
			sbody.name = "Body"
			sbody.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.3, -0.5), Vector2(0.34, -0.38), Vector2(0.26, -0.26), Vector2(0, -0.24)], 12), _mat(Color(0.98, 0.82, 0.4), 0.6)))
			sbody.add_child(_mi(_ball(1.0), _mat(Color(0.98, 0.82, 0.4), 0.6), Vector3(0.3, -0.08, 0), Vector3.ZERO, Vector3.ONE * 0.17))
			for sx in [-1.0, 1.0]:
				sbody.add_child(_mi(_ball(1.0), _mat(Color(0.08, 0.08, 0.1), 0.3), Vector3(0.43, -0.04, 0.07 * sx), Vector3.ZERO, Vector3.ONE * 0.04))
			n.add_child(sbody)
			n.add_child(_mi(lathe([Vector2(0.36, -0.3), Vector2(0.4, -0.2), Vector2(0.33, 0.0), Vector2(0.18, 0.13), Vector2(0, 0.17)], 10, false), _mat(Color(0.15, 0.6, 0.5), 0.35, 0.1)))
			n.add_child(_mi(lathe([Vector2(0, -0.32), Vector2(0.38, -0.32), Vector2(0.4, -0.26), Vector2(0, -0.26)], 10), _mat(Color(0.95, 0.95, 0.9), 0.5)))
		"flit":
			n.add_child(_mi(_ball(1.0), _mat(Color(0.98, 0.55, 0.2), 0.5), Vector3(0, -0.1, 0), Vector3.ZERO, Vector3(0.3, 0.26, 0.3)))
			n.add_child(_mi(lathe([Vector2(0.0, 0.0), Vector2(0.1, 0.05), Vector2(0, 0.24)], 6), _mat(Color(1.0, 0.85, 0.2), 0.4), Vector3(0.28, -0.12, 0), Vector3(0, 0, -PI / 2)))
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color.WHITE, 0.3), Vector3(0.2, 0.0, 0.14 * sx), Vector3.ZERO, Vector3.ONE * 0.09))
				n.add_child(_mi(_ball(1.0), _mat(Color(0.08, 0.08, 0.1), 0.3), Vector3(0.27, 0.0, 0.15 * sx), Vector3.ZERO, Vector3.ONE * 0.045))
				n.add_child(_mi(plate([PackedVector2Array([Vector2(0, 0), Vector2(0.46, 0.2), Vector2(0.5, -0.02), Vector2(0.22, -0.14)])], 0.03), _mat(Color(1, 1, 1), 0.5), Vector3(-0.05, 0.0, 0.24 * sx), Vector3(0.5 * sx, -PI / 2 * sx, 0)))
		"shade":
			var gm := _mat(Color(0.82, 0.86, 1.0, 0.72), 0.4, 0.25)
			n.add_child(_mi(lathe([Vector2(0, -0.42), Vector2(0.12, -0.5), Vector2(0.22, -0.4), Vector2(0.34, -0.48), Vector2(0.4, -0.2), Vector2(0.36, 0.08), Vector2(0.22, 0.26), Vector2(0, 0.32)], 12), gm))
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color(0.1, 0.08, 0.2), 0.3), Vector3(0.32, 0.02, 0.13 * sx), Vector3.ZERO, Vector3(0.05, 0.09, 0.06)))
		"snapper":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.3, -0.5), Vector2(0.4, -0.1), Vector2(0.44, -0.1), Vector2(0.44, -0.02), Vector2(0.34, -0.02), Vector2(0.3, -0.08), Vector2(0, -0.08)], 12), _mat(Color(0.75, 0.42, 0.25), 0.7)))
			var head := Node3D.new()
			head.name = "Head"
			head.add_child(_mi(lathe([Vector2(0.05, -0.1), Vector2(0.05, 0.3), Vector2(0, 0.3)], 6), _mat(Color(0.2, 0.6, 0.25), 0.6)))
			head.add_child(_mi(_ball(1.0), _mat(Color(0.85, 0.15, 0.25), 0.4), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE * 0.27))
			head.add_child(_mi(lathe([Vector2(0.27, -0.03), Vector2(0.3, 0.0), Vector2(0.27, 0.03), Vector2(0.27, -0.03)], 12), _mat(Color(1, 1, 1), 0.4), Vector3(0, 0.56, 0), Vector3(0, 0, 0.35)))
			for a3 in 5:
				head.add_child(_mi(_ball(1.0), _mat(Color(1, 1, 1), 0.5), Vector3(cos(a3 * 1.25) * 0.2, 0.42 + sin(a3 * 2.1) * 0.12, sin(a3 * 1.25) * 0.2), Vector3.ZERO, Vector3.ONE * 0.045))
			n.add_child(head)
		"lobber":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.3, -0.5), Vector2(0.36, -0.3), Vector2(0.32, 0.0), Vector2(0.2, 0.1), Vector2(0, 0.1)], 12), _mat(Color(0.25, 0.5, 0.3), 0.6)))
			n.add_child(_mi(_ball(1.0), _mat(Color(0.98, 0.82, 0.55), 0.6), Vector3(0, 0.22, 0), Vector3.ZERO, Vector3.ONE * 0.22))
			n.add_child(_mi(lathe([Vector2(0.25, 0.2), Vector2(0.26, 0.3), Vector2(0.18, 0.42), Vector2(0, 0.46)], 12), _mat(Color(0.9, 0.75, 0.15), 0.3, 0.0, 0.5)))
			n.add_child(_mi(lathe([Vector2(0.0, 0.0), Vector2(0.06, 0.02), Vector2(0.06, 0.3), Vector2(0, 0.32)], 6), _mat(Color(0.8, 0.82, 0.88), 0.3, 0.0, 0.8), Vector3(0.1, 0.0, 0.34), Vector3(0, 0, -0.5)))
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color(0.08, 0.08, 0.1), 0.3), Vector3(0.2, 0.25, 0.08 * sx), Vector3.ZERO, Vector3.ONE * 0.04))
		"spring":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.34, -0.5), Vector2(0.34, -0.42), Vector2(0, -0.42)], 12), _mat(Color(0.3, 0.32, 0.4), 0.4, 0.0, 0.6)))
			var coil := Node3D.new()
			coil.name = "Coil"
			for i in 4:
				coil.add_child(_mi(lathe([Vector2(0.2, -0.035), Vector2(0.27, 0.0), Vector2(0.2, 0.035), Vector2(0.2, -0.035)], 12), _mat(Color(0.85, 0.87, 0.92), 0.3, 0.0, 0.8), Vector3(0, -0.36 + i * 0.1, 0)))
			coil.add_child(_mi(lathe([Vector2(0, 0.02), Vector2(0.36, 0.02), Vector2(0.38, 0.07), Vector2(0.34, 0.12), Vector2(0, 0.13)], 14), _mat(Color(0.95, 0.25, 0.3), 0.4, 0.3)))
			n.add_child(coil)
		"checkpoint":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.26, -0.5), Vector2(0.2, -0.4), Vector2(0.05, -0.36), Vector2(0.04, 1.2), Vector2(0.08, 1.26), Vector2(0, 1.3)], 10), _mat(Color(0.85, 0.87, 0.92), 0.3, 0.0, 0.6)))
			var flag := _mi(plate([PackedVector2Array([Vector2(0.04, 0.0), Vector2(0.62, 0.17), Vector2(0.04, 0.38)])], 0.03), _mat(Color(0.45, 0.47, 0.55), 0.6), Vector3(0, 0.0, 0))
			flag.name = "Flag"
			n.add_child(flag)
		"lift":
			var slab := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
			n.add_child(_mi(plate([slab], 0.3), _mat(Color(0.95, 0.78, 0.2), 0.5), Vector3(0, 0.35, 0), Vector3(-PI / 2, 0, 0)))
			var arw := PackedVector2Array([Vector2(0.36, 0), Vector2(0.08, 0.26), Vector2(0.08, 0.1), Vector2(-0.34, 0.1), Vector2(-0.34, -0.1), Vector2(0.08, -0.1), Vector2(0.08, -0.26)])
			if variant == "up":
				n.add_child(_mi(plate([arw], 0.02), _mat(Color(0.2, 0.2, 0.25), 0.6), Vector3(0, 0.35, 0.51), Vector3(0, 0, PI / 2), Vector3.ONE * 0.55))
				n.add_child(_mi(lathe([Vector2(0, -0.14), Vector2(0.14, 0), Vector2(0, 0.14)], 4, false), _mat(Color(0.2, 0.2, 0.25), 0.6), Vector3(0, 0.51, 0), Vector3.ZERO, Vector3(1, 0.1, 1)))
			else:
				var an := Node3D.new()
				an.rotation.y = -maxi(0, Parts.LIFT_DIRS.find(variant)) * PI / 2
				an.add_child(_mi(plate([arw], 0.02), _mat(Color(0.2, 0.2, 0.25), 0.6), Vector3(0, 0.51, 0), Vector3(-PI / 2, 0, 0)))
				n.add_child(an)
		"ladder":
			var lp := []
			for sx in [-0.3, 0.24]:
				lp.append(PackedVector2Array([Vector2(sx, -0.5), Vector2(sx + 0.06, -0.5), Vector2(sx + 0.06, 0.5), Vector2(sx, 0.5)]))
			for ry in [-0.38, -0.13, 0.12, 0.37]:
				lp.append(PackedVector2Array([Vector2(-0.24, ry - 0.025), Vector2(0.24, ry - 0.025), Vector2(0.24, ry + 0.025), Vector2(-0.24, ry + 0.025)]))
			n.add_child(_mi(plate(lp, 0.06), _mat(Color(0.72, 0.5, 0.26), 0.8), Vector3(0.42, 0, 0), Vector3(0, PI / 2, 0)))
		"updraft":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.4, -0.5), Vector2(0.34, -0.44), Vector2(0, -0.44)], 12), _mat(Color(0.75, 0.9, 0.95), 0.4, 0.3)))
			for i in 5:
				n.add_child(_mi(lathe([Vector2(0.3 + i * 0.03, -0.03), Vector2(0.36 + i * 0.03, 0.0), Vector2(0.3 + i * 0.03, 0.03), Vector2(0.3 + i * 0.03, -0.03)], 12), unlit(Color(0.85, 0.97, 1.0, 0.45 - i * 0.07)), Vector3(0, 0.1 + i * 1.0, 0)))
		"icicle":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.06, -0.3), Vector2(0.16, 0.2), Vector2(0.22, 0.5), Vector2(0, 0.5)], 7, false), _mat(Color(0.7, 0.9, 1.0, 0.85), 0.15, 0.2)))
		"cloud":
			var cm := _mat(Color(0.97, 0.98, 1.0), 0.9)
			for q in [Vector3(-0.24, 0.33, -0.22), Vector3(0.25, 0.34, -0.2), Vector3(-0.2, 0.34, 0.24), Vector3(0.22, 0.33, 0.23), Vector3(0, 0.37, 0)]:
				n.add_child(_mi(_ball(1.0), cm, q, Vector3.ZERO, Vector3(0.36, 0.16, 0.36)))
		"hidden":
			var hb := _mi(line_box(), unlit(Color(1, 1, 1, 0.7)), Vector3(-0.46, -0.46, -0.46), Vector3.ZERO, Vector3.ONE * 0.92)
			n.add_child(hb)
			n.add_child(_mi(lathe([Vector2(0, -0.12), Vector2(0.12, 0), Vector2(0, 0.12)], 4, false), unlit(Color(1, 1, 1, 0.5))))
		"tghost":
			var gc: Color = Parts.TOGGLE_COL.get(variant, Parts.TOGGLE_COL["red"])
			n.add_child(_mi(line_box(), unlit(gc.lightened(0.2)), Vector3(-0.47, -0.47, -0.47), Vector3.ZERO, Vector3.ONE * 0.94))
			n.add_child(_mi(lathe([Vector2(0, -0.2), Vector2(0.2, 0), Vector2(0, 0.2)], 4, false), unlit(Color(gc.r, gc.g, gc.b, 0.35))))
		"grow", "ember", "frost", "glide", "shield":
			# a sealed canister with a symbol on it: arrow = grow, flame = ember, snowflake = frost
			var cc: Color = {"grow": Color(0.25, 0.85, 0.4), "ember": Color(1.0, 0.45, 0.1), "frost": Color(0.35, 0.8, 1.0), "glide": Color(0.62, 0.45, 0.95), "shield": Color(0.98, 0.82, 0.2)}[part]
			n.add_child(_mi(lathe([Vector2(0, -0.38), Vector2(0.2, -0.38), Vector2(0.27, -0.3), Vector2(0.27, 0.3), Vector2(0.2, 0.38), Vector2(0, 0.38)], 12), _mat(cc, 0.25, 0.35, 0.3)))
			for yy in [-0.36, 0.36]:
				n.add_child(_mi(lathe([Vector2(0.21, -0.05), Vector2(0.29, -0.05), Vector2(0.29, 0.05), Vector2(0.21, 0.05), Vector2(0.21, -0.05)], 12), _mat(Color(0.82, 0.84, 0.9), 0.3, 0.0, 0.7), Vector3(0, yy, 0)))
			var icon := []
			if part == "grow":
				icon = [PackedVector2Array([Vector2(0, 0.42), Vector2(0.3, 0.08), Vector2(0.12, 0.08), Vector2(0.12, -0.4), Vector2(-0.12, -0.4), Vector2(-0.12, 0.08), Vector2(-0.3, 0.08)])]
			elif part == "ember":
				icon = [PackedVector2Array([Vector2(0, 0.44), Vector2(0.16, 0.18), Vector2(0.27, -0.08), Vector2(0.2, -0.32), Vector2(0, -0.44), Vector2(-0.2, -0.32), Vector2(-0.27, -0.08), Vector2(-0.11, 0.08), Vector2(-0.07, 0.28)])]
			elif part == "glide":
				icon = [PackedVector2Array([Vector2(-0.44, -0.2), Vector2(-0.1, 0.34), Vector2(0.44, 0.4), Vector2(0.2, 0.08), Vector2(0.36, 0.0), Vector2(0.08, -0.12), Vector2(0.18, -0.24), Vector2(-0.12, -0.28)])]
			elif part == "shield":
				var star := PackedVector2Array()
				for k2 in 10:
					var sa := PI / 2 + TAU * k2 / 10.0
					star.append(Vector2(cos(sa), sin(sa)) * (0.46 if k2 % 2 == 0 else 0.2))
				icon = [star]
			else:
				for k in 3:
					var a := PI * k / 3.0
					var ax := Vector2(cos(a), sin(a))
					var px := Vector2(-ax.y, ax.x) * 0.05
					icon.append(PackedVector2Array([ax * 0.44 + px, ax * 0.44 - px, -ax * 0.44 - px, -ax * 0.44 + px]))
			for zz in [0.26, -0.26]:
				n.add_child(_mi(plate(icon, 0.04), _mat(Color(1, 1, 1), 0.3, 1.0), Vector3(0, 0, zz), Vector3.ZERO, Vector3.ONE * 0.5))
		"scrapbot":
			var metal := _mat(Color(0.62, 0.6, 0.55), 0.45, 0.0, 0.6)
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.3, -0.5), Vector2(0.34, -0.4), Vector2(0.26, -0.32), Vector2(0, -0.32)], 8, false), metal))
			n.add_child(_mi(lathe([Vector2(0, -0.3), Vector2(0.24, -0.3), Vector2(0.3, -0.16), Vector2(0.22, -0.04), Vector2(0, -0.04)], 8, false), _mat(Color(0.5, 0.42, 0.3), 0.6, 0.0, 0.4)))
			n.add_child(_mi(lathe([Vector2(0, -0.02), Vector2(0.2, -0.02), Vector2(0.24, 0.1), Vector2(0.14, 0.22), Vector2(0, 0.24)], 8, false), metal))
			n.add_child(_mi(lathe([Vector2(0.02, 0.0), Vector2(0.02, 0.16), Vector2(0, 0.18)], 5), metal, Vector3(0, 0.22, 0)))
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color(1.0, 0.9, 0.3), 0.3, 1.5), Vector3(0.2, 0.1, 0.09 * sx), Vector3.ZERO, Vector3.ONE * 0.05))
		"ironcap":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.3, -0.5), Vector2(0.34, -0.4), Vector2(0.3, -0.28), Vector2(0, -0.28)], 12), _mat(Color(0.95, 0.75, 0.45), 0.6)))
			n.add_child(_mi(lathe([Vector2(0.42, -0.3), Vector2(0.44, -0.24), Vector2(0.4, -0.02), Vector2(0.28, 0.12), Vector2(0.12, 0.2), Vector2(0, 0.22)], 14), _mat(Color(0.08, 0.08, 0.1), 0.2, 0.0, 0.8)))
			n.add_child(_mi(lathe([Vector2(0.43, -0.32), Vector2(0.47, -0.29), Vector2(0.43, -0.26), Vector2(0.43, -0.32)], 14), _mat(Color(0.9, 0.3, 0.2), 0.3, 0.4)))
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color.WHITE, 0.3, 0.6), Vector3(0.33, -0.38, 0.11 * sx), Vector3.ZERO, Vector3.ONE * 0.05))
		"boss":
			var info: Dictionary = BOSS_LOOK.get(variant, BOSS_LOOK["stalker"])
			var mpath := "res://assets/boss/%s.glb" % info["model"]
			var scn := load(mpath) as PackedScene if ResourceLoader.exists(mpath) else null
			if scn != null:
				var m := scn.instantiate() as Node3D
				m.position.y = -0.5
				m.rotation.y = PI / 2          # the model faces +Z; parts face +X
				m.scale = Vector3.ONE * float(info["scale"])
				if info["tint"] != Color(1, 1, 1):
					_tint(m, info["tint"])
				n.add_child(m)
			else:
				var steel := _mat(Color(0.2, 0.2, 0.24), 0.35, 0.0, 0.7)
				n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.5, -0.5), Vector2(0.4, 0.6), Vector2(0.7, 1.0), Vector2(0.6, 1.9), Vector2(0.25, 2.1), Vector2(0.3, 2.5), Vector2(0, 2.6)], 8, false), steel))
				n.add_child(_mi(_ball(1.0), _mat(Color(1.0, 0.8, 0.2), 0.3, 1.5), Vector3(0, 2.3, 0.3), Vector3.ZERO, Vector3.ONE * 0.1))
		"cannon":
			n.add_child(_mi(lathe([Vector2(0.2, 0.0), Vector2(0.26, 0.0), Vector2(0.26, 0.22), Vector2(0.3, 0.22), Vector2(0.3, 0.3), Vector2(0.2, 0.3), Vector2(0.2, 0.0)], 12), _mat(Color(0.12, 0.13, 0.16), 0.3, 0.0, 0.7), Vector3(0.5, 0, 0), Vector3(0, 0, -PI / 2)))
		"key":
			var suit := variant if variant != "" else "heart"
			var col: Color = Parts.SUIT_COL[suit]
			var km := _mat(col, 0.25, 0.35, 0.6)
			var head := _mi(plate(suit_polys(suit), 0.1), km, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE * 0.5)
			n.add_child(head)
			n.add_child(_mi(lathe([Vector2(0, -0.36), Vector2(0.045, -0.36), Vector2(0.045, -0.08), Vector2(0, -0.08)], 8), _mat(Color(1.0, 0.85, 0.3), 0.3, 0.2, 0.8)))
			n.add_child(_mi(plate([PackedVector2Array([Vector2(0, -0.36), Vector2(0.14, -0.36), Vector2(0.14, -0.29), Vector2(0, -0.29)]),
				PackedVector2Array([Vector2(0, -0.25), Vector2(0.1, -0.25), Vector2(0.1, -0.19), Vector2(0, -0.19)])], 0.06), _mat(Color(1.0, 0.85, 0.3), 0.3, 0.2, 0.8)))
		"rift":
			var ch := variant if variant != "" else "A"
			var rc: Color = Parts.RIFT_COL[ch]
			var star := PackedVector2Array()
			for i in 12:
				var r := 0.72 if i % 2 == 0 else 0.42
				star.append(Vector2(cos(TAU * i / 12.0 + PI / 2), sin(TAU * i / 12.0 + PI / 2)) * r)
			var spin := Node3D.new()
			spin.name = "Spin"
			spin.position.y = 0.28
			spin.add_child(_mi(plate([star], 0.05), _mat(Color(rc.r, rc.g, rc.b, 0.55), 0.3, 1.6)))
			spin.add_child(_mi(plate([star], 0.07), _mat(Color(1, 1, 1, 0.8), 0.3, 1.2), Vector3.ZERO, Vector3(0, 0, PI / 6), Vector3.ONE * 0.5))
			for i in 6:
				var a := TAU * i / 6.0 + PI / 2
				spin.add_child(_mi(_ball(1.0), _mat(rc.lightened(0.4), 0.3, 2.0), Vector3(cos(a), sin(a), 0) * 0.72, Vector3.ZERO, Vector3.ONE * 0.06))
			n.add_child(spin)
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.42, -0.5), Vector2(0.36, -0.44), Vector2(0, -0.44)], 12), _mat(rc.darkened(0.3), 0.4, 0.5)))
		"pswitch":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.42, -0.5), Vector2(0.42, -0.42), Vector2(0.34, -0.38), Vector2(0, -0.38)], 14), _mat(Color(0.8, 0.82, 0.88), 0.4, 0.0, 0.5)))
			var dome := _mi(lathe([Vector2(0.32, -0.38), Vector2(0.33, -0.2), Vector2(0.26, -0.06), Vector2(0.12, 0.02), Vector2(0, 0.04)], 14), _mat(Color(0.2, 0.4, 0.95), 0.3, 0.5))
			dome.name = "Dome"
			n.add_child(dome)
			n.add_child(_mi(lathe([Vector2(0, 0.045), Vector2(0.1, 0.03), Vector2(0, 0.06)], 8), _mat(Color(1, 0.95, 0.4), 0.3, 1.2)))
		"coin":
			n.add_child(coin_node())
		"fcoin":
			var c := coin_node()
			c.scale = Vector3.ONE * 0.8
			n.add_child(c)
		"grub":
			var body := lathe([Vector2(0, -0.5), Vector2(0.36, -0.5), Vector2(0.42, -0.36), Vector2(0.38, -0.12), Vector2(0.22, 0.02), Vector2(0, 0.06)], 14)
			n.add_child(_mi(body, _mat(Color(0.55, 0.36, 0.78), 0.5)))
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.44, -0.5), Vector2(0.46, -0.44), Vector2(0, -0.4)], 14), _mat(Color(0.95, 0.85, 0.6), 0.7)))
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color.WHITE, 0.3), Vector3(0.3, -0.18, 0.15 * sx), Vector3.ZERO, Vector3.ONE * 0.11))
				n.add_child(_mi(_ball(1.0), _mat(Color(0.08, 0.08, 0.1), 0.3), Vector3(0.38, -0.18, 0.15 * sx), Vector3.ZERO, Vector3.ONE * 0.055))
		"bramble":
			n.add_child(_mi(_ball(1.0), _mat(Color(0.2, 0.42, 0.22), 0.6), Vector3(0, -0.14, 0), Vector3.ZERO, Vector3.ONE * 0.3))
			var spike := lathe([Vector2(0.1, 0.0), Vector2(0.05, 0.14), Vector2(0, 0.26)], 6)
			var sm := _mat(Color(0.9, 0.25, 0.3), 0.35, 0.15)
			var dirs := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						dirs.append(Vector3(sx, sy, sz).normalized())
			for d: Vector3 in dirs:
				var s := _mi(spike, sm, Vector3(0, -0.14, 0) + d * 0.26)
				s.quaternion = Quaternion(Vector3.UP, d) if absf(d.y) < 0.999 else (Quaternion.IDENTITY if d.y > 0 else Quaternion(Vector3.RIGHT, PI))
				n.add_child(s)
			for sx in [-1.0, 1.0]:
				n.add_child(_mi(_ball(1.0), _mat(Color(1, 0.95, 0.5), 0.3, 0.6), Vector3(0.27, -0.08, 0.1 * sx), Vector3.ZERO, Vector3.ONE * 0.05))
		"start":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.44, -0.5), Vector2(0.4, -0.42), Vector2(0, -0.42)], 20), _mat(Color(0.2, 0.75, 0.95), 0.4, 0.5)))
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_flat(st, [Vector3(0.3, -0.41, 0), Vector3(-0.1, -0.41, -0.22), Vector3(-0.1, -0.41, 0.22)], Vector3.UP)
			n.add_child(_mi(st.commit(), _mat(Color.WHITE, 0.4, 0.8)))
		"goal":
			n.add_child(_mi(lathe([Vector2(0, -0.5), Vector2(0.3, -0.5), Vector2(0.24, -0.36), Vector2(0.09, -0.3), Vector2(0.06, 0.9), Vector2(0.12, 0.96), Vector2(0, 1.0)], 12), _mat(Color(0.85, 0.87, 0.92), 0.3, 0.0, 0.6)))
			n.add_child(_mi(lathe([Vector2(0, -0.28), Vector2(0.2, -0.1), Vector2(0.24, 0.06), Vector2(0, 0.34)], 8, false), _mat(Color(1.0, 0.85, 0.2), 0.2, 1.4), Vector3(0, 1.4, 0)))
			n.add_child(_mi(lathe([Vector2(0.38, -0.03), Vector2(0.44, 0.0), Vector2(0.38, 0.03), Vector2(0.38, -0.03)], 20), _mat(Color(1.0, 0.6, 0.9), 0.3, 1.0), Vector3(0, 1.4, 0), Vector3(0.5, 0, 0)))
	return n

## Visual for any part, for icons, ghosts and editor display.
static func display(part: String, variant := "") -> Node3D:
	if Parts.solid(part):
		var n := prop(part) if part in ["fcoin", "cannon"] else Node3D.new()
		var data := {"c": variant} if variant != "" else {}
		var mi := MeshInstance3D.new()
		var rh := Parts.ramp(part, data)
		mi.mesh = block_mesh(vis_kind(part, data), Parts.wedge(part), rh.x, rh.y)
		n.add_child(mi)
		if part == "gslope" and variant == "":
			# the icon and ghost show the pair, low piece and high piece
			var m2 := MeshInstance3D.new()
			m2.mesh = block_mesh("ground", true, 0.5, 1.0)
			m2.position.x = 1.0
			n.add_child(m2)
		return n
	return prop(part, variant)

static func line_box() -> ArrayMesh:
	var im := ArrayMesh.new()
	var pts := PackedVector3Array()
	var c := []
	for x in [0.0, 1.0]:
		for y in [0.0, 1.0]:
			for z in [0.0, 1.0]:
				c.append(Vector3(x, y, z))
	for i in 8:
		for j in range(i + 1, 8):
			if is_equal_approx((c[i] - c[j]).length(), 1.0):
				pts.append(c[i]); pts.append(c[j])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	im.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return im

static func arrow() -> ArrayMesh:
	if not _cache.has("arrow"):
		_cache["arrow"] = lathe([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.55), Vector2(0.14, 0.55), Vector2(0, 0.9)], 10)
	return _cache["arrow"]

static func unlit(col: Color, on_top := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = on_top
	if on_top:
		m.render_priority = 5
	return m


static var _wall_mat: StandardMaterial3D
## One flat material for every wall panel; the colour rides on the vertices, so all walls draw together.
static func wall_mat() -> StandardMaterial3D:
	if _wall_mat == null:
		_wall_mat = StandardMaterial3D.new()
		_wall_mat.vertex_color_use_as_albedo = true
		_wall_mat.roughness = 0.9
		_wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _wall_mat
