extends RefCounted
## Every tunable number of a match lives here. Integers only.
## Positions are fixed-point: `tile` units = 1 tile. Time is in ticks.
## Arena size, river rows, bridges and tower placement are all read from
## here by both the sim and the view; nothing else may hardcode them.

const TILE := 256

## Ground size classes: collision radius (fixed-point) and mass.
const SIZE_CLASSES := {
	"small": {"radius": 115, "mass": 1}, # 9/20 tile
	"medium": {"radius": 192, "mass": 3}, # 3/4 tile (48-dot art)
	"large": {"radius": 288, "mass": 6}, # 1 1/8 tiles
	"huge": {"radius": 384, "mass": 18}, # 1 1/2 tiles
}


static func defaults() -> Dictionary:
	return {
		"tick_rate": 20,
		"tile": TILE,
		"arena_cols": 18,
		"arena_rows": 28,
		# 1-based, inclusive (design-doc numbering). Middle two of 28 rows.
		"river_rows": [14, 15],
		"bridge_cols": [[2, 4], [15, 17]], # 3 tiles wide
		# Combat
		"sight_range": 1408, # 5 1/2 tiles, centre to centre
		"lock_margin": 256, # target kept until range + 1 tile
		"default_spawn_delay_ticks": 20,
		# Collision: pairwise passes per tick (bounded work).
		"separation_iterations": 4,
		# Bridges
		"bridge_capture_ticks": 40,
		# Mana (milli-mana)
		"mana_max": 10000,
		"mana_start": 5000,
		"mana_regen_per_tick": 18,
		"mana_bonus_per_bridge_per_tick": 4,
		# Match clock: regular time, then sudden-death overtime.
		"match_ticks": 3600, # 3:00
		"overtime_ticks": 1200, # 1:00
		# Towers. Footprints are squares of `size` centred on (x, y).
		# Side towers sit on their lane's bridge column, keeps centred in x.
		# Distances are measured from the arena's back edge of that team.
		"tower_layout": {"side_from_back": 1920, "keep_from_back": 1024},
		"tower_stats": {
			"side": {"size": 768, "hp": 1400, "range": 1280, "damage": 50,
					"cycle_ticks": 16, "windup_ticks": 4},
			"keep": {"size": 1024, "hp": 2400, "range": 1280, "damage": 70,
					"cycle_ticks": 20, "windup_ticks": 5},
		},
		# Filled by make() from tower_layout/tower_stats unless overridden.
		"towers": [],
		# card_id -> unit def (see validate_unit_def). Filled by the caller.
		"cards": {},
	}


## Returns defaults() with `overrides` applied on top (shallow, deep-copied).
## When `towers` is not overridden it is rebuilt from the final arena size.
static func make(overrides: Dictionary = {}) -> Dictionary:
	var cfg := defaults()
	for key in overrides:
		cfg[key] = overrides[key]
	if not overrides.has("towers"):
		cfg["towers"] = build_towers(cfg)
	return cfg.duplicate(true)


## Two side towers (one per bridge) and one keep per team, mirrored
## top/bottom. Team 0 = bottom half, team 1 = top half.
## Order: team 0 sides (by lane), team 0 keep, team 1 sides, team 1 keep.
static func build_towers(cfg: Dictionary) -> Array:
	var tile: int = cfg["tile"]
	var w: int = cfg["arena_cols"] * tile
	var h: int = cfg["arena_rows"] * tile
	var lay: Dictionary = cfg["tower_layout"]
	var out: Array = []
	for team in 2:
		var lane := 0
		for pair in cfg["bridge_cols"]:
			var bx: int = ((pair[0] - 1) * tile + pair[1] * tile) / 2
			out.append(_tower(cfg, team, "side", lane, bx, _from_back(team, h, lay["side_from_back"])))
			lane += 1
		out.append(_tower(cfg, team, "keep", -1, w / 2, _from_back(team, h, lay["keep_from_back"])))
	return out


static func _from_back(team: int, h: int, d: int) -> int:
	return h - d if team == 0 else d


static func _tower(cfg: Dictionary, team: int, kind: String, lane: int, x: int, y: int) -> Dictionary:
	var t: Dictionary = cfg["tower_stats"][kind].duplicate()
	t["team"] = team
	t["kind"] = kind
	t["lane"] = lane
	t["x"] = x
	t["y"] = y
	return t


## Copy of `def` with radius and mass taken from a size class.
static func with_size(def: Dictionary, size_class: String) -> Dictionary:
	var d := def.duplicate()
	d["radius"] = SIZE_CLASSES[size_class]["radius"]
	d["mass"] = SIZE_CLASSES[size_class]["mass"]
	d["size_class"] = size_class
	return d


const UNIT_KEYS := ["hp", "range", "speed", "radius", "mass"]
const LEGACY_ATTACK_KEYS := ["damage", "cycle_ticks", "windup_ticks"]


## Returns "" when the def's basic stats are usable, otherwise a reason.
## Defs without "attacks" need the legacy single-attack keys; attack
## patterns themselves are checked by attack_patterns.gd.
static func validate_unit_def(def: Dictionary) -> String:
	var keys: Array = UNIT_KEYS if def.has("attacks") else UNIT_KEYS + LEGACY_ATTACK_KEYS
	for key in keys:
		if not def.has(key):
			return "missing key: %s" % key
		if typeof(def[key]) != TYPE_INT:
			return "non-integer value for %s" % key
	if not def.has("attacks") and (def["windup_ticks"] < 1 or def["windup_ticks"] > def["cycle_ticks"]):
		return "windup_ticks must be in 1..cycle_ticks"
	if def["mass"] < 1 or def["radius"] < 0:
		return "mass must be >= 1 and radius >= 0"
	return ""
