extends RefCounted
## DEMO ONLY: the unit defs, seed and deck of the playable view demo.
## Unit defs come from game/data/units/<id>.json merged with the art's
## timing (unit_def_loader.gd); loaded once and cached.

const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const UnitDefLoader = preload("res://game/data/units/unit_def_loader.gd")
const FileSpriteProvider = preload("res://game/view/art/file_sprite_provider.gd")

const UNIT_IDS := ["swordsman", "goblin_warrior"]
const SEED := 20261221
## 8-card demo deck (hand of 4 + next + 3 waiting), cycled by DeckCycle.
const DECK := ["swordsman", "swordsman", "goblin_warrior", "swordsman",
		"goblin_warrior", "swordsman", "swordsman", "goblin_warrior"]

static var _cards: Dictionary = {}


static func cards() -> Dictionary:
	if _cards.is_empty():
		for id in UNIT_IDS:
			var r: Dictionary = UnitDefLoader.load_unit(id, SimConfig.TILE, Layout.TILE_PX)
			for e in r["errors"]:
				push_error("unit data %s: %s" % [id, e])
			_cards[id] = r["def"]
	return _cards.duplicate(true)


## Sim config used by the demo screen, screenshots and video.
## `extra` overrides config keys (towers are rebuilt from the result).
static func config(extra: Dictionary = {}) -> Dictionary:
	var o := {"cards": cards()}
	for k in extra:
		o[k] = extra[k]
	return SimConfig.make(o)


## File-backed sprites; a facing needs walk + every attack clip to be used.
static func sprite_provider():
	var req := {}
	var c := cards()
	for id in c:
		var names: Array = ["walk"]
		for a in c[id]["attacks"].values():
			names.append(a["clip"])
		req[id] = names
	return FileSpriteProvider.new(req)
