extends RefCounted
## Every tunable number of a match lives here. Integers only.
## Positions are fixed-point: `tile` units = 1 tile. Time is in ticks.

static func defaults() -> Dictionary:
	return {
		"tick_rate": 20,
		"tile": 256,
		"arena_cols": 18,
		"arena_rows": 32,
		# 1-based, inclusive (design-doc numbering).
		"river_rows": [16, 17],
		"bridge_cols": [[3, 4], [15, 16]],
		# Combat
		"sight_range": 1408, # 5 1/2 tiles, centre to centre
		"lock_margin": 256, # target kept until range + 1 tile
		"default_spawn_delay_ticks": 20,
		# Bridges
		"bridge_capture_ticks": 40,
		# Mana (milli-mana)
		"mana_max": 10000,
		"mana_start": 5000,
		"mana_regen_per_tick": 18,
		"mana_bonus_per_bridge_per_tick": 4,
		# Static towers (team 0 = bottom half, team 1 = top half).
		"towers": [
			{"team": 0, "x": 768, "y": 6784, "hp": 2000, "radius": 256},
			{"team": 1, "x": 768, "y": 1408, "hp": 2000, "radius": 256},
		],
		# card_id -> unit def (see validate_unit_def). Filled by the caller.
		"cards": {},
	}


## Returns defaults() with `overrides` applied on top (shallow, deep-copied).
static func make(overrides: Dictionary = {}) -> Dictionary:
	var cfg := defaults()
	for key in overrides:
		cfg[key] = overrides[key]
	return cfg.duplicate(true)


const UNIT_KEYS := ["hp", "damage", "cycle_ticks", "windup_ticks", "range",
		"speed", "radius", "mass"]


## Returns "" when the def is usable, otherwise a reason.
static func validate_unit_def(def: Dictionary) -> String:
	for key in UNIT_KEYS:
		if not def.has(key):
			return "missing key: %s" % key
		if typeof(def[key]) != TYPE_INT:
			return "non-integer value for %s" % key
	if def["windup_ticks"] < 1 or def["windup_ticks"] > def["cycle_ticks"]:
		return "windup_ticks must be in 1..cycle_ticks"
	return ""
