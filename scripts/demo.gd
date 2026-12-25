extends RefCounted
## "Meadow Climb": the sample stage that loads the first time. An original layout.

static func _fill(st: Node3D, a: Vector3i, b: Vector3i, part: String, extra := {}) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var d := {"p": part, "r": 0}
				d.merge(extra, true)
				st.set_cell(Vector3i(x, y, z), d)

static func flat(st: Node3D) -> void:
	st.clear_all()
	_fill(st, Vector3i(2, 0, 4), Vector3i(25, 0, 21), "ground")
	st.set_cell(Vector3i(4, 1, 12), {"p": "start", "r": 0})
	st.set_cell(Vector3i(22, 1, 12), {"p": "goal", "r": 0})
	st.flush()

static func build(st: Node3D) -> void:
	st.clear_all()
	_fill(st, Vector3i(2, 0, 4), Vector3i(45, 0, 23), "ground")
	st.set_cell(Vector3i(4, 1, 13), {"p": "start", "r": 0})
	for x in range(7, 11):
		st.set_cell(Vector3i(x, 1, 13), {"p": "coin", "r": 0})
	st.set_cell(Vector3i(12, 1, 10), {"p": "grub", "r": 1})
	st.set_cell(Vector3i(9, 4, 9), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(10, 4, 9), {"p": "box", "r": 0, "c": "coin"})
	st.set_cell(Vector3i(11, 4, 9), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(12, 4, 9), {"p": "box", "r": 0, "c": "grow"})
	# two-step hill with ramps
	_fill(st, Vector3i(15, 1, 8), Vector3i(22, 1, 18), "ground")
	_fill(st, Vector3i(14, 1, 11), Vector3i(14, 1, 14), "slope")
	_fill(st, Vector3i(18, 2, 10), Vector3i(22, 2, 16), "ground")
	_fill(st, Vector3i(17, 2, 12), Vector3i(17, 2, 13), "slope")
	# a gentle ramp up the far side of the hill
	for z in [16, 17]:
		st.set_cell(Vector3i(23, 1, z), {"p": "gslope", "r": 2, "c": "hi"})
		st.set_cell(Vector3i(24, 1, z), {"p": "gslope", "r": 2})
	st.set_cell(Vector3i(16, 2, 17), {"p": "bramble", "r": 0})
	for z in range(11, 16):
		st.set_cell(Vector3i(20, 3, z), {"p": "coin", "r": 0})
	_fill(st, Vector3i(21, 3, 10), Vector3i(22, 3, 11), "brick")
	st.set_cell(Vector3i(22, 4, 10), {"p": "coin", "r": 0})
	# ice pond with frozen coins
	_fill(st, Vector3i(25, 0, 6), Vector3i(31, 0, 12), "ice")
	st.set_cell(Vector3i(26, 1, 8), {"p": "fcoin", "r": 0})
	st.set_cell(Vector3i(28, 1, 10), {"p": "fcoin", "r": 0})
	st.set_cell(Vector3i(30, 1, 7), {"p": "fcoin", "r": 0})
	_fill(st, Vector3i(28, 1, 12), Vector3i(29, 2, 12), "ice")
	st.set_cell(Vector3i(25, 4, 15), {"p": "box", "r": 0, "c": "ember"})
	st.set_cell(Vector3i(27, 1, 17), {"p": "grub", "r": 0})
	st.set_cell(Vector3i(31, 1, 19), {"p": "bramble", "r": 0})
	# tower: wall-jump between the pillars, or take the stairs
	_fill(st, Vector3i(34, 1, 14), Vector3i(34, 6, 15), "stone")
	_fill(st, Vector3i(37, 1, 14), Vector3i(37, 6, 15), "stone")
	_fill(st, Vector3i(34, 6, 16), Vector3i(39, 6, 18), "stone")
	for i in 5:
		_fill(st, Vector3i(44 - i, 1, 16), Vector3i(44 - i, 1 + i, 18), "stone")
	_fill(st, Vector3i(39, 1, 16), Vector3i(39, 5, 18), "stone")
	for i in 3:
		st.set_cell(Vector3i(35, 2 + i * 2, 14), {"p": "coin", "r": 0})
	st.set_cell(Vector3i(36, 7, 17), {"p": "goal", "r": 0})
	# rift gate pair: a shortcut from near the start to the far side of the pond
	st.set_cell(Vector3i(6, 1, 7), {"p": "rift", "r": 0, "c": "A"})
	st.set_cell(Vector3i(33, 1, 8), {"p": "rift", "r": 0, "c": "A"})
	# heart key on the hill opens the heart door to a coin room
	st.set_cell(Vector3i(19, 3, 16), {"p": "key", "r": 0, "c": "heart"})
	_fill(st, Vector3i(8, 1, 19), Vector3i(12, 2, 19), "stone")
	_fill(st, Vector3i(8, 1, 22), Vector3i(12, 2, 22), "stone")
	_fill(st, Vector3i(12, 1, 20), Vector3i(12, 2, 21), "stone")
	_fill(st, Vector3i(8, 3, 19), Vector3i(12, 3, 22), "stone")
	_fill(st, Vector3i(8, 1, 20), Vector3i(8, 2, 21), "door", {"c": "heart"})
	_fill(st, Vector3i(10, 1, 20), Vector3i(11, 1, 21), "coin")
	# power switch beside a brick wall, and a power block over the grubs
	st.set_cell(Vector3i(15, 1, 21), {"p": "pswitch", "r": 0})
	_fill(st, Vector3i(17, 1, 20), Vector3i(19, 2, 20), "brick")
	st.set_cell(Vector3i(23, 4, 17), {"p": "powblock", "r": 0})
	# enemies with their own rules, a frost box, a cannon and the mech boss
	st.set_cell(Vector3i(20, 1, 5), {"p": "scrapbot", "r": 0})
	st.set_cell(Vector3i(36, 1, 21), {"p": "ironcap", "r": 0})
	st.set_cell(Vector3i(28, 4, 15), {"p": "box", "r": 0, "c": "frost"})
	st.set_cell(Vector3i(3, 1, 5), {"p": "cannon", "r": 0})
	st.set_cell(Vector3i(41, 1, 7), {"p": "boss", "r": 2})
	# second island, reached over a cloud bridge: the newer blocks
	_fill(st, Vector3i(2, 0, 25), Vector3i(45, 0, 30), "ground")
	_fill(st, Vector3i(5, 0, 24), Vector3i(6, 0, 24), "cloud")
	st.set_cell(Vector3i(10, 3, 27), {"p": "toggle", "r": 0})
	_fill(st, Vector3i(13, 1, 25), Vector3i(13, 2, 30), "tblock", {"c": "red"})
	_fill(st, Vector3i(15, 1, 27), Vector3i(16, 1, 28), "tblock", {"c": "blue"})
	st.set_cell(Vector3i(18, 3, 27), {"p": "hidden", "r": 0})
	_fill(st, Vector3i(20, 0, 25), Vector3i(23, 0, 30), "falling")
	_fill(st, Vector3i(20, 0, 25), Vector3i(23, 0, 26), "spikes")
	_fill(st, Vector3i(20, 0, 29), Vector3i(23, 0, 30), "spikes")
	_fill(st, Vector3i(26, 0, 27), Vector3i(26, 0, 28), "bouncer")
	_fill(st, Vector3i(28, 1, 27), Vector3i(28, 3, 28), "stone")
	_fill(st, Vector3i(30, 0, 27), Vector3i(35, 0, 28), "conveyor")
	st.set_cell(Vector3i(38, 0, 26), {"p": "burner", "r": 0})
	st.set_cell(Vector3i(38, 0, 29), {"p": "burner", "r": 0})
	for x in range(30, 36, 2):
		st.set_cell(Vector3i(x, 1, 27), {"p": "coin", "r": 0})
	st.set_cell(Vector3i(8, 1, 28), {"p": "checkpoint", "r": 0})
	st.set_cell(Vector3i(9, 0, 24), {"p": "railcart", "r": 0})
	_fill(st, Vector3i(10, 0, 24), Vector3i(16, 0, 24), "rail")
	st.set_cell(Vector3i(3, 1, 26), {"p": "blink", "r": 0, "c": "first"})
	st.set_cell(Vector3i(4, 1, 26), {"p": "blink", "r": 0, "c": "second"})
	st.set_cell(Vector3i(11, 3, 29), {"p": "box", "r": 0, "c": "glide"})
	st.set_cell(Vector3i(42, 1, 25), {"p": "boss", "r": 2, "c": "gunner"})
	st.set_cell(Vector3i(17, 3, 29), {"p": "flit", "r": 0, "c": "normal"})
	st.set_cell(Vector3i(11, 1, 26), {"p": "shellback", "r": 1, "c": "normal"})
	st.set_cell(Vector3i(3, 1, 29), {"p": "shade", "r": 0, "c": "normal"})
	st.set_cell(Vector3i(36, 1, 30), {"p": "snapper", "r": 0, "c": "normal"})
	st.set_cell(Vector3i(45, 1, 28), {"p": "lobber", "r": 2, "c": "normal"})
	st.set_cell(Vector3i(18, 1, 25), {"p": "grub", "r": 1, "c": "bigwinged"})
	st.set_cell(Vector3i(24, 1, 26), {"p": "grub", "r": 1, "c": "normal"})
	st.set_cell(Vector3i(24, 2, 26), {"p": "ironcap", "r": 1, "c": "normal"})
	_fill(st, Vector3i(27, 1, 27), Vector3i(27, 3, 27), "ladder")
	st.set_cell(Vector3i(41, 1, 27), {"p": "spring", "r": 0})
	st.set_cell(Vector3i(43, 1, 29), {"p": "updraft", "r": 0})
	st.set_cell(Vector3i(44, 1, 26), {"p": "lift", "r": 0, "c": "up"})
	st.set_cell(Vector3i(40, 1, 30), {"p": "lift", "r": 0, "c": "west"})
	st.flush()

## "Snowslide Peak": a snow mountain shaped with the terrain sheet. You start on the summit and ride the slide down to the goal.
const SLIDE := [Vector2(10, 16), Vector2(18, 8), Vector2(29, 9), Vector2(34, 18), Vector2(27, 25), Vector2(38, 27), Vector2(45.5, 27.5)]

## Along the slide: how far each corner is from the top, as a share of the whole run.
static func _slide_marks() -> Array:
	var acc := [0.0]
	for i in SLIDE.size() - 1:
		acc.append(acc[i] + SLIDE[i].distance_to(SLIDE[i + 1]))
	for i in acc.size():
		acc[i] /= acc[-1]
	return acc

static func slide_height(s: float) -> float:
	return lerpf(12.0, 1.0, clampf(s / 0.9, 0.0, 1.0))      # the last tenth is the flat run-out

static func snow(st: Node3D) -> void:
	st.clear_all()
	st.rules = {"time": 0, "need": "goal", "theme": "snow"}
	_fill(st, Vector3i(1, 0, 1), Vector3i(46, 0, 30), "ground")
	var t: Node3D = st.terrain
	var marks := _slide_marks()
	var top := SLIDE[0] - Vector2(3, 0)
	for vz in t.NZ + 1:
		for vx in t.NX + 1:
			var p := Vector2(vx, vz)
			var near := 1e9
			var near_h := 0.0
			var land: float = clampf(13.6 - 0.62 * maxf(0.0, p.distance_to(top) - 2.5), t.BASE, 12.0)      # the summit
			for i in SLIDE.size() - 1:
				var a: Vector2 = SLIDE[i]
				var b: Vector2 = SLIDE[i + 1]
				var k := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
				var d := p.distance_to(a + (b - a) * k)
				var hh := slide_height(lerpf(marks[i], marks[i + 1], k))
				land = maxf(land, hh + 1.6 - 0.75 * maxf(0.0, d - 3.4))      # the ridge the slide runs along
				if d < near:
					near = d
					near_h = hh
			var v := land
			if near < 2.2:
				v = near_h - 0.5 * (1.0 - pow(near / 2.2, 2.0))       # the trough you ride in
			elif near < 3.4:
				v = near_h + 1.6 * smoothstep(2.2, 3.4, near)       # its banks
			if p.distance_to(top) < 3.0:
				v = 12.0
			t.h[t._i(vx, vz)] = clampf(v, t.BASE, t.HIGH)
			t.paint[t._i(vx, vz)] = t.TRACK if near < 1.7 else t.SNOW
	t.dirty = true
	st.set_cell(Vector3i(int(top.x), 12, int(top.y)), {"p": "start", "r": 0})
	st.set_cell(Vector3i(45, 1, 27), {"p": "goal", "r": 0})
	var n := 0
	for i in SLIDE.size() - 2:
		for j in 4:
			var q: Vector2 = SLIDE[i].lerp(SLIDE[i + 1], (j + 0.5) / 4.0)
			var hh := slide_height(lerpf(marks[i], marks[i + 1], (j + 0.5) / 4.0))
			var c := Vector3i(int(q.x), int(round(hh - 0.5)), int(q.y))
			if not st.cells.has(c):
				st.set_cell(c, {"p": "coin", "r": 0})
				n += 1
	st.set_cell(Vector3i(40, 1, 21), {"p": "grub", "r": 1})
	st.flush()

## A point a little further down the slide than where you are: what a rider steers for.
static func slide_ahead(p: Vector2, lead: float) -> Vector2:
	var best := 1e9
	var bi := 0
	var bk := 0.0
	for i in SLIDE.size() - 1:
		var a: Vector2 = SLIDE[i]
		var b: Vector2 = SLIDE[i + 1]
		var k := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var dd := p.distance_to(a + (b - a) * k)
		if dd < best:
			best = dd
			bi = i
			bk = k
	var left := lead
	var at: Vector2 = SLIDE[bi].lerp(SLIDE[bi + 1], bk)
	while bi < SLIDE.size() - 1:
		var seg: float = at.distance_to(SLIDE[bi + 1])
		if seg >= left:
			return at.move_toward(SLIDE[bi + 1], left)
		left -= seg
		at = SLIDE[bi + 1]
		bi += 1
	return SLIDE[-1]
