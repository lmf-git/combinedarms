class_name Builds
extends Node
## Everything that has been built in survival, kept and shared.
##
## A piece is a small record -- what it is, where, which way, what of and in
## what colour, and whose -- and the world's copy of it is put up in the
## square of the country it stands in (`BuildSet`). The host, alone or
## serving, is the one that says a piece is there: it numbers it, keeps it in
## the save, and says when it has been destroyed -- shot, blown or run down
## until there is too little of it left, or left with nothing under it -- so
## every copy of it everywhere goes at once. A client asks for a piece to be
## put up or taken down and is told the answer (`NetSurvival`).
##
## A piece's owner is a tag made from his identity (`owner_tag`), never the
## identity itself: everybody near a piece is told whose it is.

## The side of a square of the country a `BuildSet` holds.
const CHUNK := 200.0
## How far from himself a man may put something up.
const REACH := 11.0

var world: World = null
var land: ZombieLand = null
## Piece id -> {"id", "k", "p" Vector3, "yaw", "m", "c", "v", "o" owner tag}.
var recs: Dictionary = {}
var sets: Dictionary = {}
var next_id := 1
var _check_t := 0.0

static func owner_tag(token: String) -> String:
	return token.sha256_text().substr(0, 12) if token != "" else ""

static func my_tag() -> String:
	return owner_tag(SurvivalSave.my_token())

## The host decides; everybody else is told.
static func authority() -> bool:
	return not NetLink.mirroring()

static func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))

func _set_for(p: Vector3) -> BuildSet:
	var c := chunk_of(p)
	var have: Variant = sets.get(c)
	if is_instance_valid(have):
		return have
	var bs := BuildSet.new()
	bs.setup_chunk(c)
	world.add_child(bs)
	sets[c] = bs
	return bs

# ------------------------------------------------------------------ records
## A piece as it goes on the wire and into the save.
static func pack(r: Dictionary) -> Dictionary:
	return {"id": int(r["id"]), "k": String(r["k"]), "p": SurvivalSave.vec(r["p"]),
		"yaw": snappedf(float(r.get("yaw", 0.0)), 0.0001), "m": int(r.get("m", 0)),
		"c": int(r.get("c", 0)), "v": int(r.get("v", 0)), "o": String(r.get("o", ""))}

static func unpack(d: Dictionary) -> Dictionary:
	return {"id": int(d.get("id", 0)), "k": String(d.get("k", "")),
		"p": SurvivalSave.unvec(d.get("p"), Vector3.ZERO), "yaw": float(d.get("yaw", 0.0)),
		"m": int(d.get("m", 0)), "c": int(d.get("c", 0)), "v": int(d.get("v", 0)),
		"o": String(d.get("o", ""))}

func save_state() -> Array:
	var out: Array = []
	for id in recs:
		out.append(pack(recs[id]))
	return out

func load_state(list: Array) -> void:
	for d in list:
		if d is Dictionary:
			var r := unpack(d)
			if BuildCatalog.index_of(String(r["k"])) >= 0:
				place(r)
				next_id = maxi(next_id, int(r["id"]) + 1)

# ------------------------------------------------------------------ the world
## Put piece `r` up here. Whether it stood.
func place(r: Dictionary) -> bool:
	var id: int = int(r["id"])
	if recs.has(id):
		return true
	var bs := _set_for(r["p"])
	if not bs.add_piece(r):
		return false
	recs[id] = r
	return true

## Take piece `id` down here: destroyed or taken away (`dust`), or only gone
## out of this client's sight.
func remove(id: int, dust := true) -> void:
	if not recs.has(id):
		return
	var r: Dictionary = recs[id]
	recs.erase(id)
	var bs: Variant = sets.get(chunk_of(r["p"]))
	if is_instance_valid(bs):
		(bs as BuildSet).remove_piece(id, dust)

func clear_all() -> void:
	for c in sets:
		if is_instance_valid(sets[c]):
			(sets[c] as Node).queue_free()
	sets.clear()
	recs.clear()
	next_id = 1

func _exit_tree() -> void:
	# the squares are the world's children, not this one's
	for c in sets:
		if is_instance_valid(sets[c]):
			(sets[c] as Node).queue_free()
	sets.clear()

func count_of(tag: String) -> int:
	var n := 0
	for id in recs:
		if String(recs[id].get("o", "")) == tag:
			n += 1
	return n

## The piece nearest `at`, within `r`, or -1.
func piece_at(at: Vector3, r := 1.8) -> int:
	var best := -1
	var best_d := r
	for id in recs:
		var rec: Dictionary = recs[id]
		var p: Vector3 = rec["p"]
		# measured to the middle of what it is, not to its foot
		var mid: Vector3 = p + Vector3(0, 1.2 if BuildCatalog.is_structure(String(rec["k"])) else 0.6, 0)
		if String(rec["k"]) in ["floor", "foundation"]:
			mid = p + Vector3(0, 0.2, 0)
		var d: float = mid.distance_to(at)
		if d < best_d:
			best_d = d
			best = int(id)
	return best

## The pieces within `r` of `at`: by square, then each.
func ids_near(at: Vector3, r: float) -> Array:
	var out: Array = []
	var c0 := chunk_of(at)
	var span: int = ceili(r / CHUNK)
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var bs: Variant = sets.get(Vector2i(c0.x + dx, c0.y + dz))
			if not is_instance_valid(bs):
				continue
			for id in (bs as BuildSet).made:
				var p: Vector3 = ((bs as BuildSet).made[id]["rec"] as Dictionary)["p"]
				if Vector2(p.x - at.x, p.z - at.z).length() <= r:
					out.append(int(id))
	return out

## Why piece `k` cannot go at `p` turned `yaw`, or "" if it can: in the clear
## of anything standing there already (the grid lets two walls meet at a
## corner and a wall stand on a floor's edge), and not in the water.
func why_not(k: String, p: Vector3, yaw: float) -> String:
	if BuildCatalog.index_of(k) < 0:
		return "nothing called that"
	if Sim.sea_surface(p.x, p.z) > p.y + 0.4:
		return "under water"
	var b := Basis(Vector3.UP, yaw)
	for e in BuildCatalog.outline(k):
		var size: Vector3 = e[0]
		var mid: Vector3 = p + b * (e[1] as Vector3)
		# the middle of it, a little in from its faces
		var r: float = clampf(minf(minf(size.x, size.z), size.y) * 0.35, 0.05, 0.6)
		if Obstacles.hit(mid, r) >= 0:
			return "something is in the way"
	# the same kind of piece in the same place, which `hit` misses for
	# things that are not in the field (a stair's flight)
	for id in recs:
		var rec: Dictionary = recs[id]
		if String(rec["k"]) == k and (rec["p"] as Vector3).distance_to(p) < 0.3 \
				and absf(angle_difference(float(rec["yaw"]), yaw)) < 0.1:
			return "already built"
	return ""

# ------------------------------------------------------------------ the host's
## Every second and a half, on the host: what has been destroyed, and what
## has lost what it stood on, goes -- here and on every screen.
func _process(delta: float) -> void:
	if not authority() or recs.is_empty():
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 1.5
	var down := PackedInt32Array()
	for c in sets:
		var bs: Variant = sets[c]
		if not is_instance_valid(bs):
			continue
		for id in (bs as BuildSet).made:
			if (bs as BuildSet).is_down(int(id)) or not (bs as BuildSet).supported(int(id)):
				down.append(int(id))
	if down.is_empty():
		return
	for id in down:
		remove(id, true)
	if Sim.net != null and Sim.net.active and Sim.net.is_host:
		Sim.net.survival.builds_gone(down)

## Put up `k` at `p`, for the man on this machine: straight away alone or
## hosting, asked of the server otherwise. Returns why not, or "".
func request(k: String, p: Vector3, yaw: float, m: int, c: int, v: int) -> String:
	var why := why_not(k, p, yaw)
	if why != "":
		return why
	if not authority():
		Sim.net.survival.ask_build(k, p, yaw, m, c, v)
		return ""
	if ServerConfig.build_limit > 0 and count_of(my_tag()) >= ServerConfig.build_limit:
		return "you have built as much as you may"
	var r := {"id": next_id, "k": k, "p": p, "yaw": yaw, "m": m, "c": c, "v": v, "o": my_tag()}
	next_id += 1
	if not place(r):
		return "it would not stand there"
	if Sim.net != null and Sim.net.active and Sim.net.is_host:
		Sim.net.survival.builds_added([int(r["id"])])
	return ""

## Take down piece `id`, if it is his.
func request_remove(id: int) -> String:
	if not recs.has(id):
		return "nothing there"
	if String(recs[id].get("o", "")) != my_tag():
		return "that is not yours to take down"
	if not authority():
		Sim.net.survival.ask_unbuild(id)
		return ""
	remove(id, true)
	if Sim.net != null and Sim.net.active and Sim.net.is_host:
		Sim.net.survival.builds_gone(PackedInt32Array([id]))
	return ""
