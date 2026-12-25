extends RefCounted
## Auto build: makes a whole stage to play - a beginning, a middle and an end with a mech boss.
## Easy is a straightforward run, Medium has a lot more in it, Hard is narrow, crowded and nasty.
## Every gap and wall is sized so the hero can always clear it.

const LEVELS := ["easy", "medium", "hard"]
const NAMES := {"easy": "Easy", "medium": "Medium", "hard": "Hard"}
const JUMPY := ["gap", "spikes", "burner", "hurdle", "gauntlet", "seesaw", "claw", "cart", "bridge", "tube", "step_up"]
const PITS := ["gap", "cart", "claw", "seesaw", "tube", "bridge"]
const CZ := 16                     # middle line of the path
const SET := {
	"easy": {"legs": [16], "half": 3, "gap": 2, "big": 0.0, "foes": [1, 2], "time": 0,
		"chunks": ["coins", "coins", "boxes", "foes", "foes", "gap", "step_up", "step_down", "spikes", "ice", "pond", "tube", "cart"],
		"pool": ["grub", "grub", "shellback", "flit"], "boss": ["stalker"]},
	"medium": {"legs": [10, 22], "half": 3, "gap": 3, "big": 0.15, "foes": [2, 3], "time": 300,
		"chunks": ["coins", "boxes", "foes", "foes", "gap", "gap", "step_up", "step_down", "spikes", "ice", "hurdle", "cannon", "bridge", "icicles", "snappers", "pond", "tube", "cart", "seesaw", "claw"],
		"pool": ["grub", "shellback", "flit", "scrapbot", "ironcap", "bramble"], "boss": ["charger", "jumper"]},
	"hard": {"legs": [5, 16, 27], "half": 2, "gap": 3, "big": 0.4, "foes": [3, 4], "time": 300,
		"chunks": ["boxes", "foes", "foes", "foes", "gap", "gap", "step_up", "step_down", "spikes", "spikes", "ice", "hurdle", "cannon", "cannon", "bridge", "bridge", "icicles", "snappers", "burner", "gauntlet", "pond", "tube", "cart", "seesaw", "claw"],
		"pool": ["scrapbot", "ironcap", "bramble", "shellback", "flit", "shade", "lobber", "grub"], "boss": ["gunner", "flyer", "jumper", "charger"]},
}

## Lets every piece be written as a left-to-right strip; odd legs are turned round and moved to their own lane.
class Lane:
	var st: Node3D
	var zc := 16
	var flip := false
	var foes := 0
	func real(c: Vector3i) -> Vector3i:
		if flip:
			return Vector3i(47 - c.x, c.y, zc - (c.z - 16))
		return Vector3i(c.x, c.y, zc + (c.z - 16))
	func set_cell(c: Vector3i, d) -> void:
		if d != null and flip and d["p"] in ["slope", "cannon", "boss"] or (d != null and flip and Parts.DEFS[d["p"]].get("enemy", false)):
			d["r"] = (int(d.get("r", 0)) + 2) % 4
		st.set_cell(real(c), d)

static func _floor(st, x0: int, x1: int, h: int, half: int, top := "ground") -> void:
	for x in range(x0, x1 + 1):
		for z in range(CZ - half, CZ + half + 1):
			for y in range(maxi(0, h - 1), h + 1):
				st.set_cell(Vector3i(x, y, z), {"p": top if y == h else "ground", "r": 0})

static func _put(st, c: Vector3i, p: String, extra := {}) -> void:
	var d := {"p": p, "r": 0}
	d.merge(extra, true)
	st.set_cell(c, d)

static func _foe(st, rng: RandomNumberGenerator, cfg: Dictionary, c: Vector3i) -> void:
	if st.foes >= 54:
		return
	st.foes += 1
	var pool: Array = cfg["pool"]
	var p: String = pool[rng.randi() % pool.size()]
	var d := {"p": p, "r": 2}
	if rng.randf() < float(cfg["big"]) and Parts.VARIANTS.has(p):
		d["c"] = "big"
	st.set_cell(c, d)

## Builds the stage. Returns what it made: {"level", "seed", "chunks": [names], "checkpoint": bool, "route": [points to run through], "start"}.
static func build(stage: Node3D, level: String, seed_n: int) -> Dictionary:
	if not SET.has(level):
		level = "easy"
	var cfg: Dictionary = SET[level]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var half: int = cfg["half"]
	var legs: Array = cfg["legs"]
	var made := []
	var spans := []            # [piece, leg, where it starts along the leg, length]
	var route := []
	stage.clear_all()
	stage.rules = {"time": cfg["time"], "need": "goal", "theme": Parts.THEME_LIST[rng.randi() % Parts.THEME_LIST.size()]}
	var st := Lane.new()
	st.st = stage
	var h := 0
	var flagged := false
	var last := ""
	for li in legs.size():
		st.zc = legs[li]
		st.flip = li % 2 == 1
		var final := li == legs.size() - 1
		var x := 6
		if li == 0:
			# --- beginning: a calm start pad with a trail of coins
			_floor(st, 2, 8, h, 3)
			_put(st, Vector3i(3, 1, CZ), "start")
			for cx in range(5, 9):
				_put(st, Vector3i(cx, 1, CZ), "coin")
			x = 9
		# --- middle: random pieces (the one-leg stage gets its checkpoint half way)
		var end_x := 33 if final else 41
		while x < end_x:
			if legs.size() == 1 and not flagged and x >= 19:
				_floor(st, x, x + 1, h, half)
				_put(st, Vector3i(x, h + 1, CZ + 1), "checkpoint")
				flagged = true
				x += 2
				continue
			var names: Array = cfg["chunks"]
			var pick: String = names[rng.randi() % names.size()]
			if pick == last or (pick == "step_up" and h >= 2) or (pick == "step_down" and h <= 0):
				continue
			# after something you have to jump, leave room to land before the next drop
			if last in JUMPY and pick in PITS and end_x - x > 6:
				_floor(st, x, x + 1, h, half)
				x += 2
			var n := _chunk(st, rng, cfg, pick, x, h, half, end_x)
			if n <= 0:
				if end_x - x < 4:
					break
				continue
			if pick == "step_up":
				h += 1
			elif pick == "step_down":
				h -= 1
			made.append(pick)
			spans.append([pick, li, x, n])
			last = pick
			x += n
		if not final:
			# --- turn-around: a wide pad over to the next lane, with a checkpoint flag
			_floor(st, x, 41, h, half)
			var za: int = mini(legs[li], legs[li + 1]) - half
			var zb: int = maxi(legs[li], legs[li + 1]) + half
			var px: Vector3i = st.real(Vector3i(42, 0, CZ))
			var qx: Vector3i = st.real(Vector3i(45, 0, CZ))
			for rx in range(mini(px.x, qx.x), maxi(px.x, qx.x) + 1):
				for rz in range(za, zb + 1):
					for y in range(maxi(0, h - 1), h + 1):
						stage.set_cell(Vector3i(rx, y, rz), {"p": "ground", "r": 0})
			var mx: int = (px.x + qx.x) / 2
			stage.set_cell(Vector3i(mx, h + 1, (legs[li] + legs[li + 1]) / 2), {"p": "checkpoint", "r": 0})
			flagged = true
			route.append(Vector3(mx + 0.5, h + 1, legs[li] + 0.5))
			route.append(Vector3(mx + 0.5, h + 1, legs[li + 1] + 0.5))
		else:
			# --- end: a power-up, then the boss yard with the goal behind the boss
			_floor(st, x, 34, h, half)
			_put(st, Vector3i(33, h + 4, CZ), "box", {"c": ["grow", "ember", "frost"][rng.randi() % 3]})
			_floor(st, 35, 45, h, 4)
			var bosses: Array = cfg["boss"]
			_put(st, Vector3i(40, h + 1, CZ), "boss", {"r": 2, "c": bosses[rng.randi() % bosses.size()]})
			_put(st, Vector3i(44, h + 1, CZ), "goal")
			for cz in [CZ - 4, CZ + 4]:
				_put(st, Vector3i(36, h + 1, cz), "stone")
				_put(st, Vector3i(45, h + 1, cz), "stone")
			if level != "easy":
				_foe(st, rng, cfg, Vector3i(37, h + 1, CZ - 3))
				_foe(st, rng, cfg, Vector3i(37, h + 1, CZ + 3))
			if level == "hard":
				_put(st, Vector3i(45, h + 1, CZ - 2), "cannon", {"r": 2})
				_put(st, Vector3i(45, h + 1, CZ + 2), "cannon", {"r": 2})
			route.append(Vector3(st.real(Vector3i(36, 0, CZ))) + Vector3(0.5, h + 1, 0.5))
			route.append(Vector3(st.real(Vector3i(44, 0, CZ))) + Vector3(0.5, h + 1, 0.5))
	stage.rules["music"] = ["bright", "dream", "robot"][rng.randi() % 3]
	stage.flush()
	return {"level": level, "seed": seed_n, "chunks": made, "checkpoint": flagged, "spans": spans, "route": route, "start": Vector3(3.5, 1, legs[0] + 0.5)}

## One piece of the middle. Its first and last columns are always plain floor. Returns its length (0 = does not fit).
static func _chunk(st, rng: RandomNumberGenerator, cfg: Dictionary, kind: String, x: int, h: int, half: int, end_x: int) -> int:
	var room := end_x - x
	var side := -1 if rng.randf() < 0.5 else 1
	match kind:
		"coins":
			_floor(st, x, x + 3, h, half)
			for i in 4:
				_put(st, Vector3i(x + i, h + 1 + (1 if i == 1 or i == 2 else 0), CZ), "coin")
			return 4
		"boxes":
			_floor(st, x, x + 4, h, half)
			for i in range(1, 4):
				if rng.randf() < 0.5:
					_put(st, Vector3i(x + i, h + 4, CZ), "brick")
				else:
					_put(st, Vector3i(x + i, h + 4, CZ), "box", {"c": ["coin", "coin", "grow", "ember", "frost", "shield", "glide"][rng.randi() % 7]})
			return 5
		"foes":
			_floor(st, x, x + 4, h, half)
			var fr: Array = cfg["foes"]
			var used := {}
			for i in rng.randi_range(fr[0], fr[1]):
				var c := Vector3i(x + rng.randi_range(1, 4), h + 1, CZ + rng.randi_range(-half, half))
				if not used.has(c):
					used[c] = true
					_foe(st, rng, cfg, c)
			return 5
		"gap":
			var g := rng.randi_range(2, int(cfg["gap"]))
			if room < g + 2:
				return 0
			_floor(st, x, x, h, half)
			_floor(st, x + g + 1, x + g + 1, h, half)
			for i in g:
				_put(st, Vector3i(x + 1 + i, h + 3, CZ), "coin")
			return g + 2
		"step_up":
			_floor(st, x, x, h, half)
			_floor(st, x + 1, x + 2, h + 1, half)
			for z in range(CZ - half, CZ + half + 1):
				st.set_cell(Vector3i(x + 1, h + 1, z), {"p": "slope", "r": 0})
			return 3
		"step_down":
			_floor(st, x, x + 1, h - 1, half)
			_put(st, Vector3i(x + 1, h, CZ), "coin")
			return 2
		"spikes":
			var n := 1 if half == 3 and int(cfg["gap"]) == 2 else rng.randi_range(2, int(cfg["gap"]))
			_floor(st, x, x + n + 1, h, half)
			var reach := 1 if n == 1 else half      # easy leaves a way round the sides
			for i in n:
				for z in range(CZ - reach, CZ + reach + 1):
					st.set_cell(Vector3i(x + 1 + i, h, z), {"p": "spikes", "r": 0})
			return n + 2
		"ice":
			_floor(st, x, x, h, half)
			_floor(st, x + 1, x + 4, h, half, "ice")
			_floor(st, x + 5, x + 5, h, half)
			_put(st, Vector3i(x + 2, h + 1, CZ + side), "fcoin")
			if float(cfg["big"]) > 0.0:
				_foe(st, rng, cfg, Vector3i(x + 3, h + 1, CZ - side))
			return 6
		"hurdle":
			_floor(st, x, x + 3, h, half)
			for z in range(CZ - half, CZ + half + 1):
				_put(st, Vector3i(x + 1, h + 1, z), "stone")
			_foe(st, rng, cfg, Vector3i(x + 3, h + 1, CZ + side))
			return 4
		"cannon":
			_floor(st, x, x + 4, h, half)
			_put(st, Vector3i(x + 3, h + 1, CZ + side * half), "cannon", {"r": 2})
			_put(st, Vector3i(x + 1, h + 1, CZ), "coin")
			return 5
		"bridge":
			var n2 := rng.randi_range(4, 5)
			if room < n2 + 2:
				return 0
			_floor(st, x, x, h, half)
			_floor(st, x + n2 + 1, x + n2 + 1, h, half)
			for i in n2:
				for z in range(CZ - 1, CZ + 2):
					st.set_cell(Vector3i(x + 1 + i, h, z), {"p": "falling", "r": 0})
			return n2 + 2
		"icicles":
			_floor(st, x, x + 4, h, half)
			for i in range(1, 4):
				for z in range(CZ - 1, CZ + 2):
					_put(st, Vector3i(x + i, h + 6, z), "stone")
					if rng.randf() < 0.6:
						_put(st, Vector3i(x + i, h + 5, z), "icicle")
			return 5
		"snappers":
			_floor(st, x, x + 4, h, half)
			for z in range(CZ - half, CZ + half + 1):
				if z != CZ and rng.randf() < 0.7:
					_put(st, Vector3i(x + 2, h + 1, z), "snapper")
			return 5
		"tube":
			# a glass tube that shoots you over a wide gap
			if room < 10:
				return 0
			_floor(st, x, x + 1, h, half)
			_floor(st, x + 6, x + 9, h, half)      # room to land: the tube throws you a good way
			for i in range(1, 7):
				_put(st, Vector3i(x + i, h + 1, CZ), "tube")
			return 10
		"cart":
			# a gap with a rail cart riding back and forth in it
			if room < 6:
				return 0
			_floor(st, x, x, h, half)
			_floor(st, x + 4, x + 5, h, half)
			_put(st, Vector3i(x + 1, h, CZ + side), "railcart")
			_put(st, Vector3i(x + 2, h, CZ + side), "rail")
			_put(st, Vector3i(x + 3, h, CZ + side), "rail")
			_put(st, Vector3i(x + 2, h + 2, CZ + side), "coin")
			return 6
		"seesaw":
			# a seesaw on a pillar over a gap
			if room < 8:
				return 0
			_floor(st, x, x, h, half)
			_floor(st, x + 6, x + 7, h, half)
			for y in range(0, h + 1):
				_put(st, Vector3i(x + 3, y, CZ), "stone")
			_put(st, Vector3i(x + 3, h + 1, CZ), "seesaw")
			return 8
		"claw":
			# a gap with a swinging claw to one side: grab it for a big swing, or just jump
			if room < 5:
				return 0
			_floor(st, x, x, h, half)
			_floor(st, x + 4, x + 4, h, half)
			_put(st, Vector3i(x + 2, h + 6, CZ + side), "stone")
			_put(st, Vector3i(x + 2, h + 5, CZ + side), "claw")
			return 5
		"pond":
			# a dip full of water to wade or swim across
			if h < 1 or room < 6:
				return 0
			_floor(st, x, x, h, half)
			_floor(st, x + 5, x + 5, h, half)
			_floor(st, x + 1, x + 4, h - 1, half)
			for i in range(1, 5):
				for z in range(CZ - half, CZ + half + 1):
					st.set_cell(Vector3i(x + i, h, z), {"p": "water", "r": 0})
			_put(st, Vector3i(x + 2, h + 1, CZ), "coin")
			_put(st, Vector3i(x + 3, h + 1, CZ), "coin")
			return 6
		"burner":
			_floor(st, x, x + 2, h, half)
			for z in range(CZ - half, CZ + half + 1):
				st.set_cell(Vector3i(x + 1, h, z), {"p": "burner", "r": 0})
			return 3
		"gauntlet":
			# spikes, a hop, then a crowd
			if room < 8:
				return 0
			_floor(st, x, x + 7, h, half)
			for z in range(CZ - half, CZ + half + 1):
				st.set_cell(Vector3i(x + 1, h, z), {"p": "spikes", "r": 0})
				st.set_cell(Vector3i(x + 4, h, z), {"p": "spikes", "r": 0})
			_foe(st, rng, cfg, Vector3i(x + 2, h + 1, CZ + side))
			_foe(st, rng, cfg, Vector3i(x + 6, h + 1, CZ - side))
			_foe(st, rng, cfg, Vector3i(x + 6, h + 1, CZ + side))
			return 8
	return 0
