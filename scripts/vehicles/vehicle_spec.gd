class_name VehicleSpec
extends RefCounted
## Every ground vehicle there is, by id: its class, faction, armour, guns,
## stores and how it drives. The data `Tank` builds and runs a vehicle from, as
## `JetSpec` is for aircraft and `WeaponSpec` for what they carry.
##
## Split out of `tank.gd`.

## Each vehicle is its own file under `scripts/vehicles/models/`: its numbers
## and, where it has them, the parts that make it look like itself
## (`details`). This is the table they are found by, in the order the hangar
## lists them.
const MODELS := {
	"m1a2": preload("res://scripts/vehicles/models/m1a2.gd"),
	"t90": preload("res://scripts/vehicles/models/t90.gd"),
	"type99": preload("res://scripts/vehicles/models/type99.gd"),
	"m109": preload("res://scripts/vehicles/models/m109.gd"),
	"msta": preload("res://scripts/vehicles/models/msta.gd"),
	"m270": preload("res://scripts/vehicles/models/m270.gd"),
	"bm30": preload("res://scripts/vehicles/models/bm30.gd"),
	"tel_kalibr": preload("res://scripts/vehicles/models/tel_kalibr.gd"),
	"tel_zircon": preload("res://scripts/vehicles/models/tel_zircon.gd"),
	"tel_fattah": preload("res://scripts/vehicles/models/tel_fattah.gd"),
	"tel_khorram": preload("res://scripts/vehicles/models/tel_khorram.gd"),
	"tel_oreshnik": preload("res://scripts/vehicles/models/tel_oreshnik.gd"),
	"tel_yars": preload("res://scripts/vehicles/models/tel_yars.gd"),
	"tel_df41": preload("res://scripts/vehicles/models/tel_df41.gd"),
	"tel_minuteman": preload("res://scripts/vehicles/models/tel_minuteman.gd"),
	"challenger2": preload("res://scripts/vehicles/models/challenger2.gd"),
	"leclerc": preload("res://scripts/vehicles/models/leclerc.gd"),
	"karrar": preload("res://scripts/vehicles/models/karrar.gd"),
	"as90": preload("res://scripts/vehicles/models/as90.gd"),
	"auf1": preload("res://scripts/vehicles/models/auf1.gd"),
	"plz05": preload("res://scripts/vehicles/models/plz05.gd"),
	"phl03": preload("res://scripts/vehicles/models/phl03.gd"),
	"df21": preload("res://scripts/vehicles/models/df21.gd"),
	"asat_usa": preload("res://scripts/vehicles/models/asat_usa.gd"),
	"asat_ru": preload("res://scripts/vehicles/models/asat_ru.gd"),
	"asat_cn": preload("res://scripts/vehicles/models/asat_cn.gd"),
	"patriot": preload("res://scripts/vehicles/models/patriot.gd"),
	"s400": preload("res://scripts/vehicles/models/s400.gd"),
	"hq9": preload("res://scripts/vehicles/models/hq9.gd"),
	"bavar": preload("res://scripts/vehicles/models/bavar.gd"),
	"skysabre": preload("res://scripts/vehicles/models/skysabre.gd"),
	"sampt": preload("res://scripts/vehicles/models/sampt.gd"),
	"bradley": preload("res://scripts/vehicles/models/bradley.gd"),
	"bmp3": preload("res://scripts/vehicles/models/bmp3.gd"),
	"zbd04": preload("res://scripts/vehicles/models/zbd04.gd"),
	"warrior": preload("res://scripts/vehicles/models/warrior.gd"),
	"vbci": preload("res://scripts/vehicles/models/vbci.gd"),
	"boragh": preload("res://scripts/vehicles/models/boragh.gd"),
	"avenger": preload("res://scripts/vehicles/models/avenger.gd"),
	"shilka": preload("res://scripts/vehicles/models/shilka.gd"),
	"gepard": preload("res://scripts/vehicles/models/gepard.gd"),
	"pgz09": preload("res://scripts/vehicles/models/pgz09.gd"),
	"humvee": preload("res://scripts/vehicles/models/humvee.gd"),
	"jackal": preload("res://scripts/vehicles/models/jackal.gd"),
	"vbl": preload("res://scripts/vehicles/models/vbl.gd"),
	"tigr": preload("res://scripts/vehicles/models/tigr.gd"),
	"mengshi": preload("res://scripts/vehicles/models/mengshi.gd"),
	"quad": preload("res://scripts/vehicles/models/quad.gd"),
	"safir": preload("res://scripts/vehicles/models/safir.gd"),
	"car_saloon": preload("res://scripts/vehicles/models/car_saloon.gd"),
	"car_hatch": preload("res://scripts/vehicles/models/car_hatch.gd"),
	"car_estate": preload("res://scripts/vehicles/models/car_estate.gd"),
	"car_suv": preload("res://scripts/vehicles/models/car_suv.gd"),
	"car_pickup": preload("res://scripts/vehicles/models/car_pickup.gd"),
	"car_van": preload("res://scripts/vehicles/models/car_van.gd"),
	"car_police": preload("res://scripts/vehicles/models/car_police.gd"),
	"car_taxi": preload("res://scripts/vehicles/models/car_taxi.gd"),
	"car_lorry": preload("res://scripts/vehicles/models/car_lorry.gd"),
	"car_tanker": preload("res://scripts/vehicles/models/car_tanker.gd"),
}

## Every ground vehicle by id, gathered from `MODELS`. Read-only.
static var KINDS: Dictionary = _gather()

static func _gather() -> Dictionary:
	var out := {}
	for id in MODELS:
		out[id] = (MODELS[id] as GDScript).get_script_constant_map()["SPEC"]
	return out

static var _details := {}

## The model file's own drawing for vehicle `id`, if it has one.
static func details_of(id: String) -> GDScript:
	if not _details.has(id):
		var sc: GDScript = MODELS.get(id, null)
		var has := false
		if sc != null:
			for md in sc.get_script_method_list():
				if String(md["name"]) == "details":
					has = true
		_details[id] = sc if has else null
	return _details[id]
