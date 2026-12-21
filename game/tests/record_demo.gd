extends SceneTree
## Plays the scripted demo match for FRAMES display frames (60 fps). Run it
## with Godot's movie writer to record a PNG sequence, then encode once:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 \
##       --write-movie /tmp/deckhold_rec/frame.png --script res://game/tests/record_demo.gd
##   ffmpeg -framerate 60 -i /tmp/deckhold_rec/frame%08d.png \
##       -vf scale=iw*3:ih*3:flags=neighbor -c:v libx264 -crf 18 -pix_fmt yuv420p \
##       docs/video/deckhold_battle_v0.2.mp4

const DemoScript = preload("demo_script.gd")
const FRAMES := 1560 # 26 s: match ends at 24 s, then 2 s of the result banner

var _main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://game/main.tscn").instantiate()
	_main.config_overrides = DemoScript.overrides()
	_main.opponent_period = DemoScript.OPPONENT_PERIOD
	_main.opponent_pattern = DemoScript.OPPONENT_PATTERN
	root.add_child(_main)
	var log := {}
	_main.sim.tick_finished.connect(func(tick, events):
		for ev in events:
			if ev["type"] in ["tower_destroyed", "bridge_captured", "match_over", "spawn"]:
				log[ev["type"]] = log.get(ev["type"], 0) + 1
				if ev["type"] != "spawn":
					print("t%d (%.2f s) %s" % [tick, tick / 20.0, ev]))
	for frame in FRAMES:
		DemoScript.drive(_main)
		await process_frame
	print("recorded %d frames, sim tick %d, winner %d, events %s" % [FRAMES, _main.sim.tick,
			_main.sim.winner(), log])
	quit()
