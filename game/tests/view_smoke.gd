extends SceneTree
## Headless view checks. Exit 0 = pass.
## godot --headless --path . --script res://game/tests/view_smoke.gd
## 1. Attaching the view (+ clock, input, demo opponent) never changes sim.state_hash().
## 2. Attack frame 3 (index HIT_FRAME) is on screen on every sim hit tick.
## 3. Every living sim unit has a view; dead ones are removed after blinking.
## 4. Taps: top half ignored, bottom half queues a command for the next tick.

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const BattleClock = preload("res://game/view/battle_clock.gd")
const BattleView = preload("res://game/view/battle_view.gd")
const HudView = preload("res://game/view/hud/hud_view.gd")
const TapSpawnInput = preload("res://game/input/tap_spawn_input.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")
const SpriteProvider = preload("res://game/view/art/sprite_provider.gd")

const TICKS := 1200
const FRAME := 1.0 / 60.0
const PLAYER_TAPS := {5: Vector2i(3, 18), 150: Vector2i(14, 19), 300: Vector2i(2, 18),
		470: Vector2i(9, 20), 640: Vector2i(3, 17), 810: Vector2i(15, 18)}

var _checks := 0
var _failures: Array[String] = []
var _hit_attackers: Array = []
var _sync_checked := 0


func _initialize() -> void:
	var plain_hash := _run_plain()
	var viewed_hash := await _run_viewed()
	_check(plain_hash == viewed_hash, "view changed the sim: 0x%08x vs 0x%08x" % [plain_hash, viewed_hash])
	_check(_sync_checked > 10, "too few hit ticks checked for frame sync (%d)" % _sync_checked)
	print("    hash 0x%08x, hit-frame sync checked %d times" % [plain_hash, _sync_checked])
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
	return Sim.new(SimConfig.make({"cards": DemoUnits.cards()}), DemoUnits.SEED)


func _player_cmd(t: int):
	if not PLAYER_TAPS.has(t):
		return null
	var tile: Vector2i = PLAYER_TAPS[t]
	return {"tick": t, "team": 0, "card_id": "swordsman", "tile_x": tile.x, "tile_y": tile.y}


func _run_plain() -> int:
	var sim = _new_sim()
	for t in TICKS:
		var p = _player_cmd(sim.tick)
		if p != null:
			sim.queue_command(p)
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
	var view = BattleView.new()
	view.setup(sim, clock)
	view.set_process(false)
	root.add_child(view)
	var hud = HudView.new()
	hud.setup(sim, clock, "test")
	root.add_child(hud)
	var tap = TapSpawnInput.new()
	tap.setup(sim, Layout.screen_to_tile)
	root.add_child(tap)
	var demo = DemoOpponent.new(sim)
	clock.before_step.connect(demo.before_step)
	sim.tick_finished.connect(_on_tick) # after the view: view handles events first
	await process_frame
	_check(not tap.tap(Layout.tile_rect(3, 5).get_center()), "tap on top half was accepted")
	_check(not tap.tap(Vector2(2, 500)), "tap outside the arena was accepted")
	clock.running = true
	while sim.tick < TICKS:
		var p = _player_cmd(sim.tick)
		if p != null:
			var before: int = sim.tick
			var tile: Vector2i = PLAYER_TAPS[before]
			_check(tap.tap(Layout.tile_rect(tile.x, tile.y).get_center()), "bottom tap rejected at %d" % before)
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


func _on_tick(_tick: int, events: Array) -> void:
	for ev in events:
		if ev["type"] == "hit":
			_hit_attackers.append(ev["attacker"])


## Called right after the frame on which a hit tick was processed.
func _verify_hit_frames(view) -> void:
	for id in _hit_attackers:
		var uv = view.unit_view(id)
		if uv == null:
			continue
		_sync_checked += 1
		var want = uv.frames()["attack"][SpriteProvider.HIT_FRAME]
		_check(uv.current_texture() == want, "unit %d not on the hit frame at its hit tick" % id)
	_hit_attackers.clear()


func _verify_views(sim, view) -> void:
	for e in sim.units():
		_check(view.unit_view(e.id) != null, "unit %d has no view" % e.id)
