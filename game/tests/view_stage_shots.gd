extends SceneTree
## Staged close-ups of the real unit art (docs/shots/1x + _3x). Each stage
## is a fresh demo screen with both sides' units queued straight into the
## sim at fixed tiles (no card input, no periodic opponent), run until the
## wanted moment. Also renders the scale options (docs/shots/scale_*).
## xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://game/tests/view_stage_shots.gd

const Entity = preload("res://game/sim/sim_entity.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const CollisionOverlay = preload("res://game/view/debug/collision_overlay.gd")
const OUT_DIR := "res://docs/shots/"
const S := "swordsman"
const G := "goblin_warrior"
const RS := "-swordsman" # "-" = team 1 (top)
const RG := "-goblin_warrior"
const CROWD_TICK := 150

var _main
var _hit_tick := {} # id -> last tick it was hit
var _results: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Close-ups: the goblin gets 4x hp so the tower and the crowd do not end
	# the moment before it happens (staging only; real stats elsewhere).
	var tough := DemoUnits.cards()
	tough[G]["hp"] *= 4 # every goblin, both teams
	var t := {"cards": tough}
	await _stage("10_xcombo_second_cut", t, [[0, S, 14, 17], [0, RG, 14, 10]], _xcombo, 4)
	# Blue (bottom) goblin, so it stands in front of the enemies it fights.
	await _stage("11_goblin_spin_in_crowd", t, [[0, G, 3, 17], [0, RG, 2, 10], [0, RG, 4, 10],
			[12, RG, 3, 9]], _spin, 0)
	await _stage("12_goblin_fallen_stars", t, [[0, G, 14, 17], [0, RG, 14, 10]], _fallen, 0)
	var crowd := [[0, S, 2, 17], [0, S, 3, 17], [0, G, 4, 17], [0, S, 2, 18], [0, G, 4, 18],
			[0, RG, 2, 10], [0, RG, 3, 10], [0, RG, 4, 10], [0, RG, 2, 9], [0, RS, 4, 9]]
	await _stage("scale_A_now_r12px", {}, crowd, _crowded, 0, true)
	var big := DemoUnits.cards()
	for id in big:
		big[id]["radius"] = 192
		big[id]["mass"] = 3
	await _stage("scale_B_radius18px", {"cards": big}, crowd, _crowded, 0, true)
	await _stage("scale_C_bridge3tiles", {"bridge_cols": [[2, 4], [15, 17]]}, crowd, _crowded, 0, true)
	for r in _results:
		print(r)
	quit(0 if _results.all(func(r): return r.begins_with("saved")) else 1)


## `spawns`: [tick, card (prefix "-" = team 1), tile x, tile y].
func _stage(name: String, cfg: Dictionary, spawns: Array, done: Callable, extra_frames: int,
		rings: bool = false) -> void:
	_main = load("res://game/main.tscn").instantiate()
	var o := {"mana_start": 10000, "mana_regen_per_tick": 10000}
	for k in cfg:
		o[k] = cfg[k]
	_main.config_overrides = o
	_main.opponent_period = 1000000
	root.add_child(_main)
	_hit_tick.clear()
	_main.sim.tick_finished.connect(func(t, evs):
		for ev in evs:
			if ev["type"] == "hit":
				_hit_tick[ev["target"]] = t)
	for sp in spawns:
		var card: String = sp[1]
		_main.sim.queue_command({"tick": sp[0], "team": 1 if card.begins_with("-") else 0,
				"card_id": card.trim_prefix("-"), "tile_x": sp[2], "tile_y": sp[3]})
	var ok := false
	for f in 3000:
		await process_frame
		if done.call(_main.sim):
			ok = true
			break
	for i in extra_frames:
		await process_frame
	if ok:
		await _save(name)
		if rings:
			var ov = CollisionOverlay.new()
			ov.setup(_main.sim)
			_main.view.add_overlay(ov)
			_main.clock.running = false
			await process_frame
			await _save(name + "_rings")
	else:
		_results.append("MISSED %s" % name)
	_main.queue_free()
	await process_frame


func _xcombo(sim) -> bool:
	for u in sim.units():
		if u.attack_name() == "special" and u.phase_elapsed == u.def["attacks"]["special"]["hit_ticks"][1]:
			var t = sim.entity(u.target_id)
			return t != null and t.card_id == G
	return false


func _spin(sim) -> bool:
	for u in sim.units():
		if u.attack_name() == "spin" and u.phase_elapsed >= 9 and u.phase_elapsed % 2 == 1 \
				and sim.tick - _hit_tick.get(u.id, -100) > 3:
			return true # between hits, spinner not flashing
	return false


## Down long enough for the stars, and not just hit (no white flash).
func _fallen(sim) -> bool:
	for u in sim.units():
		if u.status == Entity.Status.FALL and u.status_elapsed >= 16 \
				and sim.tick - _hit_tick.get(u.id, -100) > 4:
			return true
	return false


## Same moment for every scale variant: the first clash is under way.
func _crowded(sim) -> bool:
	return sim.tick >= CROWD_TICK


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT_DIR + name + ".png")
	img.save_png(path)
	var big := img.duplicate() as Image
	big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png(path.replace(".png", "_3x.png"))
	_results.append("saved %s at tick %d (%d units)" % [name, _main.sim.tick, _main.sim.units().size()])
