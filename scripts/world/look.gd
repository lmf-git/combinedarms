class_name Look
extends RefCounted
## Everything about how a person looks, as one Dictionary: their build, their
## face, their hair, what they are wearing and carrying, and what has been
## done to them. `random` rolls one; `Pilot.build_look` dresses a figure in
## it; the character screen (`CharacterScreen`) edits one, and the player's
## own is kept (`mine`, `save`).
##
## Every key has a default (`DEFAULT`), so a look that leaves things out --
## one written before a trait was added -- still builds.

const TOPS := ["tee", "shirt", "hoodie", "jacket", "suit", "tank", "dress", "uniform"]
const BOTTOMS := ["trousers", "jeans", "shorts", "skirt", "uniform"]
const SHOES := ["trainers", "boots", "dress", "bare"]
const HATS := ["none", "cap", "beanie", "helmet"]
## Each leg below the knee, each arm below the elbow.
const LEGS := ["leg", "peg", "metal"]
const ARMS := ["arm", "mech", "hook", "no_hand", "stump"]

const SKINS := [Color(0.93, 0.78, 0.68), Color(0.86, 0.68, 0.56), Color(0.76, 0.57, 0.44),
	Color(0.62, 0.45, 0.33), Color(0.48, 0.33, 0.24), Color(0.34, 0.23, 0.17)]
const DEAD_SKINS := [Color(0.56, 0.58, 0.48), Color(0.48, 0.50, 0.40), Color(0.40, 0.40, 0.33),
	Color(0.62, 0.60, 0.52), Color(0.33, 0.33, 0.27), Color(0.52, 0.55, 0.50)]
const EYES := [Color(0.24, 0.15, 0.08), Color(0.36, 0.24, 0.12), Color(0.30, 0.42, 0.55),
	Color(0.32, 0.45, 0.30), Color(0.45, 0.42, 0.30), Color(0.40, 0.44, 0.48)]
const HAIR := [Color(0.08, 0.07, 0.06), Color(0.20, 0.13, 0.08), Color(0.38, 0.24, 0.13),
	Color(0.62, 0.45, 0.24), Color(0.80, 0.68, 0.45), Color(0.50, 0.20, 0.10),
	Color(0.55, 0.55, 0.55), Color(0.85, 0.85, 0.83)]
const CLOTH := [Color(0.62, 0.15, 0.13), Color(0.18, 0.28, 0.50), Color(0.85, 0.85, 0.82),
	Color(0.15, 0.15, 0.16), Color(0.35, 0.40, 0.28), Color(0.55, 0.50, 0.40), Color(0.75, 0.62, 0.20),
	Color(0.40, 0.20, 0.45), Color(0.30, 0.55, 0.60), Color(0.50, 0.50, 0.52)]
const DENIM := [Color(0.20, 0.27, 0.42), Color(0.30, 0.38, 0.55), Color(0.15, 0.16, 0.20)]

const DEFAULT := {
	"female": false, "height": 1.0, "bulk": 1.0, "fat": 0.3, "mus": 0.4, "hunch": 0.0,
	"skin": Color(0.76, 0.57, 0.44), "eyes": Color(0.24, 0.15, 0.08),
	"nose": 1.0, "jaw": 1.0, "brow": 1.0, "cheek": 1.0, "lips": 1.0, "chin": 1.0, "ears": 1.0,
	"brow_thick": 1.0, "hair_style": "short", "hair_col": Color(0.20, 0.13, 0.08), "beard": "none",
	"top": "tee", "top_col": Color(0.18, 0.28, 0.50), "jacket_col": Color(0.15, 0.15, 0.16),
	"bottom": "jeans", "bottom_col": Color(0.20, 0.27, 0.42),
	"shoes": "trainers", "shoe_col": Color(0.85, 0.85, 0.82),
	"tie": false, "tie_col": Color(0.55, 0.10, 0.10), "belt": true, "holster": false, "watch": false,
	"rings": 0, "necklace": false, "earrings": false, "glasses": false, "hat": "none",
	"hat_col": Color(0.15, 0.15, 0.16),
	"leg_l": "leg", "leg_r": "leg", "arm_l": "arm", "arm_r": "arm",
	"dead": false, "seed": 1,
}

## `look` with everything it leaves out filled in.
static func full(look: Dictionary) -> Dictionary:
	var out: Dictionary = DEFAULT.duplicate()
	out.merge(look, true)
	return out

## The face part of a look, as `Anatomy` takes it.
static func face(look: Dictionary) -> Dictionary:
	return {"nose": look["nose"], "jaw": look["jaw"], "brow": look["brow"], "cheek": look["cheek"],
		"lips": look["lips"], "chin": look["chin"], "ears": look["ears"],
		"female": look["female"], "gape": bool(look.get("gape", false))}

static func _pick(r: RandomNumberGenerator, a: Array) -> Variant:
	return a[r.randi() % a.size()]

## Someone, from `seed_n`: the same number is the same person. `dead` for
## one of the dead (grey skin, and more of them missing something).
static func random(seed_n: int, dead := false) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	var fem: bool = r.randf() < 0.45
	var l: Dictionary = DEFAULT.duplicate()
	l["seed"] = seed_n
	l["dead"] = dead
	l["female"] = fem
	l["height"] = r.randf_range(0.90, 1.07) * (0.95 if fem else 1.0)
	l["bulk"] = r.randf_range(0.94, 1.06)
	l["fat"] = r.randf() * r.randf() + (0.15 if r.randf() < 0.3 else 0.0)
	# muscle: a woman, on the whole, carries less of it
	l["mus"] = r.randf_range(0.05, 0.8) * (0.6 if fem else 1.0)
	l["hunch"] = r.randf_range(0.4, 1.0) if r.randf() < 0.06 else 0.0
	l["skin"] = _pick(r, DEAD_SKINS if dead else SKINS)
	l["eyes"] = _pick(r, EYES)
	var f: Dictionary = Anatomy.face_of(r.randi(), fem)
	for k in ["nose", "jaw", "brow", "cheek", "lips", "chin", "ears"]:
		l[k] = f[k]
	l["brow_thick"] = r.randf_range(0.5, 1.6) * (0.7 if fem else 1.0)
	l["hair_col"] = _pick(r, HAIR)
	if fem:
		l["hair_style"] = _pick(r, ["long", "long", "bob", "ponytail", "bun", "curly", "short", "afro"])
		l["beard"] = "none"
	else:
		l["hair_style"] = _pick(r, ["short", "short", "buzz", "side_part", "bald", "balding", "curly",
			"afro", "mohawk", "long"])
		l["beard"] = _pick(r, ["none", "none", "none", "stubble", "stubble", "moustache", "goatee",
			"full", "chinstrap", "handlebar"])
	l["top"] = _pick(r, ["tee", "tee", "shirt", "hoodie", "jacket", "suit", "tank"] + (["dress"] if fem else []))
	l["top_col"] = _pick(r, CLOTH)
	l["jacket_col"] = _pick(r, CLOTH).darkened(0.3)
	l["bottom"] = _pick(r, ["trousers", "jeans", "jeans", "shorts"] + (["skirt"] if fem else []))
	l["bottom_col"] = _pick(r, DENIM) if l["bottom"] == "jeans" else _pick(r, CLOTH).darkened(0.25)
	if l["top"] == "suit":
		l["bottom"] = "trousers"
		l["bottom_col"] = l["jacket_col"]
	l["shoes"] = _pick(r, ["trainers", "trainers", "boots", "dress"] + (["bare"] if dead else []))
	l["shoe_col"] = _pick(r, [Color(0.85, 0.85, 0.82), Color(0.10, 0.09, 0.08), Color(0.35, 0.24, 0.15)])
	l["tie"] = l["top"] == "suit" or (l["top"] == "shirt" and r.randf() < 0.3)
	l["tie_col"] = _pick(r, CLOTH)
	l["belt"] = l["bottom"] in ["trousers", "jeans", "shorts"] and r.randf() < 0.8
	l["holster"] = r.randf() < 0.08
	l["watch"] = r.randf() < 0.4
	l["rings"] = r.randi_range(0, 3) if r.randf() < 0.3 else 0
	l["necklace"] = r.randf() < (0.35 if fem else 0.1)
	l["earrings"] = r.randf() < (0.6 if fem else 0.08)
	l["glasses"] = r.randf() < 0.15
	l["hat"] = _pick(r, ["none", "none", "none", "none", "cap", "beanie"])
	l["hat_col"] = _pick(r, CLOTH)
	# what is missing, and what was put in its place
	var miss: float = 0.30 if dead else 0.04
	for k in ["leg_l", "leg_r"]:
		if r.randf() < miss * 0.4:
			l[k] = _pick(r, ["peg", "metal", "metal"])
	# the dead have lost what they have lost by being bitten (`Zombie.roll`)
	if not dead:
		for k in ["arm_l", "arm_r"]:
			if r.randf() < miss:
				l[k] = _pick(r, ["mech", "hook", "mech", "no_hand"])
	return l

## The player's own look, from the character screen; a fixed one until then.
static var _mine: Dictionary = {}
const SAVE := "user://look.cfg"

static func mine() -> Dictionary:
	if _mine.is_empty():
		var cf := ConfigFile.new()
		if cf.load(SAVE) == OK and cf.has_section_key("look", "data"):
			_mine = full(cf.get_value("look", "data"))
		else:
			_mine = random(4242)
	return _mine

static func save(look: Dictionary) -> void:
	_mine = full(look)
	var cf := ConfigFile.new()
	cf.set_value("look", "data", _mine)
	cf.save(SAVE)
