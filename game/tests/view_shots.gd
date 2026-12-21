extends SceneTree
## Renders real frames of the scripted demo match and saves them to
## docs/shots/ (440x956 + 3x NEAREST 1320x2868). Also counts pixels that are
## not in master68 in every shot.
## xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://game/tests/view_shots.gd

const Layout = preload("res://game/view/layout.gd")
const Palette = preload("res://game/view/palette.gd")
const Separation = preload("res://game/sim/separation.gd")
const Entity = preload("res://game/sim/sim_entity.gd")
const DemoScript = preload("demo_script.gd")
const CollisionOverlay = preload("res://game/view/debug/collision_overlay.gd")
const OUT_DIR := "res://docs/shots/"
const MAX_FRAMES := 2600
const CROWD := 6
const WANT := ["opening", "xcombo", "spin", "fallen", "crowd", "rings", "tower", "over"]

var _main
var _done: Dictionary = {}
var _shots_seen := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://game/main.tscn").instantiate()
	DemoScript.prepare(_main)
	root.add_child(_main)
	await process_frame
	var over_frames := -1
	for frame in MAX_FRAMES:
		DemoScript.drive(_main)
		await process_frame
		var tick: int = _main.sim.tick
		if not _done.has("opening") and _main.card_input.selected >= 0 and tick >= 4:
			await _shot("01_opening_card_selected", "opening")
		elif not _done.has("xcombo") and _find(_is_xcombo_hit) != null:
			for i in 4: # past the hit-stop and white flash, spark + slash trail still up
				await process_frame
			await _shot("05_swordsman_xcombo_hits_goblin", "xcombo")
		elif not _done.has("spin") and _find(_is_spin_in_crowd) != null:
			await _shot("06_goblin_spin_among_enemies", "spin")
		elif not _done.has("fallen") and _find(_is_fallen) != null:
			await _shot("07_goblin_fallen_stars", "fallen")
		elif not _done.has("crowd") and _crowd_near_bridge() >= CROWD:
			await _shot("02_crowd_at_bridge", "crowd")
			# Same frame again with the sim's collision circles drawn on top.
			var rings = CollisionOverlay.new()
			rings.setup(_main.sim)
			_main.view.add_overlay(rings)
			_main.clock.running = false
			await process_frame
			await _shot("02b_crowd_collision_rings", "rings")
			_main.clock.running = true
			rings.queue_free()
		elif not _done.has("tower") and tick > 100 and _main.view.tower_shot_count() > _shots_seen:
			await _shot("03_tower_shooting", "tower")
		elif _main.sim.winner() != -1:
			over_frames += 1
			if over_frames == 20 and not _done.has("over"):
				await _shot("04_match_over", "over")
		_shots_seen = _main.view.tower_shot_count()
		if _done.size() >= WANT.size():
			break
	print("shots taken: %s at tick %d; missing %s" % [_done.keys(), _main.sim.tick,
			WANT.filter(func(k): return not _done.has(k))])
	quit(0 if _done.size() >= WANT.size() else 1)


func _find(pred: Callable):
	for u in _main.sim.units():
		if pred.call(u):
			return u
	return null


## Swordsman on the second (heavy) cut of the X combo, target a goblin.
func _is_xcombo_hit(u) -> bool:
	if u.card_id != "swordsman" or u.attack_name() != "special":
		return false
	var t = _main.sim.entity(u.target_id)
	return u.phase_elapsed == u.def["attacks"]["special"]["hit_ticks"][1] and t != null \
			and t.card_id == "goblin_warrior"


func _is_spin_in_crowd(u) -> bool:
	if u.attack_name() != "spin" or u.phase_elapsed < 9 or u.phase_elapsed % 2 == 0:
		return false
	return _enemies_near(u, 512) >= 2


func _is_fallen(u) -> bool:
	return u.status == Entity.Status.FALL and u.status_elapsed >= 16 # stars are up


func _enemies_near(u, r: int) -> int:
	var n := 0
	for e in _main.sim.units():
		if e.team != u.team and (e.pos - u.pos).length_squared() <= r * r:
			n += 1
	return n


## Units within 4 tiles of a bridge centre.
func _crowd_near_bridge() -> int:
	var sim = _main.sim
	var best := 0
	var cy: int = (sim.arena.river_top + sim.arena.river_bottom) / 2
	for b in sim.arena.bridge_count():
		var near: Array = sim.units().filter(func(u): return absi(u.pos.x - sim.arena.bridge_center_x(b)) <= 1024 \
				and absi(u.pos.y - cy) <= 1024 and u.is_active())
		best = maxi(best, near.size())
	return best


func _shot(name: String, key: String) -> void:
	_done[key] = true
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT_DIR + name + ".png")
	img.save_png(path)
	var big := img.duplicate() as Image
	big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png(path.replace(".png", "_3x.png"))
	var sim = _main.sim
	print("saved %s (%dx%d) tick %d units %d (near bridge %d, max overlap %d fx) tower shots %d, off-palette px %d" % [
			name, img.get_width(), img.get_height(), sim.tick, sim.units().size(),
			_crowd_near_bridge(), Separation.max_overlap(sim.units()),
			_main.view.tower_shot_count(), _off_palette(img)])


func _off_palette(img: Image) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if not Palette.has(img.get_pixel(x, y)):
				n += 1
	return n
