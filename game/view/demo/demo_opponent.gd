extends RefCounted
## DEMO ONLY — not the AI. Spawns a unit for team 1 every PERIOD ticks on a
## fixed tile pattern on the top half, cycling through CARDS (two goblin
## warriors, then a swordsman). Deterministic: depends only on the tick
## number. Hook `before_step` to the battle clock.

const TEAM := 1
const CARDS := ["goblin_warrior", "goblin_warrior", "swordsman"]
const FIRST_TICK := 40
const PERIOD := 110 # 5.5 s: about the time it takes to regen 2 mana
# Top-half tiles (rows 0..12 of 28), clear of tower footprints.
const PATTERN := [Vector2i(3, 10), Vector2i(14, 11), Vector2i(8, 12), Vector2i(2, 12),
		Vector2i(15, 10), Vector2i(9, 9)]

var _sim
var _period := PERIOD
var _pattern: Array = PATTERN
var _cards: Array = CARDS


## `period` = ticks between units; `pattern` = tiles to cycle through;
## `cards` = units to cycle through (the demo recordings use their own).
func _init(p_sim, period: int = PERIOD, pattern: Array = PATTERN, cards: Array = CARDS) -> void:
	_sim = p_sim
	_period = period
	_pattern = pattern
	_cards = cards


func before_step(next_tick: int) -> void:
	var cmd = command_for(next_tick, _period, _pattern, _cards)
	if cmd != null:
		_sim.queue_command(cmd)


static func command_for(t: int, period: int = PERIOD, pattern: Array = PATTERN, cards: Array = CARDS):
	if t < FIRST_TICK or (t - FIRST_TICK) % period != 0:
		return null
	var n: int = (t - FIRST_TICK) / period
	var tile: Vector2i = pattern[n % pattern.size()]
	return {"tick": t, "team": TEAM, "card_id": cards[n % cards.size()], "tile_x": tile.x, "tile_y": tile.y}
