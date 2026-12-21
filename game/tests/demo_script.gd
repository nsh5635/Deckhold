extends RefCounted
## DEMO RECORDING ONLY: the short, fast match used for docs/shots and
## docs/video, and the scripted player taps that drive it through the real
## card input (tap a card, then a tile). The top opponent is scripted too
## (OPPONENT, queued straight into the sim like a remote player). Not balance.
## Overrides: full mana, fast regen, side towers at 450 hp, 28 s regular time.

const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const Layout = preload("res://game/view/layout.gd")
const HandLayout = preload("res://game/view/hud/hand_layout.gd")

const NO_PERIODIC_OPPONENT := 1000000
const SELECT_LEAD := 8 # ticks the card stays selected before the tile tap
# Player: [tick, card, tile]. Left lane: swordsman + goblin hold the bridge;
# right lane: a push at the enemy side tower.
const PLAN := [[10, "swordsman", Vector2i(3, 17)], [24, "goblin_warrior", Vector2i(2, 18)],
		[60, "swordsman", Vector2i(14, 17)], [80, "goblin_warrior", Vector2i(15, 18)],
		[150, "swordsman", Vector2i(15, 17)], [200, "swordsman", Vector2i(3, 17)],
		[250, "goblin_warrior", Vector2i(14, 17)], [300, "swordsman", Vector2i(14, 18)],
		[350, "goblin_warrior", Vector2i(4, 17)], [400, "swordsman", Vector2i(15, 17)],
		[450, "swordsman", Vector2i(3, 18)]]
# Opponent (team 1): [tick, card, tile].
const OPPONENT := [[20, "goblin_warrior", Vector2i(3, 10)], [30, "goblin_warrior", Vector2i(2, 9)],
		[70, "goblin_warrior", Vector2i(4, 9)], [120, "goblin_warrior", Vector2i(14, 10)],
		[180, "swordsman", Vector2i(3, 9)], [220, "goblin_warrior", Vector2i(2, 10)],
		[260, "goblin_warrior", Vector2i(15, 9)], [320, "goblin_warrior", Vector2i(3, 10)],
		[380, "goblin_warrior", Vector2i(14, 9)], [430, "goblin_warrior", Vector2i(4, 10)]]


static func overrides() -> Dictionary:
	var ts: Dictionary = DemoUnits.config()["tower_stats"].duplicate(true)
	ts["side"]["hp"] = 450
	return {"mana_start": 10000, "mana_regen_per_tick": 60, "match_ticks": 560,
			"overtime_ticks": 600, "tower_stats": ts}


## Configures a main.tscn instance before it enters the tree.
static func prepare(main) -> void:
	main.config_overrides = overrides()
	main.opponent_period = NO_PERIODIC_OPPONENT


## Call once per display frame before the clock advances.
static func drive(main) -> void:
	var t: int = main.sim.tick
	var input = main.card_input
	for p in PLAN:
		var slot: int = main.deck.hand.find(p[1])
		if t == p[0] - SELECT_LEAD and slot >= 0 and input.selected != slot:
			input.tap(HandLayout.card_rect(slot).get_center())
		elif t == p[0] and input.selected >= 0 and main.deck.card_in(input.selected) == p[1]:
			if not input.tap(Layout.tile_rect(p[2].x, p[2].y).get_center()):
				input.tap(HandLayout.card_rect(input.selected).get_center()) # can't: deselect
	for o in OPPONENT:
		if t == o[0] and not main.get_meta("queued_%d" % t, false):
			main.set_meta("queued_%d" % t, true)
			main.sim.queue_command({"tick": t, "team": 1, "card_id": o[1], "tile_x": o[2].x, "tile_y": o[2].y})
