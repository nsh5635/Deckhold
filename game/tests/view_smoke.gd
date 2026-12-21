extends SceneTree
## Headless view checks. Exit 0 = pass.
## godot --headless --path . --script res://game/tests/view_smoke.gd
## 1. Attaching the view (+ clock, HUD, card input, demo opponent) never
##    changes sim.state_hash() versus a plain sim fed the same commands.
## 2. On every sim hit tick the attacker shows its attack clip on one of
##    that clip's hit frames (real art or placeholder).
## 3. Every living sim unit has a view; dead ones are removed after blinking.
## 4. Card input: select / deselect, top-half taps ignored, bottom-half tap
##    deploys the selected card next tick and cycles the deck.

const Sim = preload("res://game/sim/sim.gd")
const Layout = preload("res://game/view/layout.gd")
const HandLayout = preload("res://game/view/hud/hand_layout.gd")
const BattleClock = preload("res://game/view/battle_clock.gd")
const BattleView = preload("res://game/view/battle_view.gd")
const HudView = preload("res://game/view/hud/hud_view.gd")
const CardPlayInput = preload("res://game/input/card_play_input.gd")
const DeckCycle = preload("res://game/match/deck_cycle.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")
const SpriteProvider = preload("res://game/view/art/sprite_provider.gd")
const ProceduralSpriteProvider = preload("res://game/view/art/procedural_sprite_provider.gd")

const TICKS := 1200
const FRAME := 1.0 / 60.0
# tick -> [hand slot, tile]
const PLAYER_PLAYS := {5: [0, Vector2i(3, 16)], 150: [2, Vector2i(14, 17)],
		300: [1, Vector2i(2, 16)], 470: [3, Vector2i(9, 18)], 640: [0, Vector2i(3, 15)],
		810: [2, Vector2i(15, 16)]}

var _checks := 0
var _failures: Array[String] = []
var _hit_attackers: Array = []
var _sync_checked := 0
var _played := 0


func _initialize() -> void:
	var plain_hash := _run_plain()
	var viewed_hash := await _run_viewed()
	_check(plain_hash == viewed_hash, "view changed the sim: 0x%08x vs 0x%08x" % [plain_hash, viewed_hash])
	_check(_sync_checked > 10, "too few hit ticks checked for frame sync (%d)" % _sync_checked)
	_check(_played >= 4, "too few cards actually played (%d)" % _played)
	print("    hash 0x%08x, hit-frame sync checked %d times, %d cards played" % [plain_hash,
			_sync_checked, _played])
	print("checks: %d, failures: %d" % [_checks, _failures.size()])
	for f in _failures.slice(0, 20):
		print("  FAIL: " + f)
	print("RESULT: " + ("PASS" if _failures.is_empty() else "FAIL"))
	quit(0 if _failures.is_empty() else 1)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _new_sim():
	return Sim.new(DemoUnits.config(), DemoUnits.SEED)


## Same decisions the card input makes, without any view.
func _run_plain() -> int:
	var sim = _new_sim()
	var deck = DeckCycle.new(DemoUnits.DECK)
	for t in TICKS:
		if PLAYER_PLAYS.has(sim.tick):
			var play: Array = PLAYER_PLAYS[sim.tick]
			var card: String = deck.card_in(play[0])
			if sim.mana_of(0) >= sim.config["cards"][card]["cost"]:
				sim.queue_command({"tick": sim.tick, "team": 0, "card_id": card,
						"tile_x": play[1].x, "tile_y": play[1].y})
				deck.play(play[0])
		var d = DemoOpponent.command_for(sim.tick)
		if d != null:
			sim.queue_command(d)
		sim.step()
	return sim.state_hash()


func _run_viewed() -> int:
	var sim = _new_sim()
	var clock = BattleClock.new()
	clock.setup(sim)
	clock.running = false # driven manually below
	root.add_child(clock)
	var provider = DemoUnits.sprite_provider()
	var view = BattleView.new()
	view.setup(sim, clock, provider, 0)
	view.set_process(false)
	root.add_child(view)
	var deck = DeckCycle.new(DemoUnits.DECK)
	var input = CardPlayInput.new()
	input.setup(sim, deck, Layout.screen_to_tile, HandLayout.slot_at, 0)
	input.selection_changed.connect(func(slot): view.deploy_area.active = slot >= 0)
	root.add_child(input)
	var hud = HudView.new()
	hud.setup(sim, clock, deck, input, provider, 0)
	root.add_child(hud)
	var demo = DemoOpponent.new(sim)
	clock.before_step.connect(demo.before_step)
	sim.tick_finished.connect(_on_tick) # after the view: view handles events first
	await process_frame
	_check_input_basics(sim, input, deck, view)
	clock.running = true
	while sim.tick < TICKS:
		if PLAYER_PLAYS.has(sim.tick):
			_play(sim, input, deck, PLAYER_PLAYS[sim.tick])
		var target_tick: int = sim.tick + 1
		while sim.tick < target_tick: # 3 display frames per tick at 60 fps
			clock.advance(FRAME)
			view.frame_update()
			_verify_hit_frames(view)
			hud.refresh()
	_verify_views(sim, view)
	for i in 30:
		view.frame_update()
	_check(view.unit_view_count() == sim.units().size(),
			"dead views not removed: %d views, %d units" % [view.unit_view_count(), sim.units().size()])
	return sim.state_hash()


func _check_input_basics(sim, input, deck, view) -> void:
	var slot1 := HandLayout.card_rect(1).get_center()
	_check(not input.tap(Layout.tile_rect(3, 18).get_center()), "tile tap without a card was accepted")
	_check(input.tap(slot1) and input.selected == 1, "tapping card 1 should select it")
	_check(view.deploy_area.visible, "deploy outline should show while a card is selected")
	_check(input.tap(slot1) and input.selected == -1, "tapping it again should deselect")
	_check(not view.deploy_area.visible, "deploy outline should hide again")
	input.tap(slot1)
	_check(not input.tap(Layout.tile_rect(3, 5).get_center()), "tap on the enemy half was accepted")
	_check(not input.tap(Vector2(200, Layout.HOME_ZONE_Y + 10)), "tap in the home zone did something")
	_check(input.selected == 1, "a rejected tile tap should keep the selection")
	input.tap(slot1) # deselect again; the scripted plays start from a clean state
	_check(deck.plays == 0 and sim.tick == 0, "basics must not play cards")


func _play(sim, input, deck, play: Array) -> void:
	var slot: int = play[0]
	var card: String = deck.card_in(slot)
	var next: String = deck.next_card()
	var affordable: bool = input.can_afford(card)
	var before: int = sim.tick
	input.tap(HandLayout.card_rect(slot).get_center())
	var ok: bool = input.tap(Layout.tile_rect(play[1].x, play[1].y).get_center())
	_check(ok == affordable, "play at %d: accepted=%s affordable=%s" % [before, ok, affordable])
	if ok:
		_played += 1
		_check(deck.card_in(slot) == next, "slot %d should now hold the old next card" % slot)
		_check(deck.waiting.back() == card, "played card should go to the back")
	else:
		input.tap(HandLayout.card_rect(slot).get_center()) # deselect


func _on_tick(_tick: int, events: Array) -> void:
	for ev in events:
		if ev["type"] == "hit" and ev["attacker"] > 6:
			_hit_attackers.append([ev["attacker"], ev["attack"]])


## Called right after the frame on which a hit tick was processed.
func _verify_hit_frames(view) -> void:
	for pair in _hit_attackers:
		var uv = view.unit_view(pair[0])
		if uv == null or not uv.entity.is_alive() or uv.entity.status != 0:
			continue # died / knocked back on its own hit tick: that clip wins
		_sync_checked += 1
		var p: Dictionary = uv.current_pose()
		var want_clip: String = uv.entity.def["attacks"][pair[1]]["clip"]
		var f: int = p["clip"].frame_at(p["t"])
		_check(p["name"] == want_clip and f in p["clip"].hit_frames \
				and uv.current_texture() == p["clip"].frames[f],
				"unit %d at its %s hit tick shows %s frame %d (hit frames %s)" % [pair[0], pair[1],
				p["name"], f, p["clip"].hit_frames])
	_hit_attackers.clear()


func _verify_views(sim, view) -> void:
	for e in sim.units():
		_check(view.unit_view(e.id) != null, "unit %d has no view" % e.id)
