extends RefCounted
## Ready-made stages: the title playground, the hand-built sample, and a set of checked auto builds dressed up
## with a hero, a look, music and an Under world bonus room.

const Demo = preload("res://scripts/demo.gd")
const AutoBuild = preload("res://scripts/autobuild.gd")

const LIST := [
	{"id": "sample", "name": "Meadow Climb", "tag": "Showcase", "blurb": "The hand-built tour: a bit of everything."},
	{"id": "first", "name": "First Steps", "tag": "Easy", "blurb": "A gentle run with the Runner.", "level": "easy", "seed": 106, "hero": "runner", "theme": "meadow", "music": "bright"},
	{"id": "picnic", "name": "Puff's Picnic", "tag": "Easy", "blurb": "Float over the gaps and swallow what you meet.", "level": "easy", "seed": 100, "hero": "puff", "theme": "snow", "music": "dream"},
	{"id": "circuit", "name": "Bolt's Circuit", "tag": "Medium", "blurb": "Two legs of traps for the arm cannon.", "level": "medium", "seed": 109, "hero": "bolt", "theme": "desert", "music": "robot"},
	{"id": "trial", "name": "Blade's Trial", "tag": "Medium", "blurb": "Cut a path over the lava.", "level": "medium", "seed": 100, "hero": "blade", "theme": "lava", "music": "robot"},
	{"id": "night", "name": "Noct's Night Flight", "tag": "Hard", "blurb": "Three legs in the dark. The bat helps.", "level": "hard", "seed": 109, "hero": "noct", "theme": "night", "music": "dream"},
	{"id": "deep", "name": "Nova's Deep Run", "tag": "Hard", "blurb": "Spin, roll and bomb through the long way round.", "level": "hard", "seed": 105, "hero": "nova", "theme": "desert", "music": "robot"},
]

static func find(id: String) -> Dictionary:
	for e in LIST:
		if e["id"] == id:
			return e
	return {}

## Builds a stage into the grid. Returns the auto build's info (route and so on) when it has one.
static func build(id: String, st: Node3D) -> Dictionary:
	if id == "title":
		_title(st)
		return {}
	var e := find(id)
	if id == "sample" or e.is_empty():
		Demo.build(st)
		st.rules = {"time": 0, "need": "goal", "theme": "meadow", "music": "bright", "hero": "runner"}
		_bonus(st, Vector3i(6, 1, 15))
		st.flush()
		return {}
	var info: Dictionary = AutoBuild.build(st, e["level"], e["seed"])
	st.rules["hero"] = e["hero"]
	st.rules["theme"] = e["theme"]
	st.rules["music"] = e["music"]
	var s: Vector3 = info["start"]
	_bonus(st, Vector3i(int(s.x) + 2, 1, int(s.z) + 2))
	st.flush()
	return info

## A bonus room in the Under world: a blue rift gate beside the start leads to a coin vault and back.
static func _bonus(st: Node3D, gate: Vector3i) -> void:
	var uz: int = st.UNDER_Z
	st.set_cell(gate, {"p": "rift", "r": 0, "c": "A"})
	Demo._fill(st, Vector3i(8, 0, uz + 8), Vector3i(21, 0, uz + 17), "stone")
	for x in range(8, 22):
		for z in [uz + 8, uz + 17]:
			st.set_cell(Vector3i(x, 1, z), {"p": "brick", "r": 0})
	for z in range(uz + 9, uz + 17):
		for x in [8, 21]:
			st.set_cell(Vector3i(x, 1, z), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(10, 1, uz + 12), {"p": "rift", "r": 0, "c": "A"})
	for x in range(13, 19):
		for z in range(uz + 10, uz + 16):
			if (x + z) % 2 == 0:
				st.set_cell(Vector3i(x, 1, z), {"p": "coin", "r": 0})
	st.set_cell(Vector3i(15, 4, uz + 12), {"p": "box", "r": 0, "c": "shield"})
	st.set_cell(Vector3i(16, 4, uz + 13), {"p": "box", "r": 0, "c": "glide"})
	st.set_cell(Vector3i(19, 1, uz + 15), {"p": "grub", "r": 2})
	st.rules["theme2"] = "night"

## The title playground: a small island to run about on before choosing what to do. No goal, nothing that ends it.
static func _title(st: Node3D) -> void:
	st.clear_all()
	st.rules = {"time": 0, "need": "goal", "theme": "meadow", "music": "bright", "hero": "runner", "theme2": "night"}
	Demo._fill(st, Vector3i(6, 0, 6), Vector3i(29, 0, 21), "ground")
	st.set_cell(Vector3i(10, 1, 14), {"p": "start", "r": 0})
	# a little hill with slopes up both sides
	Demo._fill(st, Vector3i(15, 1, 8), Vector3i(18, 1, 11), "ground")
	for z in range(8, 12):
		st.set_cell(Vector3i(14, 1, z), {"p": "slope", "r": 0})
		st.set_cell(Vector3i(19, 1, z), {"p": "slope", "r": 2})
	Demo._fill(st, Vector3i(16, 2, 9), Vector3i(17, 2, 10), "stone")
	st.set_cell(Vector3i(16, 3, 9), {"p": "glide", "r": 0})
	# a row of boxes to bump, and an arc of coins leading to them
	for i in 4:
		st.set_cell(Vector3i(13 + i, 4, 15), {"p": "box" if i % 2 == 0 else "brick", "r": 0, "c": ["coin", "", "grow", ""][i]})
	for i in 6:
		st.set_cell(Vector3i(12 + i, 1 + [0, 1, 1, 1, 1, 0][i], 18), {"p": "coin", "r": 0})
	# steps up to a cloud walk
	for i in 3:
		Demo._fill(st, Vector3i(22 + i, 1, 17), Vector3i(22 + i, 1 + i, 19), "stone")
	for x in range(25, 29):
		st.set_cell(Vector3i(x, 4, 18), {"p": "cloud", "r": 0})
		st.set_cell(Vector3i(x, 5, 18), {"p": "coin", "r": 0})
	# a bouncer, a spring, a pair of pink rift gates and a friendly grub in a pen
	st.set_cell(Vector3i(22, 0, 9), {"p": "bouncer", "r": 0})
	st.set_cell(Vector3i(24, 1, 12), {"p": "spring", "r": 0})
	st.set_cell(Vector3i(8, 1, 8), {"p": "rift", "r": 0, "c": "B"})
	st.set_cell(Vector3i(27, 1, 8), {"p": "rift", "r": 0, "c": "B"})
	Demo._fill(st, Vector3i(8, 1, 18), Vector3i(11, 1, 18), "brick")
	Demo._fill(st, Vector3i(8, 1, 21), Vector3i(11, 1, 21), "brick")
	st.set_cell(Vector3i(7, 1, 19), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(7, 1, 20), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(12, 1, 19), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(12, 1, 20), {"p": "brick", "r": 0})
	st.set_cell(Vector3i(9, 1, 19), {"p": "grub", "r": 0})
	# a seesaw and a pond's worth of ice to slide on
	st.set_cell(Vector3i(20, 1, 13), {"p": "seesaw", "r": 0})
	Demo._fill(st, Vector3i(25, 0, 13), Vector3i(28, 0, 15), "ice")
	st.flush()
