extends Node
## Every part you can place in a stage. One place to add new ones.

const ORDER := ["ground", "slope", "stone", "brick", "box", "ice",
	"coin", "fcoin", "grow", "ember", "grub", "bramble", "start", "goal"]
const CATS := ["Terrain", "Items", "Enemies", "Gizmos"]

const DEFS := {
	"ground": {"name": "Ground", "cat": "Terrain", "solid": true, "pat": 1,
		"col": Color(0.46, 0.31, 0.19), "top": Color(0.24, 0.50, 0.15)},
	"slope": {"name": "Slope", "cat": "Terrain", "solid": true, "pat": 1, "wedge": true,
		"col": Color(0.46, 0.31, 0.19), "top": Color(0.24, 0.50, 0.15)},
	"stone": {"name": "Hard block", "cat": "Terrain", "solid": true, "pat": 2,
		"col": Color(0.50, 0.47, 0.45)},
	"brick": {"name": "Brick", "cat": "Terrain", "solid": true, "pat": 3,
		"col": Color(0.74, 0.36, 0.22), "breaks": true},
	"box": {"name": "Spark box", "cat": "Terrain", "solid": true, "pat": 4,
		"col": Color(0.13, 0.62, 0.66)},
	"ice": {"name": "Ice block", "cat": "Terrain", "solid": true, "pat": 5,
		"col": Color(0.45, 0.74, 0.98), "icy": true, "melts": true, "clear": true},
	"coin": {"name": "Coin", "cat": "Items"},
	"fcoin": {"name": "Frozen coin", "cat": "Items", "solid": true, "pat": 5, "vis": "ice",
		"col": Color(0.45, 0.74, 0.98), "icy": true, "melts": true, "clear": true},
	"grow": {"name": "Growth crystal", "cat": "Items"},
	"ember": {"name": "Ember core", "cat": "Items"},
	"grub": {"name": "Grub", "cat": "Enemies"},
	"bramble": {"name": "Bramble (spiked)", "cat": "Enemies"},
	"start": {"name": "Start pad", "cat": "Gizmos", "single": true},
	"goal": {"name": "Goal beacon", "cat": "Gizmos"},
}
const BOX_ITEMS := ["coin", "grow", "ember"]

func solid(p: String) -> bool:
	return p != "" and DEFS[p].get("solid", false)

func vis(p: String) -> String:
	return DEFS[p].get("vis", p)

func label(p: String) -> String:
	return DEFS[p]["name"]
