extends SceneTree
## Walk check clip: a blue swordsman heading up-left (mirrored "ne") and a
## blue goblin heading up-right walk to their bridges with ground markers
## (debug/step_marker_overlay.gd) at every step; 4 s at real speed, then
## 8 s at quarter speed. Record with --write-movie, then crop + encode:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 \
##       --write-movie /tmp/walk_rec/frame.png --script res://game/tests/record_walk_check.gd
##   ffmpeg -framerate 60 -i /tmp/walk_rec/frame%08d.png -vf crop=440:338:0:420,scale=iw*3:ih*3:flags=neighbor \
##       -c:v libx264 -crf 18 -pix_fmt yuv420p docs/video/walk_check.mp4

const StepMarkers = preload("res://game/view/debug/step_marker_overlay.gd")
const REAL_FRAMES := 240
const SLOW_FRAMES := 480

var _main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://game/main.tscn").instantiate()
	_main.config_overrides = {"mana_start": 10000}
	_main.opponent_period = 1000000
	root.add_child(_main)
	var marks = StepMarkers.new()
	marks.setup(_main.sim)
	_main.view.add_overlay(marks)
	_main.sim.queue_commands([
		{"tick": 0, "team": 0, "card_id": "swordsman", "tile_x": 7, "tile_y": 26},
		{"tick": 0, "team": 0, "card_id": "goblin_warrior", "tile_x": 11, "tile_y": 26}])
	marks.caption = "x1  walk check"
	for i in REAL_FRAMES:
		await process_frame
	Engine.time_scale = 0.25
	marks.caption = "x0.25  walk check"
	for i in SLOW_FRAMES:
		await process_frame
	print("walk check: %d frames, sim tick %d" % [REAL_FRAMES + SLOW_FRAMES, _main.sim.tick])
	quit()
