extends Node2D
## Playable battle demo: sim + 20 Hz clock + battle view + HUD + tap input
## + scripted demo opponent. Wiring only — no rules, no drawing here.

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const ViewColors = preload("res://game/view/view_colors.gd")
const BattleClock = preload("res://game/view/battle_clock.gd")
const BattleView = preload("res://game/view/battle_view.gd")
const HudView = preload("res://game/view/hud/hud_view.gd")
const TapSpawnInput = preload("res://game/input/tap_spawn_input.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")

var sim
var clock: Node
var view: Node2D
var hud: CanvasLayer
var tap_input: Node
var demo_opponent


func _ready() -> void:
	RenderingServer.set_default_clear_color(ViewColors.HUD_BG)
	sim = Sim.new(SimConfig.make({"cards": DemoUnits.cards()}), DemoUnits.SEED)
	clock = BattleClock.new()
	clock.name = "BattleClock"
	clock.setup(sim)
	add_child(clock)
	demo_opponent = DemoOpponent.new(sim)
	clock.before_step.connect(demo_opponent.before_step)
	view = BattleView.new()
	view.name = "BattleView"
	view.setup(sim, clock)
	add_child(view)
	hud = HudView.new()
	hud.name = "Hud"
	hud.setup(sim, clock, "아래쪽 땅을 누르면 검사 소환 (마나 3)")
	add_child(hud)
	tap_input = TapSpawnInput.new()
	tap_input.name = "TapSpawnInput"
	tap_input.setup(sim, Layout.screen_to_tile, 0, "swordsman")
	add_child(tap_input)
