extends RefCounted
## DEMO ONLY: placeholder unit defs for the playable view demo (same numbers
## as the sim tests' swordsman/goblin). Real card data will live in game/data.

const SWORDSMAN := {"hp": 600, "damage": 80, "cycle_ticks": 24, "windup_ticks": 8,
		"range": 128, "speed": 13, "radius": 96, "mass": 6, "spawn_delay_ticks": 20,
		"cost": 3000}
const GOBLIN_WARRIOR := {"hp": 300, "damage": 60, "cycle_ticks": 22, "windup_ticks": 6,
		"range": 96, "speed": 18, "radius": 80, "mass": 3, "spawn_delay_ticks": 20,
		"cost": 2000}
const SEED := 20261221


static func cards() -> Dictionary:
	return {"swordsman": SWORDSMAN.duplicate(), "goblin_warrior": GOBLIN_WARRIOR.duplicate()}
