extends Node2D
## Playable battle demo: sim + 20 Hz clock + battle view + HUD with a hand
## of cards + tap-to-play input + scripted demo opponent.
## Wiring only — no rules, no drawing here.
## Set `config_overrides` / `opponent_*` before adding to the tree to
## tune a demo run (screenshots / video use a short, faster match).

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const ViewColors = preload("res://game/view/view_colors.gd")
const BattleClock = preload("res://game/view/battle_clock.gd")
const BattleView = preload("res://game/view3d/battle_view.gd")
const HudView = preload("res://game/view/hud/hud_view.gd")
const HandLayout = preload("res://game/view/hud/hand_layout.gd")
const CardPlayInput = preload("res://game/input/fan_play_input.gd")
const MapPool = preload("res://game/match/map_pool.gd")
const DeckRing = preload("res://game/match/deck_ring.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")

const LOCAL_TEAM := 0
## The first 8 cards with art. Only swordsman and goblin_warrior have a 3D unit
## so far; the hand marks the others as not ready.
const DECK := ["swordsman", "goblin_warrior", "wall_archer", "goblin_knifer",
		"mace_knight", "bone_ogre", "watch_post", "firestorm"]

var config_overrides: Dictionary = {}
## A MapPool id. "" = a random map when the game itself is started, "classic" in
## tests and recordings. Command line: `-- map=three_roads`.
var map_id := ""
var opponent_period: int = DemoOpponent.PERIOD
var opponent_pattern: Array = DemoOpponent.PATTERN
var opponent_cards: Array = DemoOpponent.CARDS
var sim
var clock: Node
var view: BattleView
var hud: CanvasLayer
var deck
var card_input: Node
var demo_opponent


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	RenderingServer.set_default_clear_color(ViewColors.HUD_BG)
	if map_id == "":
		map_id = _pick_map()
	var overrides := MapPool.overrides(map_id)
	overrides.merge(config_overrides, true)
	sim = Sim.new(DemoUnits.config(overrides), DemoUnits.SEED)
	Layout.configure(sim.config)
	clock = BattleClock.new()
	clock.name = "BattleClock"
	clock.setup(sim)
	add_child(clock)
	demo_opponent = DemoOpponent.new(sim, opponent_period,
			MapPool.free_tiles(sim.arena, DemoOpponent.TEAM, opponent_pattern), opponent_cards,
			DeckRing.new(DemoUnits.DECK))
	clock.before_step.connect(demo_opponent.before_step)
	var provider = DemoUnits.sprite_provider()
	view = BattleView.new()
	view.name = "BattleView"
	view.setup(sim, clock)
	add_child(view)
	deck = DeckRing.new(DECK)
	card_input = CardPlayInput.new()
	card_input.name = "CardPlayInput"
	card_input.setup(sim, deck, view.screen_to_tile, HandLayout.slot_at, LOCAL_TEAM)
	card_input.drag_changed.connect(func(slot): view.select(deck.card_in(slot) if slot >= 0 else ""))
	add_child(card_input)
	hud = HudView.new()
	hud.name = "Hud"
	hud.setup(sim, clock, deck, card_input, provider, LOCAL_TEAM)
	add_child(hud)


func _pick_map() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("map=") and arg.substr(4) in MapPool.IDS:
			return arg.substr(4)
	return MapPool.random_id() if get_tree().current_scene == self else "classic"
