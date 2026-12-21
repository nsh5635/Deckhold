extends SceneTree
## Plays the scripted demo match for FRAMES display frames (60 fps). Run it
## with Godot's movie writer to record a PNG sequence, then encode once:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 \
##       --write-movie /tmp/deckhold_rec/frame.png --script res://game/tests/record_demo.gd
##   ffmpeg -framerate 60 -i /tmp/deckhold_rec/frame%08d.png \
##       -vf scale=iw*3:ih*3:flags=neighbor -c:v libx264 -crf 18 -pix_fmt yuv420p \
##       docs/video/deckhold_battle_v0.3.mp4

const DemoScript = preload("demo_script.gd")
const MAX_FRAMES := 2400 # safety cap (40 s)
const AFTER_END_FRAMES := 120 # 2 s of the result banner

var _main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://game/main.tscn").instantiate()
	DemoScript.prepare(_main) # fresh FileSpriteProvider: re-scans game/art/units
	root.add_child(_main)
	var log := {}
	_main.sim.tick_finished.connect(func(tick, events):
		for ev in events:
			var k: String = ev["type"]
			if k == "attack_start" and ev.has("attack"):
				k += ":" + ev["attack"]
			elif k == "state_change":
				k += ":" + ev["state"]
			log[k] = log.get(k, 0) + 1
			if ev["type"] in ["tower_destroyed", "match_over"]:
				print("t%d (%.2f s) %s" % [tick, tick / 20.0, ev]))
	var frames := 0
	var after := -1
	while frames < MAX_FRAMES and after < AFTER_END_FRAMES:
		DemoScript.drive(_main)
		await process_frame
		frames += 1
		if _main.sim.winner() != -1:
			after += 1
	print("recorded %d frames, sim tick %d, winner %d, events %s" % [frames, _main.sim.tick,
			_main.sim.winner(), log])
	quit()
