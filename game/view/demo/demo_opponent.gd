extends RefCounted
## DEMO ONLY — not the AI. Spawns a goblin_warrior for team 1 every PERIOD
## ticks on a fixed tile pattern on the top half. Deterministic: depends only
## on the tick number. Hook `before_step` to the battle clock.

const TEAM := 1
const CARD := "goblin_warrior"
const FIRST_TICK := 40
const PERIOD := 110 # 5.5 s: about the time it takes to regen 2 mana
const PATTERN := [Vector2i(3, 9), Vector2i(14, 11), Vector2i(8, 13), Vector2i(2, 13),
		Vector2i(15, 7), Vector2i(9, 10)]

var _sim


func _init(p_sim) -> void:
	_sim = p_sim


func before_step(next_tick: int) -> void:
	var cmd = command_for(next_tick)
	if cmd != null:
		_sim.queue_command(cmd)


static func command_for(t: int):
	if t < FIRST_TICK or (t - FIRST_TICK) % PERIOD != 0:
		return null
	var tile: Vector2i = PATTERN[((t - FIRST_TICK) / PERIOD) % PATTERN.size()]
	return {"tick": t, "team": TEAM, "card_id": CARD, "tile_x": tile.x, "tile_y": tile.y}
