class_name DragonGenes
extends RefCounted
## Everything that makes one dragon look the way it does: one small number per gene.
## A new part or colour is always added at the END of its list, so dragons that players already own never change.

const BODIES: Array[String] = ["ranger", "titan", "noble", "drake"]
const HORNS: Array[String] = ["sabre", "ram", "stag", "crown", "unicorn", "bull", "spiral", "bolt"]
const WINGS: Array[String] = ["bat", "royal", "feather", "blade", "petal", "crystal"]
const TAILS: Array[String] = ["leaf", "spade", "flame", "mace", "fan", "crystal"]
const CRESTS: Array[String] = ["spikes", "plates", "sail", "mane", "crystals", "none"]
const EARS: Array[String] = ["fin", "long", "frill", "tuft"]
const PATTERNS: Array[String] = ["plain", "stripes", "spots", "runes", "saddle", "patches", "socks", "stars", "bands", "lightning", "freckles", "flames", "scales"]
const MARKS: Array[String] = ["light", "dark", "bright", "glow"]

## name: body, dark side, belly, then the marking colours light, dark, bright and glow.
const SKIN_COLORS := {
	"jade": ["1fb7a6", "0d7f8c", "ffe3a8", "a5f2dc", "0b6672", "ff9a4c", "8dfff0"],
	"gold": ["ffb52e", "d9601c", "fff2cc", "fff0b0", "c4521a", "3f8fe0", "fffbb0"],
	"coal": ["4a4e66", "23243a", "ffb07a", "a9b0cc", "1c1b30", "ff7a2c", "ffb03c"],
	"ruby": ["d8344a", "861a44", "ffd9b9", "ff9a8c", "741238", "ffd04a", "ffe07a"],
	"ice": ["8fd8f5", "3f7fd0", "ffffff", "f4fdff", "3f86d8", "7a6af0", "e4ffff"],
	"leaf": ["6cc23a", "2c7f3e", "fff3b8", "d4f58a", "24743c", "ffd23c", "eaff7a"],
	"plum": ["8d4fd0", "4a2a8e", "ffd9ee", "cfa2ff", "40207c", "ff7ac0", "ff9cf0"],
	"snow": ["eef2fb", "8ea2d6", "ffe4e4", "ffffff", "8a96c4", "f0587c", "9ae8ff"],
	"sand": ["dcb47a", "8f6238", "fff5da", "fff0cc", "8a5630", "2fa6a0", "ffe99a"],
	"ocean": ["2f7de0", "1d3f9c", "d6f3ff", "8fd0ff", "17348a", "ffc93c", "8df4ff"],
	"coral": ["ff7d5c", "b83c4c", "fff0c8", "ffd0a0", "b03048", "7a3fb0", "fff0a0"],
	"rose": ["f27fb8", "a83f8c", "fff0f4", "ffd0e6", "a03a86", "5a5ad8", "fff0ff"],
	"copper": ["bd6a34", "6a2e24", "ffdca4", "f0aa6a", "5c2420", "3fc0a8", "ffc25a"],
	"forest": ["2f8f58", "17504a", "eef0b4", "8fd68a", "124440", "f0a030", "a8ff9a"],
	"mint": ["9fe8c0", "3f9c94", "fffbe0", "ecfff0", "38988c", "ff7f8c", "ffffff"],
	"night": ["3d3a86", "1b1844", "c4c0f6", "8e8ae0", "16123a", "ffd35a", "9ab8ff"],
}
## name: near the arm, at the edge. Also used for the crest, fins and tail tip.
const WING_COLORS := {
	"ember": ["e2431c", "ffc23a"], "sky": ["2f7fd8", "8fe4ff"], "violet": ["5a4bc4", "b892f7"], "cream": ["dcb778", "fff3d0"],
	"crimson": ["a01c44", "ff6a62"], "moss": ["23804e", "a5e060"], "aqua": ["12879a", "7df0d8"], "pink": ["c0408c", "ffaad6"],
	"dusk": ["30306a", "7484d8"], "silver": ["7787b0", "e8f0ff"], "sunset": ["ff7a44", "ffc861"], "honey": ["c98418", "ffe36a"],
}
## name: tip, base.
const HORN_COLORS := {
	"ivory": ["fff0cf", "d99a58"], "frost": ["ffffff", "8ebbe6"], "shadow": ["54426c", "281a3a"], "golden": ["ffe070", "c4701c"],
	"blood": ["ff7a5a", "8a1c38"], "emerald": ["9df0a8", "1f7a5c"], "copper": ["ffc48a", "a84a24"], "sapphire": ["8fc0ff", "2c48a8"],
}
## name: iris, its dark rim.
const EYE_COLORS := {
	"amber": ["ff9d1e", "c4430c"], "blue": ["57d3ff", "1660b8"], "green": ["7be05a", "14704a"], "red": ["ff5a4a", "8e1030"],
	"violet": ["c88cff", "5a2aa8"], "yellow": ["ffe04a", "b87a10"], "pink": ["ff94d0", "b02a78"], "silver": ["d4e2f4", "5a6c94"],
}
## Gene name -> the list it points into.
static var CHOICES := {
	"body": BODIES, "horns": HORNS, "wings": WINGS, "tail": TAILS, "crest": CRESTS, "ears": EARS,
	"pattern": PATTERNS, "mark": MARKS, "skin_color": SKIN_COLORS.keys(), "wing_color": WING_COLORS.keys(),
	"horn_color": HORN_COLORS.keys(), "eye_color": EYE_COLORS.keys(),
}
const NAME_START: Array[String] = ["Zor", "Kai", "Fen", "Bra", "Lu", "Tal", "Vex", "Mir", "Dra", "Sol", "Nyx", "Rok", "Ash", "Fy", "Gal", "Pyr", "Quil", "Ty", "Or", "El"]
const NAME_END: Array[String] = ["ra", "ko", "dor", "mir", "lix", "vyn", "on", "ax", "eo", "is", "gar", "una", "ion", "wen"]

var genes := {}
var name := ""


static func random(rng: RandomNumberGenerator) -> DragonGenes:
	var dragon := DragonGenes.new()
	dragon.name = NAME_START[rng.randi() % NAME_START.size()] + NAME_END[rng.randi() % NAME_END.size()]
	for gene: String in CHOICES:
		dragon.genes[gene] = rng.randi() % CHOICES[gene].size()
	# One dragon in eight is plain, and one in eight glows.
	dragon.genes.pattern = 0 if rng.randf() < 0.125 else rng.randi_range(1, PATTERNS.size() - 1)
	dragon.genes.mark = 3 if rng.randf() < 0.125 else rng.randi_range(0, 2)
	while not dragon.colors_work():
		dragon.genes.wing_color = rng.randi() % WING_COLORS.size()
		dragon.genes.horn_color = rng.randi() % HORN_COLORS.size()
	return dragon


## Wings must stand out from the skin. Purple dragons keep away from the orange wings and yellow horns of a famous one.
func colors_work() -> bool:
	var skin := Color(SKIN_COLORS[choice("skin_color")][0])
	var wing := Color(WING_COLORS[choice("wing_color")][0]).lerp(Color(WING_COLORS[choice("wing_color")][1]), 0.4)
	if Vector3(skin.r - wing.r, skin.g - wing.g, skin.b - wing.b).length() < 0.38:
		return false
	if choice("skin_color") == "plum":
		return choice("wing_color") not in ["ember", "sunset", "honey", "cream"] and choice("horn_color") not in ["ivory", "golden", "copper"]
	return true


func choice(gene: String) -> String:
	return CHOICES[gene][genes[gene]]


## Moves one gene to its next or previous choice.
func step(gene: String, by: int) -> void:
	genes[gene] = posmod(genes[gene] + by, CHOICES[gene].size())


func copy() -> DragonGenes:
	var other := DragonGenes.new()
	other.genes = genes.duplicate()
	other.name = name
	return other


func to_data() -> Dictionary:
	return {"name": name, "genes": genes}


## Reads a saved dragon. Returns null if the data is damaged.
static func from_data(data: Variant) -> DragonGenes:
	if not data is Dictionary or not data.get("genes") is Dictionary:
		return null
	var dragon := DragonGenes.new()
	dragon.name = str(data.get("name", "?")).left(10)
	for gene: String in CHOICES:
		var value: Variant = data.genes.get(gene, 0)
		dragon.genes[gene] = clampi(int(value) if value is float or value is int else 0, 0, CHOICES[gene].size() - 1)
	return dragon
