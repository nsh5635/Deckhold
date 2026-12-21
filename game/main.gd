extends Node2D
## Playable battle demo: sim + 20 Hz clock + battle view + HUD with a hand
## of cards + tap-to-play input + scripted demo opponent.
## Wiring only — no rules, no drawing here.
## Set `config_overrides` / `opponent_period` / `opponent_pattern` before adding to the tree to
## tune a demo run (screenshots / video use a short, faster match).

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const ViewColors = preload("res://game/view/view_colors.gd")
const BattleClock = preload("res://game/view/battle_clock.gd")
const BattleView = preload("res://game/view/battle_view.gd")
const HudView = preload("res://game/view/hud/hud_view.gd")
const HandLayout = preload("res://game/view/hud/hand_layout.gd")
const ProceduralSpriteProvider = preload("res://game/view/art/procedural_sprite_provider.gd")
const CardPlayInput = preload("res://game/input/card_play_input.gd")
const DeckCycle = preload("res://game/match/deck_cycle.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")

const LOCAL_TEAM := 0

var config_overrides: Dictionary = {}
var opponent_period: int = DemoOpponent.PERIOD
var opponent_pattern: Array = DemoOpponent.PATTERN
var sim
var clock: Node
var view: Node2D
var hud: CanvasLayer
var deck
var card_input: Node
var demo_opponent


func _ready() -> void:
	RenderingServer.set_default_clear_color(ViewColors.HUD_BG)
	sim = Sim.new(DemoUnits.config(config_overrides), DemoUnits.SEED)
	Layout.configure(sim.config)
	clock = BattleClock.new()
	clock.name = "BattleClock"
	clock.setup(sim)
	add_child(clock)
	demo_opponent = DemoOpponent.new(sim, opponent_period, opponent_pattern)
	clock.before_step.connect(demo_opponent.before_step)
	var provider = ProceduralSpriteProvider.new()
	view = BattleView.new()
	view.name = "BattleView"
	view.setup(sim, clock, provider, LOCAL_TEAM)
	add_child(view)
	deck = DeckCycle.new(DemoUnits.DECK)
	card_input = CardPlayInput.new()
	card_input.name = "CardPlayInput"
	card_input.setup(sim, deck, Layout.screen_to_tile, HandLayout.slot_at, LOCAL_TEAM)
	card_input.selection_changed.connect(func(slot): view.deploy_area.active = slot >= 0)
	add_child(card_input)
	hud = HudView.new()
	hud.name = "Hud"
	hud.setup(sim, clock, deck, card_input, provider, LOCAL_TEAM)
	add_child(hud)
