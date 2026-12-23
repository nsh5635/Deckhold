extends RefCounted
## Builds the sim defs of cards: game/data/cards/cards.json (cost, kind,
## tribe, keywords, effects) on top of the unit def of its body
## (unit_def_loader.gd). Tiles and seconds become fixed-point and ticks here;
## the sim only sees the merged Dictionary (fields: game/sim/card_rules.gd).

const UnitDefLoader = preload("res://game/data/units/unit_def_loader.gd")
const PATH := "res://game/data/cards/cards.json"
const TICKS_PER_SECOND := 20


static func ids() -> Array:
	return UnitDefLoader.read_json(PATH).get("cards", {}).keys()


## {"def": Dictionary, "errors": [String]}
static func load_card(id: String, fx_per_tile: int, px_per_tile: int) -> Dictionary:
	var card: Dictionary = UnitDefLoader.read_json(PATH).get("cards", {}).get(id, {})
	if card.is_empty():
		return {"def": {}, "errors": ["no card data for %s" % id]}
	var out := {"def": {}, "errors": []}
	if card.has("unit"):
		var u: Dictionary = UnitDefLoader.load_unit(card["unit"], fx_per_tile, px_per_tile)
		out["def"] = u["def"]
		out["errors"] = u["errors"]
	var d: Dictionary = out["def"]
	if d.has("cost") and d["cost"] != int(card["cost"]):
		out["errors"].append("%s: unit cost %d differs from the card's %d" % [id, d["cost"], card["cost"]])
	d["cost"] = int(card["cost"])
	d["kind"] = card["kind"]
	for key in ["tribe", "keywords"]:
		if card.has(key):
			d[key] = card[key]
	if card.has("count"):
		d["count"] = int(card["count"])
	if card.has("life_seconds"):
		d["life_ticks"] = int(card["life_seconds"]) * TICKS_PER_SECOND
	for key in ["rally", "aura", "formation", "spell"]:
		if card.has(key):
			d[key] = _effect(card[key], fx_per_tile)
	return out


## Defs of every card (id -> def). Data errors are pushed as errors.
static func load_all(fx_per_tile: int, px_per_tile: int) -> Dictionary:
	var out := {}
	for id in ids():
		var r := load_card(id, fx_per_tile, px_per_tile)
		for e in r["errors"]:
			push_error("card data %s: %s" % [id, e])
		out[id] = r["def"]
	return out


## Numbers to int, radius_tiles to a fixed-point radius.
static func _effect(e: Dictionary, fx_per_tile: int) -> Dictionary:
	var out := {}
	for key in e:
		if key == "radius_tiles":
			out["radius"] = roundi(float(e[key]) * fx_per_tile)
		else:
			out[key] = int(e[key]) if typeof(e[key]) == TYPE_FLOAT else e[key]
	return out
