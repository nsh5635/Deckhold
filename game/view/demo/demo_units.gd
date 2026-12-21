extends RefCounted
## DEMO ONLY: placeholder unit defs for the playable view demo (same numbers
## as the sim tests' swordsman/goblin). Real card data will live in game/data.

const SimConfig = preload("res://game/sim/sim_config.gd")

const SWORDSMAN := {"hp": 600, "damage": 80, "cycle_ticks": 24, "windup_ticks": 8,
		"range": 128, "speed": 13, "spawn_delay_ticks": 20, "cost": 3000}
const GOBLIN_WARRIOR := {"hp": 300, "damage": 60, "cycle_ticks": 22, "windup_ticks": 6,
		"range": 96, "speed": 18, "spawn_delay_ticks": 20, "cost": 2000}
const SEED := 20261221
## 8-card demo deck (hand of 4 + next + 3 waiting), cycled by DeckCycle.
const DECK := ["swordsman", "swordsman", "goblin_warrior", "swordsman",
		"goblin_warrior", "goblin_warrior", "swordsman", "goblin_warrior"]


static func cards() -> Dictionary:
	return {"swordsman": SimConfig.with_size(SWORDSMAN, "medium"),
			"goblin_warrior": SimConfig.with_size(GOBLIN_WARRIOR, "medium")} # sprite is as wide as the swordsman


## Sim config used by the demo screen, screenshots and video.
## `extra` overrides config keys (towers are rebuilt from the result).
static func config(extra: Dictionary = {}) -> Dictionary:
	var o := {"cards": cards()}
	for k in extra:
		o[k] = extra[k]
	return SimConfig.make(o)
