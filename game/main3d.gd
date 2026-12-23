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
const CardDefLoader = preload("res://game/data/cards/card_def_loader.gd")
const Ladder = preload("res://game/match/ladder.gd")
const ArenaOpponent = preload("res://game/match/arena_opponent.gd")
const DeckRing = preload("res://game/match/deck_ring.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")
const PerfMeter = preload("res://game/view/debug/perf_meter.gd")

const LOCAL_TEAM := 0
const INTRO := 3.2 # seconds of the opening camera shot
const HUD_IN := .35 # seconds the hand takes to slide in after it
const NEXT_AFTER := 1.5 # seconds the result is shown before a tap goes on
## The deck. Those in READY can be played; the hand marks the others as
## not ready until their 3D unit exists.
const DECK := ["swordsman", "goblin_warrior", "wall_archer", "goblin_knifer",
		"mace_knight", "bone_ogre", "firestorm", "pikeman"]
const READY := ["swordsman", "goblin_warrior", "wall_archer", "goblin_knifer",
		"mace_knight", "bone_ogre", "firestorm", "pikeman"]
## The watch post (watch_post) is out of the game since 2026-12-23. Its rules, 3D
## model and pictures are kept: naming it in both lists brings it back.

var config_overrides: Dictionary = {}
## A MapPool id for tests and recordings ("" = "classic", or the arena's map).
var map_id := ""
## Arena of the ladder (1..). 0 = no ladder: a plain match against the scripted
## demo opponent. When the game itself is started it is read from the save file;
## `-- arena=5` plays that arena without saving.
var arena := 0
var saves := false
## Opening shot before the match. On when the game itself is started.
var intro := false
var _shot := -1.0 # seconds since the shot began, -1 = not playing
var _hidden: Array = []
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
var _can_go_on := false


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if OS.has_feature("web"): # a browser window is shorter than the full screen
		get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	RenderingServer.set_default_clear_color(ViewColors.HUD_BG)
	_pick_arena()
	if map_id == "":
		map_id = Ladder.info(arena)["map"] if arena > 0 else "classic"
	var overrides := MapPool.overrides(map_id)
	overrides["cards"] = ready_cards()
	overrides.merge(config_overrides, true)
	sim = Sim.new(DemoUnits.config(overrides), DemoUnits.SEED)
	Layout.configure(sim.config)
	clock = BattleClock.new()
	clock.name = "BattleClock"
	clock.setup(sim)
	add_child(clock)
	if arena > 0:
		demo_opponent = ArenaOpponent.new(sim, Ladder.info(arena), randi() if saves else arena)
	else:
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
	sim.tick_finished.connect(_on_ground)
	if arena > 0:
		hud.show_arena(arena, Ladder.title(arena))
		sim.tick_finished.connect(_on_tick)
	if get_tree().current_scene == self and PerfMeter.wanted():
		var meter := PerfMeter.new()
		add_child(meter)
		meter.setup(view.vp)
	if intro:
		_start_intro()


func _start_intro() -> void:
	_shot = 0.0
	clock.running = false
	for part in hud.get_children():
		if part != hud.title and part.visible:
			part.hide()
			_hidden.append(part)
	view.intro(0.0)


## Camera first, then the hand slides in and the match starts to run.
func play_intro(delta: float) -> void:
	if _shot < 0.0:
		return
	_shot += delta
	view.intro(_shot / INTRO)
	if _shot < INTRO:
		return
	for part in _hidden:
		part.show()
	_hidden.clear()
	var low := 230.0 * pow(maxf(0.0, 1.0 - (_shot - INTRO) / HUD_IN), 2)
	hud.hand.position.y = low
	hud.mana_bar.position.y = hud.FAN_MANA_Y - HandLayout.mana_y() + low
	if low == 0.0:
		_shot = -1.0
		clock.running = true


func _process(delta: float) -> void:
	play_intro(minf(delta, 0.1))


func _input(event: InputEvent) -> void:
	if _shot >= 0.0 and event is InputEventMouse: # a tap skips the shot
		if event is InputEventMouseButton and event.pressed and _shot < INTRO:
			_shot = INTRO
		get_viewport().set_input_as_handled()


func _on_ground(_tick: int, events: Array) -> void:
	for ev in events:
		if ev["type"] == "tower_destroyed" and ev["kind"] == "side" and ev["team"] != LOCAL_TEAM:
			hud.hand.say("무너진 탑 쪽 적 땅에도 놓을 수 있어요")


static func ready_cards() -> Dictionary:
	var out := {}
	var all := CardDefLoader.load_all(SimConfig.TILE, Layout.TILE_PX)
	for id in READY:
		out[id] = all[id]
	return out


func _pick_arena() -> void:
	if get_tree().current_scene != self:
		return
	intro = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("arena="):
			arena = clampi(arg.substr(6).to_int(), 1, Ladder.top())
			return
	arena = Ladder.load_arena()
	saves = true


func _on_tick(_tick: int, events: Array) -> void:
	for ev in events:
		if ev["type"] != "match_over":
			continue
		var next := Ladder.after(arena, ev["winner"] == LOCAL_TEAM)
		if saves: # at once, so that closing the game does not lose the win
			Ladder.save_arena(next)
		get_tree().create_timer(NEXT_AFTER).timeout.connect(func():
			_can_go_on = true
			hud.show_next(("화면을 누르면 아레나 %d로 올라가요" % next) if next > arena else
					"모든 아레나를 이겼어요! 누르면 한 판 더" if ev["winner"] == LOCAL_TEAM else
					"화면을 누르면 다시 도전해요"))


func _unhandled_input(event: InputEvent) -> void:
	if _can_go_on and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and get_tree().current_scene == self:
		get_tree().reload_current_scene()
