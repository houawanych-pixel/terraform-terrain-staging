extends Node3D
## Sculpted ground: a sheet of heights laid over the stage floor. The Terrain brush raises hills, digs valleys and smooths them,
## and paints grass or snow. It is one smooth mesh with one collider, so slopes and slides feel like one piece of land.

const NX := 48
const NZ := 32
const BASE := 1.0          # the top of the floor layer: land that was never touched sits here and is not drawn
const LOW := 0.1
const HIGH := 15.0
const GRASS := 0
const SNOW := 1
const TRACK := 2         # packed snow: the pale blue run of a slide

var h := PackedFloat32Array()
var paint := PackedByteArray()
var dirty := false
var _mi: MeshInstance3D
var _body: StaticBody3D
var _col: CollisionShape3D
var _mat: StandardMaterial3D

func _ready() -> void:
	clear()
	_mi = MeshInstance3D.new()
	add_child(_mi)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_col = CollisionShape3D.new()
	_body.add_child(_col)
	add_child(_body)
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.95
	_mat.metallic_specular = 0.1
	_mat.albedo_texture = _grain()
	_mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func clear() -> void:
	h.resize((NX + 1) * (NZ + 1))
	h.fill(BASE)
	paint.resize((NX + 1) * (NZ + 1))
	paint.fill(GRASS)
	dirty = true

static func _grain() -> Texture2D:        # a soft speckle, so big slopes are not one flat colour
	var im := Image.create(32, 32, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in 32:
		for x in 32:
			var v := rng.randf_range(0.86, 1.0)
			im.set_pixel(x, y, Color(v, v, v))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _i(x: int, z: int) -> int:
	return z * (NX + 1) + x

func is_flat() -> bool:
	for i in h.size():
		if absf(h[i] - BASE) > 0.01 or paint[i] != GRASS:
			return false
	return true

## True when this square of the sheet has been shaped or painted.
func used(cx: int, cz: int) -> bool:
	if cx < 0 or cz < 0 or cx >= NX or cz >= NZ:
		return false
	for k in [_i(cx, cz), _i(cx + 1, cz), _i(cx + 1, cz + 1), _i(cx, cz + 1)]:
		if absf(h[k] - BASE) > 0.01 or paint[k] != GRASS:
			return true
	return false

## Height of the sculpted ground at a point, or -100 where the land was never touched.
func height_at(x: float, z: float) -> float:
	var cx := int(floor(x))
	var cz := int(floor(z))
	if not used(cx, cz):
		return -100.0
	var fx := x - cx
	var fz := z - cz
	var a := h[_i(cx, cz)]
	var b := h[_i(cx + 1, cz)]
	var c := h[_i(cx + 1, cz + 1)]
	var d := h[_i(cx, cz + 1)]
	if fx >= fz:
		return a + (b - a) * fx + (c - b) * fz
	return a + (c - d) * fx + (d - a) * fz

func normal_at(x: float, z: float) -> Vector3:
	var e := 0.3
	var hx := _soft(x + e, z) - _soft(x - e, z)
	var hz := _soft(x, z + e) - _soft(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()

func _soft(x: float, z: float) -> float:
	var v := height_at(x, z)
	return BASE if v < -50.0 else v

func snow_at(x: float, z: float) -> bool:
	var vx := clampi(int(round(x)), 0, NX)
	var vz := clampi(int(round(z)), 0, NZ)
	return paint[_i(vx, vz)] != GRASS and used(clampi(int(floor(x)), 0, NX - 1), clampi(int(floor(z)), 0, NZ - 1))

## One touch of the brush at a point on the map. amount is how much height to move at the centre.
func brush(mode: String, at: Vector2, radius: float, amount: float) -> bool:
	var changed := false
	var r := int(ceil(radius))
	for vz in range(maxi(0, int(at.y) - r), mini(NZ, int(at.y) + r + 1) + 1):
		for vx in range(maxi(0, int(at.x) - r), mini(NX, int(at.x) + r + 1) + 1):
			var dd := Vector2(vx, vz).distance_to(at)
			if dd > radius:
				continue
			var k := 0.5 + 0.5 * cos(PI * dd / radius)
			var i := _i(vx, vz)
			var was := h[i]
			var pw := paint[i]
			match mode:
				"raise":
					h[i] = minf(HIGH, h[i] + amount * k)
				"dig":
					h[i] = maxf(LOW, h[i] - amount * k)
				"smooth":
					var sum := 0.0
					var n := 0
					for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var q: Vector2i = Vector2i(vx, vz) + o
						if q.x >= 0 and q.y >= 0 and q.x <= NX and q.y <= NZ:
							sum += h[_i(q.x, q.y)]
							n += 1
					h[i] = lerpf(h[i], sum / n, clampf(amount * k, 0.0, 1.0))
				"snow":
					if k > 0.15:
						paint[i] = SNOW
				"grass":
					if k > 0.15:
						paint[i] = GRASS
			if absf(h[i] - was) > 0.0001 or paint[i] != pw:
				changed = true
	if changed:
		dirty = true
	return changed

## Where a ray from the camera meets the land (sculpted or flat floor).
func ray_hit(o: Vector3, d: Vector3) -> Variant:
	d = d.normalized()
	var t := 0.0
	while t < 160.0:
		var p := o + d * t
		if p.x >= 0 and p.z >= 0 and p.x <= NX and p.z <= NZ and p.y <= _soft(p.x, p.z):
			return p
		t += 0.2
	return null

func _col_at(i: int, ny: float) -> Color:
	if paint[i] == TRACK:
		return Color(0.5, 0.74, 0.95)
	if paint[i] == SNOW:
		return Color(0.8, 0.86, 0.95).lerp(Color(0.46, 0.58, 0.8), clampf((0.97 - ny) * 3.2, 0.0, 1.0))
	return Color(0.36, 0.66, 0.26).lerp(Color(0.5, 0.38, 0.26), clampf((0.8 - ny) * 4.0, 0.0, 1.0))

func rebuild() -> void:
	dirty = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var norm := []
	norm.resize(h.size())
	for vz in NZ + 1:
		for vx in NX + 1:
			var l := h[_i(maxi(vx - 1, 0), vz)]
			var r := h[_i(mini(vx + 1, NX), vz)]
			var u := h[_i(vx, maxi(vz - 1, 0))]
			var dn := h[_i(vx, mini(vz + 1, NZ))]
			norm[_i(vx, vz)] = Vector3(l - r, 2.0, u - dn).normalized()
	for cz in NZ:
		for cx in NX:
			if not used(cx, cz):
				continue
			var ids := [_i(cx, cz), _i(cx + 1, cz), _i(cx + 1, cz + 1), _i(cx, cz + 1)]
			var ps := [Vector3(cx, h[ids[0]], cz), Vector3(cx + 1, h[ids[1]], cz), Vector3(cx + 1, h[ids[2]], cz + 1), Vector3(cx, h[ids[3]], cz + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(norm[ids[k]])
				st.set_color(_col_at(ids[k], norm[ids[k]].y))
				st.set_uv(Vector2(ps[k].x, ps[k].z))
				st.add_vertex(ps[k] + Vector3(0, 0.02, 0))
				faces.append(ps[k])
	if faces.is_empty():
		_mi.mesh = null
		_col.shape = null
		return
	var mesh := st.commit()
	_mi.mesh = mesh
	_mi.material_override = _mat
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	_col.shape = sh

func to_data() -> Dictionary:
	var hs := []
	for v in h:
		hs.append(snappedf(v, 0.01))
	return {"nx": NX, "nz": NZ, "h": hs, "p": Array(paint)}

func from_data(d) -> void:
	clear()
	if typeof(d) != TYPE_DICTIONARY or int(d.get("nx", 0)) != NX or int(d.get("nz", 0)) != NZ:
		return
	if typeof(d.get("h")) != TYPE_ARRAY or typeof(d.get("p")) != TYPE_ARRAY:
		return
	var hs: Array = d.get("h", [])
	var ps: Array = d.get("p", [])
	if hs.size() != h.size() or ps.size() != paint.size():
		return
	for i in h.size():
		h[i] = clampf(float(hs[i]), LOW, HIGH)
		paint[i] = clampi(int(ps[i]), GRASS, TRACK)

func snapshot() -> Array:
	return [h.duplicate(), paint.duplicate()]

func restore(s: Array) -> void:
	h = s[0].duplicate()
	paint = s[1].duplicate()
	dirty = true
