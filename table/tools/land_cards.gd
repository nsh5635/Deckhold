extends SceneTree
## Takes the pictures of the land cards from the lands themselves; writes art/cards/land_<kind>.jpg.
##   xvfb-run godot --path table --rendering-driver opengl3 --resolution 768x768 -s tools/land_cards.gd

const SKY := {"canyon": Color("f3b67c"), "forest": Color("a9dcdf"), "ice": Color("b4d6f0"), "swamp": Color("4a2d68"), "wheat": Color("ffd98c")}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.hud:
		await process_frame
	main.set_process(false)
	main.hud.set_process(false)
	main.hud.visible = false
	var fight: FightView = main.fight
	for i in 40:
		fight._run_air(0.05)
		fight.fx.run(0.05, fight.camera.basis)
	fight._lands.run(0, 1, fight.game, func(_n: int) -> bool: return false, 0.8, 0)
	for thing: Node3D in [fight.world, fight._props, fight._lands._decks[0], fight._lands._decks[1]]:
		thing.visible = false
	for n in range(1, 6):
		var bed: LandsView.Bed = fight._lands._beds[n]
		for thing: Node3D in [bed.sign_, bed.hem, bed.curtain, bed.flag, bed.alarm, bed.alarm_ring]:
			thing.visible = false
	for road: Node3D in fight._lands._roads.values():
		road.visible = false
	var eye := Camera3D.new()
	eye.fov = 27
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	root.add_child(eye)
	eye.make_current()
	for n in range(1, 6):
		var at: Vector3 = fight._lands._beds[n].land.position
		for k in range(1, 6):
			fight._lands._beds[k].land.visible = k == n
		eye.look_at_from_position(at + Vector3(0, 2.0, 2.75), at + Vector3(0, 0.31, 0))
		eye.environment.background_color = SKY[fight.game.lands[n].kind]
		await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		picture.save_jpg("res://art/cards/land_%s.jpg" % fight.game.lands[n].kind, 0.92)
	quit()
