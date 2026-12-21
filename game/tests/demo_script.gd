extends RefCounted
## DEMO RECORDING ONLY: the short, fast match used for docs/shots and
## docs/video, and the scripted player taps that drive it through the real
## card input (tap a card, then a tile). Not game balance.
## Overrides: full mana at start, ~2.8x regen, a goblin every 2.25 s from
## the demo opponent, side towers at 700 hp, regular time 24 s.

const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const Layout = preload("res://game/view/layout.gd")
const HandLayout = preload("res://game/view/hud/hand_layout.gd")

const OPPONENT_PERIOD := 45
# Mostly right lane, so the left-lane push reaches the tower while the
# right bridge turns into a crowded defence.
const OPPONENT_PATTERN := [Vector2i(14, 11), Vector2i(15, 10), Vector2i(13, 12),
		Vector2i(15, 12), Vector2i(3, 10), Vector2i(14, 10)]
const SELECT_LEAD := 8 # ticks the card stays selected before the tile tap
# [tick, hand slot, tile]
const PLAN := [[12, 0, Vector2i(3, 16)], [20, 1, Vector2i(4, 16)], [28, 2, Vector2i(2, 17)],
		[80, 0, Vector2i(14, 16)], [130, 3, Vector2i(15, 16)], [175, 2, Vector2i(14, 17)],
		[220, 1, Vector2i(15, 17)], [265, 0, Vector2i(14, 16)], [310, 3, Vector2i(13, 16)],
		[340, 2, Vector2i(15, 16)], [370, 0, Vector2i(14, 17)], [400, 1, Vector2i(15, 17)],
		[440, 3, Vector2i(3, 17)]]


static func overrides() -> Dictionary:
	var ts: Dictionary = DemoUnits.config()["tower_stats"].duplicate(true)
	ts["side"]["hp"] = 700
	return {"mana_start": 10000, "mana_regen_per_tick": 50, "match_ticks": 480,
			"overtime_ticks": 600, "tower_stats": ts}


## Call once per display frame before the clock advances.
static func drive(main) -> void:
	var t: int = main.sim.tick
	var input = main.card_input
	for p in PLAN:
		var slot: int = p[1]
		if t == p[0] - SELECT_LEAD and input.selected != slot:
			input.tap(HandLayout.card_rect(slot).get_center())
		elif t == p[0] and input.selected == slot:
			if not input.tap(Layout.tile_rect(p[2].x, p[2].y).get_center()):
				input.tap(HandLayout.card_rect(slot).get_center()) # can't afford: deselect
