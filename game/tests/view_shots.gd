extends SceneTree
## Renders real frames of the demo and saves them to docs/shots/ (1x + 3x NEAREST).
## xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://game/tests/view_shots.gd

const Layout = preload("res://game/view/layout.gd")
const OUT_DIR := "res://docs/shots/"
const MAX_FRAMES := 3600
# Scripted player taps: tick -> tile (bottom half).
const TAPS := {5: Vector2i(3, 18), 150: Vector2i(14, 19), 300: Vector2i(2, 18),
		470: Vector2i(9, 20), 640: Vector2i(3, 17), 810: Vector2i(15, 18)}

var _main
var _captured_bridge_tick := -1
var _done: Dictionary = {}
var _unit_hit_age := -1 # display frames since a unit (not a tower) was last hit


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	_main.sim.tick_finished.connect(_on_tick)
	var tapped: Dictionary = {}
	for frame in MAX_FRAMES:
		var t: int = _main.sim.tick
		if TAPS.has(t) and not tapped.has(t):
			tapped[t] = true
			var tile: Vector2i = TAPS[t]
			_main.tap_input.tap(Layout.tile_rect(tile.x, tile.y).get_center())
		await process_frame
		var units: int = _main.view.unit_view_count()
		if not _done.has("opening") and _main.sim.tick >= 12:
			await _shot("01_opening", "opening")
		elif not _done.has("fight") and _unit_hit_age == 1 and units >= 4:
			await _shot("02_mid_fight_spark", "fight")
		elif _captured_bridge_tick >= 0 and not _done.has("bridge") \
				and _main.sim.tick >= _captured_bridge_tick + 6:
			await _shot("03_after_bridge_capture", "bridge")
		elif not _done.has("late") and _main.sim.tick >= 1100:
			await _shot("04_late", "late")
		if _unit_hit_age >= 0:
			_unit_hit_age += 1
		if _done.size() >= 4:
			break
	print("shots taken: %s at tick %d" % [_done.keys(), _main.sim.tick])
	quit(0)


func _on_tick(tick: int, events: Array) -> void:
	for ev in events:
		if ev["type"] == "hit" and tick > 150 and _main.sim.entity(ev["target"]) != null \
				and _main.sim.entity(ev["target"]).card_id != "tower":
			_unit_hit_age = 0
		if ev["type"] == "bridge_captured" and _captured_bridge_tick < 0:
			_captured_bridge_tick = tick
			print("bridge %d captured by team %d at tick %d" % [ev["bridge"], ev["team"], tick])


func _shot(name: String, key: String) -> void:
	_done[key] = true
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT_DIR + name + ".png")
	img.save_png(path)
	var big := img.duplicate() as Image
	big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png(path.replace(".png", "_3x.png"))
	print("saved %s (%dx%d) tick %d units %d sparks %d" % [name, img.get_width(),
			img.get_height(), _main.sim.tick, _main.view.unit_view_count(), _main.view.spark_count()])
