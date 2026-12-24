class_name GunVoices
## What each small arm sounds like.
##
## There were seven gunshots for some twenty-five weapons -- every hand gun
## was "pistol", the AK, the SAW and the minigun were the carbine, the SCAR,
## the M2010 and the fifty were "dmr", and the grenade launcher, the mortar
## and the flamethrower went off as a shotgun -- and all seven were the same
## recipe with different numbers in it. Each weapon has its own voice now, made
## of the parts a report really has, weighted the way that round and that
## barrel weight them:
##
##   crack  the bullet's own sonic boom: a sharp N-wave, there only when the
##          round leaves faster than sound -- a 9 mm barely, a .45 not at all,
##          a 5.56 very much
##   blast  the gas out of the muzzle: bright and short from a short barrel,
##          darker and longer from a long one
##   boom   the low end, which is how much powder is burning: a .50 BMG has
##          about thirty times what a 9 mm has
##   body   the knock of the action and the chest, a falling tone
##   mech   the action cycling: a slide, an AK's carrier slamming home
##   tail   what the street hands back, a few reflections and a wash
##
## Each is baked in a few variants so a burst is not one sample repeated.

const VARIANTS := 3

## dur s, crack, blast, bright (noise cutoff), blast decay /s, boom, body Hz,
## tail, tail decay s, mech: [[when s, how loud, ring Hz, how long s]...]
const VOICES := {
	# ---- hand guns
	"pistol": {"dur": 0.45, "crack": 0.15, "blast": 1.0, "bright": 0.75, "decay": 70.0,
		"boom": 0.35, "body": 230.0, "tail": 0.45, "tail_t": 0.22,
		"mech": [[0.050, 0.30, 2400.0, 0.006]]},
	"glock": {"dur": 0.30, "crack": 0.18, "blast": 1.0, "bright": 0.82, "decay": 80.0,
		"boom": 0.28, "body": 255.0, "tail": 0.30, "tail_t": 0.14,
		"mech": [[0.030, 0.28, 2700.0, 0.005]]},
	"m1911": {"dur": 0.50, "crack": 0.0, "blast": 0.95, "bright": 0.52, "decay": 52.0,
		"boom": 0.75, "body": 155.0, "tail": 0.50, "tail_t": 0.26,
		"mech": [[0.060, 0.40, 1900.0, 0.008]]},
	"deagle": {"dur": 0.85, "crack": 0.60, "blast": 1.0, "bright": 0.62, "decay": 38.0,
		"boom": 1.25, "body": 105.0, "tail": 0.80, "tail_t": 0.42,
		"mech": [[0.075, 0.45, 1450.0, 0.011]]},
	"revolver": {"dur": 0.75, "crack": 0.50, "blast": 1.15, "bright": 0.85, "decay": 48.0,
		"boom": 0.85, "body": 140.0, "tail": 0.72, "tail_t": 0.38, "mech": []},
	"makarov": {"dur": 0.38, "crack": 0.0, "blast": 0.85, "bright": 0.60, "decay": 76.0,
		"boom": 0.30, "body": 265.0, "tail": 0.36, "tail_t": 0.18,
		"mech": [[0.045, 0.30, 2500.0, 0.006]]},
	"fiveseven": {"dur": 0.42, "crack": 0.75, "blast": 0.80, "bright": 0.92, "decay": 88.0,
		"boom": 0.20, "body": 300.0, "tail": 0.40, "tail_t": 0.20,
		"mech": [[0.045, 0.26, 2900.0, 0.005]]},
	"qsz92": {"dur": 0.45, "crack": 0.22, "blast": 0.95, "bright": 0.70, "decay": 66.0,
		"boom": 0.36, "body": 215.0, "tail": 0.45, "tail_t": 0.22,
		"mech": [[0.050, 0.30, 2300.0, 0.006]]},
	# ---- shoulder arms
	"carbine": {"dur": 0.50, "crack": 1.0, "blast": 0.90, "bright": 0.80, "decay": 55.0,
		"boom": 0.60, "body": 150.0, "tail": 0.55, "tail_t": 0.28,
		"mech": [[0.040, 0.22, 2000.0, 0.006]]},
	"ak": {"dur": 0.55, "crack": 0.85, "blast": 1.0, "bright": 0.60, "decay": 44.0,
		"boom": 0.95, "body": 110.0, "tail": 0.60, "tail_t": 0.30,
		"mech": [[0.045, 0.45, 1300.0, 0.012]]},
	"scar": {"dur": 0.65, "crack": 1.0, "blast": 1.0, "bright": 0.66, "decay": 40.0,
		"boom": 1.10, "body": 96.0, "tail": 0.70, "tail_t": 0.36,
		"mech": [[0.050, 0.35, 1500.0, 0.010]]},
	"lmg": {"dur": 0.42, "crack": 0.95, "blast": 0.90, "bright": 0.74, "decay": 56.0,
		"boom": 0.70, "body": 135.0, "tail": 0.45, "tail_t": 0.22,
		"mech": [[0.035, 0.35, 1700.0, 0.008]]},
	"smg": {"dur": 0.30, "crack": 0.55, "blast": 0.70, "bright": 0.90, "decay": 86.0,
		"boom": 0.25, "body": 260.0, "tail": 0.30, "tail_t": 0.14,
		"mech": [[0.025, 0.30, 2800.0, 0.005]]},
	"vector": {"dur": 0.30, "crack": 0.0, "blast": 0.80, "bright": 0.55, "decay": 70.0,
		"boom": 0.55, "body": 170.0, "tail": 0.30, "tail_t": 0.14,
		"mech": [[0.020, 0.42, 2100.0, 0.006], [0.034, 0.20, 1600.0, 0.006]]},
	"dmr": {"dur": 0.85, "crack": 1.0, "blast": 1.0, "bright": 0.70, "decay": 38.0,
		"boom": 1.20, "body": 90.0, "tail": 0.85, "tail_t": 0.48,
		"mech": [[0.050, 0.30, 1500.0, 0.010]]},
	"sniper": {"dur": 1.10, "crack": 1.0, "blast": 1.0, "bright": 0.60, "decay": 30.0,
		"boom": 1.50, "body": 75.0, "tail": 1.00, "tail_t": 0.60, "mech": []},
	"fifty": {"dur": 1.40, "crack": 1.0, "blast": 1.0, "bright": 0.45, "decay": 22.0,
		"boom": 2.00, "body": 55.0, "tail": 1.10, "tail_t": 0.75,
		"mech": [[0.060, 0.50, 900.0, 0.020]]},
	"minigun": {"dur": 0.12, "crack": 0.80, "blast": 0.70, "bright": 0.80, "decay": 95.0,
		"boom": 0.50, "body": 160.0, "tail": 0.15, "tail_t": 0.06, "mech": []},
	"shotgun": {"dur": 0.90, "crack": 0.08, "blast": 1.0, "bright": 0.50, "decay": 28.0,
		"boom": 1.60, "body": 80.0, "tail": 0.90, "tail_t": 0.50, "mech": []},
	"aa20": {"dur": 0.50, "crack": 0.08, "blast": 1.0, "bright": 0.55, "decay": 35.0,
		"boom": 1.30, "body": 90.0, "tail": 0.55, "tail_t": 0.26,
		"mech": [[0.040, 0.50, 1200.0, 0.012]]},
	# ---- the older ones (`guns/classic.gd`)
	# A long barrel and a full-power rifle cartridge: the biggest bang a man
	# carries short of the .50, a long roll after it, and no action working
	# (the bolt is worked by hand, and heard then).
	"mosin": {"dur": 1.05, "crack": 1.0, "blast": 1.1, "bright": 0.58, "decay": 30.0,
		"boom": 1.45, "body": 82.0, "tail": 1.0, "tail_t": 0.60, "mech": []},
	"enfield": {"dur": 0.95, "crack": 1.0, "blast": 1.0, "bright": 0.62, "decay": 33.0,
		"boom": 1.30, "body": 88.0, "tail": 0.95, "tail_t": 0.55, "mech": []},
	"svd": {"dur": 0.95, "crack": 1.0, "blast": 1.05, "bright": 0.62, "decay": 34.0,
		"boom": 1.35, "body": 85.0, "tail": 0.90, "tail_t": 0.52,
		"mech": [[0.055, 0.40, 1300.0, 0.012]]},
	# The M16A1: a 20 inch barrel and M193, sharper and lighter than the M4.
	"m16a1": {"dur": 0.48, "crack": 1.0, "blast": 0.85, "bright": 0.88, "decay": 60.0,
		"boom": 0.55, "body": 165.0, "tail": 0.55, "tail_t": 0.28,
		"mech": [[0.038, 0.24, 2200.0, 0.006]]},
	# 7.62 NATO out of a long barrel: the M14, the FAL, the G3 (whose roller
	# bolt slams), and the M60's slower, heavier thud
	"m14": {"dur": 0.75, "crack": 1.0, "blast": 1.05, "bright": 0.64, "decay": 38.0,
		"boom": 1.20, "body": 92.0, "tail": 0.80, "tail_t": 0.44,
		"mech": [[0.050, 0.38, 1350.0, 0.011]]},
	"fal": {"dur": 0.72, "crack": 1.0, "blast": 1.0, "bright": 0.66, "decay": 40.0,
		"boom": 1.15, "body": 95.0, "tail": 0.78, "tail_t": 0.42,
		"mech": [[0.048, 0.36, 1450.0, 0.010]]},
	"g3": {"dur": 0.72, "crack": 1.0, "blast": 1.05, "bright": 0.70, "decay": 40.0,
		"boom": 1.15, "body": 98.0, "tail": 0.78, "tail_t": 0.42,
		"mech": [[0.040, 0.55, 1700.0, 0.008], [0.058, 0.30, 1100.0, 0.010]]},
	"m60": {"dur": 0.62, "crack": 1.0, "blast": 1.0, "bright": 0.60, "decay": 42.0,
		"boom": 1.20, "body": 88.0, "tail": 0.60, "tail_t": 0.32,
		"mech": [[0.048, 0.45, 1100.0, 0.014]]},
	# 7.62x39: deeper than the AK-74, the carrier just as loud
	"ak47": {"dur": 0.60, "crack": 0.80, "blast": 1.05, "bright": 0.55, "decay": 40.0,
		"boom": 1.05, "body": 100.0, "tail": 0.62, "tail_t": 0.32,
		"mech": [[0.046, 0.50, 1200.0, 0.013]]},
	"rpk": {"dur": 0.62, "crack": 0.85, "blast": 1.0, "bright": 0.58, "decay": 40.0,
		"boom": 1.05, "body": 100.0, "tail": 0.60, "tail_t": 0.30,
		"mech": [[0.046, 0.48, 1250.0, 0.013]]},
	# the Uzi's open bolt: a slow, heavy chug under a subsonic 9 mm
	"uzi": {"dur": 0.32, "crack": 0.10, "blast": 0.80, "bright": 0.62, "decay": 70.0,
		"boom": 0.40, "body": 200.0, "tail": 0.32, "tail_t": 0.15,
		"mech": [[0.012, 0.55, 1500.0, 0.010], [0.060, 0.35, 1900.0, 0.006]]},
	"m79": {"kind": "bloop", "dur": 0.55},
	"bow": {"kind": "twang", "dur": 0.40},
	# ---- things that are not a bullet leaving a barrel
	"gl": {"kind": "bloop", "dur": 0.45},
	"mortar": {"kind": "thoomp", "dur": 1.30},
	"flamer": {"kind": "flame", "dur": 0.30},
}

static func has(id: String) -> bool:
	return VOICES.has(id)

## The clip for one shot of weapon `id`: one of its variants, at random.
static func clip_for(id: String) -> String:
	return "gun:%s#%d" % [id, randi() % VARIANTS]

## Every clip, for `Sfx.begin`.
static func all_clips() -> Array:
	var out: Array = []
	for id in VOICES:
		for v in VARIANTS:
			out.append("gun:%s#%d" % [id, v])
	return out

## How the far report ("shot_far") is pitched for this weapon: the heavier
## the round, the lower the thump that carries.
static func far_pitch(id: String) -> float:
	var vc: Dictionary = VOICES.get(id, {})
	return clampf(sqrt(float(vc.get("body", 150.0)) / 150.0), 0.72, 1.3)

## A "gun:<id>#<variant>" clip, as samples.
static func bake(clip: String) -> PackedFloat32Array:
	var body: String = clip.substr(4)
	var hash_at: int = body.find("#")
	var id: String = body.substr(0, hash_at) if hash_at >= 0 else body
	var variant: int = int(body.substr(hash_at + 1)) if hash_at >= 0 else 0
	var vc: Dictionary = VOICES.get(id, VOICES["carbine"])
	var seed_v: int = absi(hash(id)) % 100000 + variant * 7919
	match String(vc.get("kind", "shot")):
		"bloop":
			return _bloop(vc, seed_v)
		"thoomp":
			return _thoomp(vc, seed_v)
		"flame":
			return _flame(vc, seed_v)
		"twang":
			return _twang(vc, seed_v)
	return _report(vc, seed_v)

static func _report(vc: Dictionary, seed_v: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var jit: Callable = func(x: float) -> float: return x * rng.randf_range(0.93, 1.07)
	var rate: float = float(Sfx.RATE)
	var dur: float = jit.call(float(vc["dur"]))
	var n: int = int(rate * dur)
	var crack_amp: float = vc["crack"]
	var blast_amp: float = vc["blast"]
	var decay: float = jit.call(float(vc["decay"]))
	var boom_amp: float = vc["boom"]
	var body_hz: float = jit.call(float(vc["body"]))
	var tail_amp: float = vc["tail"]
	var tail_t: float = jit.call(float(vc["tail_t"]))
	var hi := Sfx._noise(n, clampf(jit.call(float(vc["bright"])), 0.05, 0.98), seed_v, 0.12)
	var snap := Sfx._noise(n, 0.95, seed_v + 1, 0.45)
	var lo := Sfx._noise(n, 0.045, seed_v + 2)
	var wash := Sfx._noise(n, 0.16, seed_v + 3)
	var mech: Array = vc.get("mech", [])
	var clack := PackedFloat32Array()
	if not mech.is_empty():
		clack = Sfx._clicks(mech, dur, seed_v + 5)
	# a few hard surfaces at their own distances, then the wash after them
	var refl: Array = [[rng.randf_range(0.018, 0.030), 0.55], [rng.randf_range(0.040, 0.060), 0.38],
		[rng.randf_range(0.075, 0.110), 0.26]]
	# the N-wave: up, straight down through zero, back: about half a
	# millisecond end to end
	var nw: int = maxi(int(rate * 0.00045), 3)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var secs: float = float(i) / rate
		var v := 0.0
		if crack_amp > 0.0:
			if i < nw:
				v += crack_amp * 1.6 * (1.0 - 2.0 * float(i) / float(nw))
			v += snap[i] * exp(-secs * 260.0) * crack_amp * 0.9
		# the muzzle: a fast attack, so the start is a hit and not a fade-in
		var att: float = clampf(secs / 0.0006, 0.0, 1.0)
		v += hi[i] * exp(-secs * decay) * blast_amp * att
		v += lo[i] * exp(-secs * decay * 0.42) * boom_amp * 2.2 * att
		# the knock, falling in pitch as it dies
		ph += TAU * body_hz * (1.0 + 0.7 * exp(-secs * 40.0)) / rate
		v += sin(ph) * exp(-secs * 30.0) * boom_amp * 0.45
		if not clack.is_empty():
			v += clack[i] * 0.55
		for r in refl:
			var at: float = r[0]
			if secs >= at:
				var s2: float = secs - at
				v += hi[i] * exp(-s2 * decay * 1.2) * blast_amp * float(r[1]) * tail_amp * 0.5
		if secs > 0.03:
			var s3: float = secs - 0.03
			v += wash[i] * exp(-s3 / maxf(tail_t, 0.02)) * tail_amp * 0.30 \
				* clampf(s3 / 0.02, 0.0, 1.0)
		var t: float = float(i) / float(n)
		out[i] = v * (1.0 - pow(t, 5.0))
	return Sfx._norm(out, 0.97)

## A 40 mm grenade going out of a short fat barrel: a hollow pop, low and
## tonal, nothing like a rifle.
static func _bloop(vc: Dictionary, seed_v: int) -> PackedFloat32Array:
	var rate: float = float(Sfx.RATE)
	var n: int = int(rate * float(vc["dur"]))
	var puff := Sfx._noise(n, 0.10, seed_v)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var secs: float = float(i) / rate
		ph += TAU * (95.0 + 140.0 * exp(-secs * 30.0)) / rate
		out[i] = sin(ph) * exp(-secs * 16.0) * 0.9 + puff[i] * exp(-secs * 22.0) * 0.8
	return Sfx._norm(out, 0.85)

## A mortar bomb leaving the tube: a deep cough that thumps in the chest.
static func _thoomp(vc: Dictionary, seed_v: int) -> PackedFloat32Array:
	var rate: float = float(Sfx.RATE)
	var n: int = int(rate * float(vc["dur"]))
	var lo := Sfx._noise(n, 0.035, seed_v)
	var mid := Sfx._noise(n, 0.20, seed_v + 1)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var secs: float = float(i) / rate
		ph += TAU * (42.0 + 50.0 * exp(-secs * 12.0)) / rate
		out[i] = sin(ph) * exp(-secs * 5.5) + lo[i] * exp(-secs * 4.0) * 2.0 \
			+ mid[i] * exp(-secs * 35.0) * 0.5
	return Sfx._norm(out, 0.95)

## A bow loosed: the string slapping forward to rest, a low twang that
## dies fast, and the limbs' thrum after it; the arrow's hiss off the rest.
static func _twang(vc: Dictionary, seed_v: int) -> PackedFloat32Array:
	var rate: float = float(Sfx.RATE)
	var n: int = int(rate * float(vc["dur"]))
	var slap := Sfx._noise(n, 0.30, seed_v)
	var hiss := Sfx._noise(n, 0.85, seed_v + 1, 0.4)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	for i in n:
		var secs: float = float(i) / rate
		# the string's note falls a little as it settles
		ph += TAU * (128.0 + 40.0 * exp(-secs * 25.0)) / rate
		ph2 += TAU * 61.0 / rate
		out[i] = slap[i] * exp(-secs * 140.0) * 1.2 \
			+ (sin(ph) + 0.35 * sin(ph * 2.02) + 0.15 * sin(ph * 3.1)) * exp(-secs * 18.0) * 0.6 \
			+ sin(ph2) * exp(-secs * 9.0) * 0.25 \
			+ hiss[i] * exp(-secs * 30.0) * clampf(secs / 0.01, 0.0, 1.0) * 0.12
	return Sfx._norm(out, 0.7)

## A pulse of burning fuel out of the nozzle: a roar with no bang in it.
static func _flame(vc: Dictionary, seed_v: int) -> PackedFloat32Array:
	var rate: float = float(Sfx.RATE)
	var n: int = int(rate * float(vc["dur"]))
	var roar := Sfx._noise(n, 0.18, seed_v, 0.02)
	var hiss := Sfx._noise(n, 0.70, seed_v + 1, 0.3)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t: float = float(i) / float(n)
		var env: float = clampf(t / 0.15, 0.0, 1.0) * clampf((1.0 - t) / 0.35, 0.0, 1.0)
		out[i] = (roar[i] * 1.0 + hiss[i] * 0.25) * env
	return Sfx._norm(out, 0.7)
