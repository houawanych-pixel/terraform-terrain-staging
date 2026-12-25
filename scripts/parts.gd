extends Node
## Every part you can place in a stage. One place to add new ones.

const ORDER := ["ground", "slope", "gslope", "stone", "brick", "box", "ice", "powblock",
	"toggle", "tblock", "blink", "hidden", "cloud", "falling", "spikes", "bouncer", "conveyor", "burner", "water", "wall",
	"coin", "fcoin", "grow", "ember", "frost", "glide", "shield", "key",
	"grub", "bramble", "scrapbot", "ironcap", "shellback", "flit", "shade", "snapper", "lobber", "boss",
	"start", "goal", "checkpoint", "rift", "door", "pswitch", "cannon",
	"spring", "lift", "ladder", "updraft", "icicle",
	"seesaw", "claw", "rail", "railcart", "tube"]
const CATS := ["Terrain", "Items", "Enemies", "Gizmos"]
const SUITS := ["heart", "spade", "diamond", "club"]
const SUIT_COL := {"heart": Color(0.88, 0.16, 0.22), "spade": Color(0.30, 0.25, 0.70),
	"diamond": Color(0.95, 0.62, 0.10), "club": Color(0.13, 0.60, 0.30)}
const RIFTS := ["A", "B", "C", "D", "E", "F"]
const RIFT_NAMES := {"A": "blue", "B": "pink", "C": "green", "D": "orange", "E": "red", "F": "violet"}
const RIFT_COL := {"A": Color(0.2, 0.9, 1.0), "B": Color(1.0, 0.3, 0.85), "C": Color(0.6, 1.0, 0.25), "D": Color(1.0, 0.6, 0.15), "E": Color(1.0, 0.2, 0.2), "F": Color(0.7, 0.5, 1.0)}
## Parts that come in kinds; the Turn button steps through them.
const BOSS_TYPES := ["stalker", "charger", "jumper", "gunner", "flyer"]
const THEME_LIST := ["meadow", "desert", "snow", "night", "lava"]
## Wall panel colours: flat and solid, no pictures.
const WALLS := ["grey", "white", "navy", "teal", "green", "sand", "brick", "charcoal"]
const WALL_COL := {"grey": Color(0.62, 0.66, 0.7), "white": Color(0.92, 0.92, 0.88), "navy": Color(0.2, 0.3, 0.5), "teal": Color(0.2, 0.55, 0.58), "green": Color(0.35, 0.55, 0.32), "sand": Color(0.8, 0.7, 0.5), "brick": Color(0.66, 0.3, 0.24), "charcoal": Color(0.2, 0.21, 0.24)}
const LIFT_DIRS := ["east", "south", "west", "north", "up"]
const TOGGLE_COL := {"red": Color(0.86, 0.2, 0.22), "blue": Color(0.2, 0.42, 0.9), "first": Color(0.95, 0.75, 0.15), "second": Color(0.55, 0.3, 0.8)}
const FORMS := ["normal", "big", "winged", "bigwinged"]
const VARIANTS := {"grub": FORMS, "bramble": FORMS, "scrapbot": FORMS, "ironcap": FORMS, "shellback": FORMS, "lobber": ["normal", "big"],
	"flit": ["normal", "big"], "shade": ["normal", "big"], "snapper": ["normal", "big"], "lift": LIFT_DIRS, "tblock": ["red", "blue"], "box": ["coin", "grow", "ember", "frost", "glide", "shield"], "blink": ["first", "second"], "boss": BOSS_TYPES, "door": SUITS, "key": SUITS, "rift": RIFTS, "wall": WALLS}
## Stage rules the builder can set.
const TIMES := [0, 60, 120, 200, 300]
const NEEDS := ["goal", "coins", "enemies"]
const NEED_TEXT := {"goal": "Reach the goal", "coins": "Collect every coin, then reach the goal", "enemies": "Defeat every enemy, then reach the goal"}
## Blocks that turn into moving platforms when set on top of a rail.
const RAIL_BLOCKS := ["ground", "stone", "brick", "ice", "spikes"]
## Heroes to play as. The runner is the rigged model with the full move set; Puff is a round floater that flaps and inhales.
const HEROES := ["runner", "puff", "bolt", "blade", "noct", "veil", "nova"]
const HERO_NAMES := {"runner": "Runner", "puff": "Puff (floats and inhales)", "bolt": "Bolt (blaster arm)", "blade": "Blade (energy sword)",
	"noct": "Noct (dark sword, bat form)", "veil": "Veil (sword that takes enemy powers)", "nova": "Nova (arm cannon, ball form, spin jump)"}
## What makes each hero different. fire: what the Fire button does; dash: crouch + jump while running is a ground dash;
## air_jumps: extra jumps in the air; tint and gear dress the shared rigged model so every hero uses the same motion clips.
const HERO_KITS := {
	"runner": {},
	"puff": {},
	"bolt": {"fire": "blaster", "dash": true, "tint": Color(0.3, 0.55, 1.0), "gear": "gear_blaster"},
	"blade": {"fire": "sword", "dash": true, "air_jumps": 1, "tint": Color(1.0, 0.38, 0.32), "gear": "gear_saber"},
	# backdash: crouch + jump standing still slips backward; bat: hold Jump after the second jump to fly as a bat
	"noct": {"fire": "sword", "air_jumps": 1, "backdash": true, "bat": true, "tint": Color(0.3, 0.28, 0.42), "gear": "gear_sword", "cape": Color(0.13, 0.08, 0.2)},
	# souls: an enemy cut down by the sword gives up its power
	"veil": {"fire": "sword", "air_jumps": 1, "backdash": true, "souls": true, "tint": Color(0.95, 0.97, 1.1), "gear": "gear_sword", "cape": Color(0.9, 0.92, 1.0)},
	# spin: a running jump is a spin that knocks out what it touches; ball: crouch rolls as a ball, Fire drops a bomb
	"nova": {"fire": "blaster", "spin": true, "ball": true, "tint": Color(1.0, 0.55, 0.12), "gear": "gear_blaster"},
}
## What Puff gains by swallowing an enemy it has inhaled: a power number, or "shield".
const SWALLOW := {"grub": 1, "scrapbot": 2, "lobber": 2, "bramble": 3, "snapper": 3, "flit": 4, "shade": 4, "shellback": "shield", "ironcap": "shield"}
const LIMIT_TOTAL := 3000
const LIMIT_ENEMIES := 60

const DEFS := {
	"ground": {"name": "Ground", "cat": "Terrain", "solid": true,
		"col": Color(0.46, 0.31, 0.19), "top": Color(0.19, 0.42, 0.13)},
	"slope": {"name": "Steep slope", "cat": "Terrain", "solid": true, "wedge": true,
		"col": Color(0.46, 0.31, 0.19), "top": Color(0.19, 0.42, 0.13), "note": "drag to draw a ramp"},
	"gslope": {"name": "Gentle slope", "cat": "Terrain", "solid": true, "wedge": true,
		"col": Color(0.46, 0.31, 0.19), "top": Color(0.19, 0.42, 0.13), "note": "drag to draw a ramp"},
	"stone": {"name": "Hard block", "cat": "Terrain", "solid": true, "col": Color(0.50, 0.47, 0.45)},
	"brick": {"name": "Brick", "cat": "Terrain", "solid": true, "col": Color(0.74, 0.36, 0.22), "breaks": true},
	"box": {"name": "Spark box", "cat": "Terrain", "solid": true, "col": Color(0.13, 0.62, 0.66)},
	"ice": {"name": "Ice block", "cat": "Terrain", "solid": true, "col": Color(0.45, 0.74, 0.98),
		"icy": true, "melts": true, "clear": true},
	"powblock": {"name": "Power block", "cat": "Terrain", "solid": true, "col": Color(0.36, 0.20, 0.62)},
	"toggle": {"name": "On/off switch", "cat": "Terrain", "solid": true, "col": Color(0.86, 0.2, 0.22), "note": "hit it to swap red and blue blocks"},
	"tblock": {"name": "Switch block", "cat": "Terrain", "solid": true, "col": Color(0.86, 0.2, 0.22), "note": "red is solid first, blue after the switch"},
	"blink": {"name": "Blink block", "cat": "Terrain", "solid": true, "col": Color(0.95, 0.75, 0.15), "note": "first and second sets trade places every 2 seconds"},
	"tghost": {"name": "Switch block (off)", "cat": "", "clear": true},
	"hidden": {"name": "Hidden block", "cat": "Terrain", "note": "shows up when hit from below"},
	"cloud": {"name": "Cloud block", "cat": "Terrain", "note": "jump up through it, stand on top"},
	"falling": {"name": "Falling block", "cat": "Terrain", "solid": true, "col": Color(0.93, 0.66, 0.18), "note": "drops soon after you stand on it"},
	"spikes": {"name": "Spike block", "cat": "Terrain", "solid": true, "col": Color(0.42, 0.44, 0.5), "hurts": true},
	"bouncer": {"name": "Bounce block", "cat": "Terrain", "solid": true, "col": Color(0.93, 0.4, 0.66), "note": "hold Jump to bounce higher"},
	"conveyor": {"name": "Conveyor", "cat": "Terrain", "solid": true, "col": Color(0.2, 0.21, 0.26), "note": "Turn sets which way it runs"},
	"wall": {"name": "Wall panel", "cat": "Terrain", "solid": true, "clear": true, "pane": true, "col": Color(0.62, 0.66, 0.7), "note": "a thin flat wall for rooms and hallways; panels next to each other join up and close the corners. Type changes the colour"},
	"water": {"name": "Water", "cat": "Terrain", "col": Color(0.15, 0.5, 0.95), "note": "swim in it: tap Jump to stroke up; frost shots freeze it"},
	"burner": {"name": "Burner", "cat": "Terrain", "solid": true, "col": Color(0.36, 0.2, 0.2), "note": "flame comes and goes"},
	"coin": {"name": "Coin", "cat": "Items"},
	"fcoin": {"name": "Frozen coin", "cat": "Items", "solid": true, "col": Color(0.45, 0.74, 0.98),
		"icy": true, "melts": true, "clear": true},
	"grow": {"name": "Growth canister", "cat": "Items"},
	"ember": {"name": "Ember canister", "cat": "Items"},
	"frost": {"name": "Frost canister", "cat": "Items"},
	"glide": {"name": "Glide canister", "cat": "Items", "note": "hold Jump in the air to glide"},
	"shield": {"name": "Shield canister", "cat": "Items", "note": "nothing can hurt you for 12 seconds"},
	"key": {"name": "Key", "cat": "Items"},
	"grub": {"name": "Grub", "cat": "Enemies", "enemy": true},
	"bramble": {"name": "Bramble (spiked)", "cat": "Enemies", "enemy": true, "note": "only a twirl lands on it safely"},
	"scrapbot": {"name": "Scrap bot", "cat": "Enemies", "enemy": true, "note": "rebuilds itself after a stomp or a shot"},
	"ironcap": {"name": "Iron cap", "cat": "Enemies", "enemy": true, "note": "fireproof"},
	"shellback": {"name": "Shellback", "cat": "Enemies", "enemy": true, "note": "stomp it, then kick the shell"},
	"flit": {"name": "Flit (flyer)", "cat": "Enemies", "enemy": true, "note": "flies back and forth at the height you place it"},
	"shade": {"name": "Shade", "cat": "Enemies", "enemy": true, "note": "only moves when your back is turned"},
	"snapper": {"name": "Snapper", "cat": "Enemies", "enemy": true, "note": "pops out of its pot to bite"},
	"lobber": {"name": "Lobber", "cat": "Enemies", "enemy": true, "note": "throws wrenches"},
	"boss": {"name": "Mech boss", "cat": "Enemies", "enemy": true, "note": "three stomps on the head; Type picks the boss"},
	"start": {"name": "Start pad", "cat": "Gizmos", "single": true},
	"goal": {"name": "Goal beacon", "cat": "Gizmos"},
	"rift": {"name": "Rift gate", "cat": "Gizmos", "note": "step in to jump to the other gate of the same colour, in this world or the Under world; Type changes the colour"},
	"door": {"name": "Key door", "cat": "Gizmos", "solid": true, "col": Color(0.3, 0.3, 0.3)},
	"pswitch": {"name": "Power switch", "cat": "Gizmos"},
	"checkpoint": {"name": "Checkpoint flag", "cat": "Gizmos", "note": "you restart here after touching it"},
	"spring": {"name": "Spring", "cat": "Gizmos", "note": "land on it to fly up"},
	"lift": {"name": "Moving lift", "cat": "Gizmos", "note": "Turn picks which way it travels"},
	"ladder": {"name": "Ladder", "cat": "Gizmos", "note": "push the stick to climb, Pound lets go"},
	"updraft": {"name": "Updraft", "cat": "Gizmos", "note": "wind that lifts you five blocks"},
	"icicle": {"name": "Icicle", "cat": "Gizmos", "note": "falls when you walk under it"},
	"seesaw": {"name": "Seesaw", "cat": "Gizmos", "note": "a five-block plank that tips under you; Turn sets which way it runs"},
	"claw": {"name": "Swinging claw", "cat": "Gizmos", "note": "grabs you as it swings, Jump lets go; Turn sets the swing"},
	"rail": {"name": "Rail", "cat": "Gizmos", "note": "lay a line, then put a cart on one end - or set an enemy, item or block on top and it rides"},
	"railcart": {"name": "Rail cart", "cat": "Gizmos", "note": "rides the rail next to it, there and back"},
	"tube": {"name": "Glass tube", "cat": "Gizmos", "note": "walk into one end and shoot out the other"},
	"cannon": {"name": "Cannon", "cat": "Gizmos", "solid": true, "col": Color(0.2, 0.22, 0.27), "note": "Turn aims it"},
}

func solid(p: String) -> bool:
	return p != "" and DEFS[p].get("solid", false)

func opaque_cube(p: String) -> bool:
	return p != "" and DEFS[p].get("solid", false) and not DEFS[p].get("clear", false) and not DEFS[p].get("wedge", false)

func pane(p: String) -> bool:
	return p != "" and DEFS[p].get("pane", false)

func wedge(p: String) -> bool:
	return p != "" and DEFS[p].get("wedge", false)

## Height of a ramp piece at its low and high end (0..1 of a block).
func ramp(p: String, d: Dictionary) -> Vector2:
	if p == "gslope":
		return Vector2(0.5, 1.0) if d.get("c", "") == "hi" else Vector2(0.0, 0.5)
	return Vector2(0.0, 1.0)

func label(p: String) -> String:
	return DEFS[p]["name"]

func variant_label(v: String) -> String:
	if v == "red" or v == "blue" or WALLS.has(v):
		return v
	if BOSS_TYPES.has(v):
		return v + " mech"
	if v == "first" or v == "second":
		return v + " set"
	if FORMS.has(v):
		return {"normal": "normal", "big": "big", "winged": "winged", "bigwinged": "big and winged"}[v]
	if LIFT_DIRS.has(v):
		return "moves up and down" if v == "up" else "moves " + v
	if RIFTS.has(v):
		return RIFT_NAMES[v] + " pair"
	if DEFS.has(v):
		return DEFS[v]["name"]
	return v.capitalize()

func default_variant(p: String) -> String:
	return VARIANTS[p][0] if VARIANTS.has(p) else ""
