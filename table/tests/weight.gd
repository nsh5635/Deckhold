extends SceneTree
## How heavy the game is: seconds to open, memory, and what one picture costs, page by page and in a full match:
##   xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 -s tests/weight.gd
## Memory and counts are those of a phone; milliseconds are only for comparing before and after on the same computer.

var _main: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var from := Time.get_ticks_msec()
	print("%-10s %7s %7s %7s %7s %7s %6s %9s %6s %6s" % ["", "since", "sim ms", "ms", "RAM", "GPU tex", "buffer", "triangles", "draws", "nodes"])
	var scene: PackedScene = load("res://main.tscn")
	_main = scene.instantiate()
	print("scripts and pages %d ms" % (Time.get_ticks_msec() - from))
	root.add_child(_main)
	while not _main.hud:
		await process_frame
	print("open %d ms" % (Time.get_ticks_msec() - from))
	_main.set_process(false)
	_main.hud.set_process(false)
	seed(4)
	await _weigh("title", from)
	for page: String in ["lobby", "army", "seek", "book"]:
		_main.hud._go(page)
		_main.get_viewport().disable_3d = true
		await create_timer(0.3).timeout
		await _weigh(page, from)
	_main.get_viewport().disable_3d = false
	for table in 3:
		_main.hud.choice.deck = ["own", "human", "elf"][table]
		var at := Time.get_ticks_msec()
		_main.hud.choice.foe = Foe.of_table(_main.fight.rules.tables[table])
		_main.hud.begin()
		print("begin %d ms" % (Time.get_ticks_msec() - at))
		var g: MatchSim = _main.fight.game
		var worst := 0
		for i in 20:
			at = Time.get_ticks_usec()
			for j in 20:
				_main.fight.run(0.05)
			worst = maxi(worst, Time.get_ticks_usec() - at)
			g.mana[0] = 10
			g.play(0, 10, 330, 487)
			for k in g.hands[0].size():
				if k < 10 or k > 11:
					g.play(0, k, 110 if (k + i) % 2 else 330, 470)
		await _weigh("match %d" % table, from, worst / 20000.0)
	quit()


func _weigh(name_: String, from: int, sim: float = 0) -> void:
	for i in 3:
		await process_frame
	var at := Time.get_ticks_usec()
	for i in 6:
		_main.fight.run(0.0)
		await RenderingServer.frame_post_draw
	var ms := (Time.get_ticks_usec() - at) / 6000.0
	var rss := 0
	var status := FileAccess.open("/proc/self/status", FileAccess.READ)
	while status and not rss: # its length reads as 0, so line by line
		var line := status.get_line()
		if line.begins_with("VmRSS"):
			rss = line.to_int()
		elif line == "":
			break
	print("%-10s %7d %7.2f %7.1f %7d %7.1f %7.1f %9d %6d %6d" % [name_, Time.get_ticks_msec() - from, sim, ms, rss / 1024,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
