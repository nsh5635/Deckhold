extends SceneTree
## Plays the scripted demo match headless and prints what happened
## (attacks by name, state changes, deaths, towers). For tuning demo_script.gd.
## godot --headless --path . --fixed-fps 60 --script res://game/tests/demo_stats.gd
const DemoScript = preload("demo_script.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main = load("res://game/main.tscn").instantiate()
	DemoScript.prepare(main)
	root.add_child(main)
	var count := {}
	main.sim.tick_finished.connect(func(tick, events):
		for ev in events:
			var k: String = ev["type"]
			if k == "attack_start" and ev.has("attack"):
				k += ":" + ev["attack"]
			elif k == "state_change":
				k += ":" + ev["state"]
				print("t%d %s %s" % [tick, ev["id"], ev["state"]])
			elif k in ["tower_destroyed", "match_over", "command_rejected"]:
				print("t%d %s" % [tick, ev])
			elif k == "spawn":
				print("t%d spawn %d %s team %d" % [tick, ev["id"], ev["card_id"], ev["team"]])
			count[k] = count.get(k, 0) + 1)
	while main.sim.winner() == -1 and main.sim.tick < 1300:
		DemoScript.drive(main)
		await process_frame
	print(count)
	print("end tick %d winner %d" % [main.sim.tick, main.sim.winner()])
	quit()
