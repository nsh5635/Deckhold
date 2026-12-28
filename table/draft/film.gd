extends SceneTree
## A draft, not part of the game: films one fight as it looks today and with the new look (view/cine.gd), stepped by hand.
##   godot --path table --rendering-driver opengl3 --resolution 880x1912 -s draft/film.gd -- <folder> <old|new> <first frame> <last frame> [every]
const FPS := 30.0
const WARM := 40 ## frames before the first one that is filmed
var _main: Node
var _land := "graveyard"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(4)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	while not _main.hud:
		await process_frame
	_main.set_process(false)
	_main.hud.set_process(false)
	# render only the frames that are saved; the scene itself is stepped by hand
	RenderingServer.render_loop_enabled = false
	_set_scene()
	if a[1] == "new" and "cine" in _main.fight:
		_main.fight.cine.on = true
	var every := int(a[4]) if a.size() > 4 else 1
	for i in WARM + int(a[3]) + 1:
		_step()
		var n := i - WARM
		if n >= int(a[2]) and (n - int(a[2])) % every == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [a[0], a[1], n], 0.95)
			RenderingServer.render_loop_enabled = false
	quit()

func _set_scene() -> void:
	var hud: Hud = _main.hud
	var fight: FightView = _main.fight
	hud.choice.deck = "own"
	hud.begin(0)
	fight._brains.clear() # nobody plays cards: only those below fight
	var g := fight.game
	var kinds: Array[String] = ["wheat", "forest", _land, "canyon", "swamp"]
	for n in range(1, 6):
		g.lands[n] = Land.new(n, kinds[n - 1], 0 if n < 4 else 1)
	fight._lands.arrange(g.lands, true)
	g.mana[0] = 7
	fight._cast([["mace_knight", "elf_archer", "swordsman", "elf_blade"], ["bone_ogre", "vampire", "goblin_warrior", "zombie"]])
	for q: Array in [[0, "mace_knight", 196, 352], [0, "elf_archer", 168, 372], [0, "elf_blade", 226, 366], [1, "bone_ogre", 232, 292], [1, "vampire", 262, 306], [1, "goblin_warrior", 196, 296]]:
		g._add(q[0], q[1], 3, q[2], q[3])
	fight.camera.look_at_fight()
	seed(11)

func _step() -> void:
	var c: CameraRig = _main.fight.camera
	_main.fight.run(1 / FPS)
	c._glide = 1
	c.now.polar = 1.24
	c.now.turn = 0.85
	c.now.far = 4.9
	_main.hud._process(1 / FPS)
