extends RefCounted
## Builds every shape in code: rounded blocks, wedges and lathe-turned props.

const BLOCK_SHADER := """
shader_type spatial;
render_mode RMODE;
uniform vec3 base_col : source_color = vec3(0.5);
uniform vec3 top_col : source_color = vec3(0.3, 0.65, 0.25);
uniform int pattern = 0;
uniform float force_top = 0.0;
uniform float alpha = 1.0;
varying vec3 lp;
varying vec3 wn;
varying vec4 cd;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec3 an = abs(wn);
	bool is_top = wn.y > 0.6;
	vec2 uv = an.y > 0.6 ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	vec2 cuv = fract(uv);
	float edge = min(min(cuv.x, 1.0 - cuv.x), min(cuv.y, 1.0 - cuv.y));
	float n = vn(uv * 6.0) * 0.6 + vn(uv * 19.0) * 0.4;
	vec3 c = base_col;
	float rough = 0.9;
	float emi = 0.0;
	float grassy = max(cd.r, force_top);
	if (pattern == 1) {
		vec3 dirt = base_col * (0.78 + 0.4 * n);
		dirt *= 1.0 - 0.25 * step(0.86, vn(uv * 11.0));
		vec3 grass = top_col * (0.8 + 0.35 * n) + vec3(0.03, 0.05, 0.0) * step(0.5, fract((uv.x + uv.y) * 0.5));
		if (is_top) {
			c = grassy > 0.5 ? grass : dirt;
		} else {
			float fringe = 0.78 + 0.07 * sin(uv.x * 25.0) + 0.08 * vn(uv * 9.0);
			c = (grassy > 0.5 && cuv.y > fringe && an.y < 0.3) ? grass * 0.92 : dirt;
		}
	} else if (pattern == 2) {
		c = base_col * (0.84 + 0.22 * n);
		c *= mix(0.62, 1.0, smoothstep(0.0, 0.07, edge));
		c *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.02, abs(edge - 0.17)));
		rough = 0.7;
	} else if (pattern == 3) {
		float v = cuv.y * 3.0;
		float row = floor(v);
		float u = cuv.x * 2.0 + 0.5 * mod(row, 2.0);
		vec2 f = fract(vec2(u, v));
		float m = smoothstep(0.0, 0.05, min(min(f.x, 1.0 - f.x) * 0.5, min(f.y, 1.0 - f.y) * 0.33));
		float tone = 0.8 + 0.3 * h21(floor(vec2(u, v)) + floor(uv) * 7.0);
		c = mix(vec3(0.80, 0.74, 0.64), base_col * tone * (0.9 + 0.2 * n), m);
	} else if (pattern == 4) {
		bool used = cd.g > 0.5;
		vec3 body = used ? vec3(0.36, 0.33, 0.32) : base_col;
		c = body * (0.9 + 0.15 * n);
		c *= mix(0.55, 1.0, smoothstep(0.0, 0.08, edge));
		float d = abs(cuv.x - 0.5) + abs(cuv.y - 0.5);
		float ring = 1.0 - smoothstep(0.0, 0.02, abs(d - 0.27) - 0.035);
		float dot_ = 1.0 - smoothstep(0.08, 0.1, d);
		float mark = max(ring, dot_);
		vec3 gold = vec3(1.0, 0.82, 0.25);
		c = mix(c, used ? vec3(0.5) : gold, mark);
		emi = used ? 0.0 : mark * (0.45 + 0.3 * sin(TIME * 3.0));
		rough = 0.5;
	} else if (pattern == 5) {
		float s = smoothstep(0.9, 1.0, sin((uv.x + uv.y) * 9.0 + n * 2.0) * 0.5 + 0.5);
		c = base_col + vec3(s * 0.22);
		c = mix(vec3(0.92, 0.97, 1.0), c, smoothstep(0.0, 0.06, edge));
		float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		c += vec3(fr * 0.3);
		rough = 0.08;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	EMISSION = c * emi;
	//ALPHA
}
"""

static var _shader_opaque: Shader
static var _shader_clear: Shader
static var _cache := {}

static func block_material(part: String, force_top := false) -> ShaderMaterial:
	if _shader_opaque == null:
		_shader_opaque = Shader.new()
		_shader_opaque.code = BLOCK_SHADER.replace("RMODE", "cull_back")
		_shader_clear = Shader.new()
		_shader_clear.code = BLOCK_SHADER.replace("RMODE", "cull_back, blend_mix, depth_draw_always").replace("//ALPHA", "ALPHA = alpha;")
	var d: Dictionary = Parts.DEFS[part]
	var m := ShaderMaterial.new()
	m.shader = _shader_clear if d.get("clear", false) else _shader_opaque
	m.set_shader_parameter("base_col", d["col"])
	m.set_shader_parameter("top_col", d.get("top", d["col"]))
	m.set_shader_parameter("pattern", d["pat"])
	m.set_shader_parameter("force_top", 1.0 if force_top else 0.0)
	m.set_shader_parameter("alpha", 0.66)
	return m

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var out := (na + nb + nc)
	if (b - a).cross(c - a).dot(out) > 0.0:
		st.set_normal(na); st.add_vertex(a)
		st.set_normal(nc); st.add_vertex(c)
		st.set_normal(nb); st.add_vertex(b)
	else:
		st.set_normal(na); st.add_vertex(a)
		st.set_normal(nb); st.add_vertex(b)
		st.set_normal(nc); st.add_vertex(c)

static func _flat(st: SurfaceTool, pts: Array, n: Vector3) -> void:
	for i in range(1, pts.size() - 1):
		_tri(st, pts[0], pts[i], pts[i + 1], n, n, n)

static func rounded_box(r := 0.04) -> ArrayMesh:
	if _cache.has("box"):
		return _cache["box"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.5
	var t := [-h, -h + r, h - r, h]
	var lim := Vector3.ONE * (h - r)
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3(n.y, n.z, n.x)
		var v := n.cross(u)
		for i in 3:
			for j in 3:
				var q := [Vector2(t[i], t[j]), Vector2(t[i + 1], t[j]), Vector2(t[i + 1], t[j + 1]), Vector2(t[i], t[j + 1])]
				var ps := []
				var ns := []
				for c: Vector2 in q:
					var p: Vector3 = n * h + u * c.x + v * c.y
					var inner := p.clamp(-lim, lim)
					var nn := (p - inner).normalized()
					ps.append(inner + nn * r)
					ns.append(nn)
				_tri(st, ps[0], ps[1], ps[2], ns[0], ns[1], ns[2])
				_tri(st, ps[0], ps[2], ps[3], ns[0], ns[2], ns[3])
	var m := st.commit()
	_cache["box"] = m
	return m

## Wedge that is low on -X and high on +X.
static func wedge() -> ArrayMesh:
	if _cache.has("wedge"):
		return _cache["wedge"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, -0.5, -0.5)
	var b := Vector3(0.5, -0.5, -0.5)
	var c := Vector3(0.5, 0.5, -0.5)
	var a2 := Vector3(-0.5, -0.5, 0.5)
	var b2 := Vector3(0.5, -0.5, 0.5)
	var c2 := Vector3(0.5, 0.5, 0.5)
	_flat(st, [a, a2, c2, c], Vector3(-1, 1, 0).normalized())
	_flat(st, [a, b, b2, a2], Vector3.DOWN)
	_flat(st, [b, c, c2, b2], Vector3.RIGHT)
	_flat(st, [a, b, c], Vector3.FORWARD)
	_flat(st, [a2, b2, c2], Vector3.BACK)
	var m := st.commit()
	_cache["wedge"] = m
	return m

static func wedge_points() -> PackedVector3Array:
	return PackedVector3Array([Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, 0.5, -0.5),
		Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, 0.5, 0.5)])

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
static func prop(part: String) -> Node3D:
	var n := Node3D.new()
	match part:
		"coin":
			n.add_child(coin_node())
		"fcoin":
			var c := coin_node()
			c.scale = Vector3.ONE * 0.8
			n.add_child(c)
		"grow":
			var m := lathe([Vector2(0, -0.4), Vector2(0.2, -0.12), Vector2(0.27, 0.08), Vector2(0.12, 0.3), Vector2(0, 0.42)], 6, false)
			n.add_child(_mi(m, _mat(Color(0.35, 0.95, 0.55), 0.15, 0.5)))
			n.add_child(_mi(lathe([Vector2(0.3, -0.03), Vector2(0.36, 0.0), Vector2(0.3, 0.03), Vector2(0.3, -0.03)], 16), _mat(Color(1, 1, 1), 0.3, 0.4), Vector3(0, 0, 0), Vector3(0.4, 0, 0.2)))
		"ember":
			var m := lathe([Vector2(0, -0.32), Vector2(0.2, -0.27), Vector2(0.3, -0.06), Vector2(0.24, 0.14), Vector2(0.1, 0.33), Vector2(0, 0.46)], 10)
			n.add_child(_mi(m, _mat(Color(1.0, 0.42, 0.1), 0.4, 1.2)))
			n.add_child(_mi(m, _mat(Color(1.0, 0.9, 0.3), 0.4, 1.6), Vector3(0, -0.06, 0), Vector3.ZERO, Vector3.ONE * 0.55))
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
static func display(part: String) -> Node3D:
	if Parts.solid(part) and part != "fcoin":
		var mesh: Mesh = wedge() if Parts.DEFS[part].get("wedge", false) else rounded_box()
		var n := Node3D.new()
		n.add_child(_mi(mesh, block_material(part, true)))
		return n
	if part == "fcoin":
		var n := prop("fcoin")
		n.add_child(_mi(rounded_box(), block_material("fcoin")))
		return n
	return prop(part)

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
