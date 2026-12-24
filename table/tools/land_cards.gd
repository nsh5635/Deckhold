extends SceneTree
## Takes the pictures of the land cards from the lands themselves; writes art/cards/land_<kind>.jpg.
##   xvfb-run godot --path table --rendering-driver opengl3 --resolution 768x768 -s tools/land_cards.gd

const SKY := {"canyon": Color("f3b67c"), "forest": Color("a9dcdf"), "ice": Color("b4d6f0"), "swamp": Color("4a2d68"), "wheat": Color("ffd98c"),
	"desert": Color("ffcf86"), "graveyard": Color("2c4a4e"), "lava": Color("5a1c1c"), "crystal": Color("3a2a66"), "storm": Color("53688c")}

## What the small card shows: a point on the land and how wide the view is
const LOOK := {"canyon": [Vector3(0.0, 0.25, -0.35), 1.2], "forest": [Vector3(0.0, 0.35, -0.42), 1.1], "ice": [Vector3(0.72, 0.18, -0.4), 1.0], "swamp": [Vector3(-0.68, 0.16, 0.1), 1.0], "wheat": [Vector3(-0.56, 0.36, -0.2), 1.05],
	"desert": [Vector3(-0.55, 0.24, -0.35), 1.1], "graveyard": [Vector3(0.14, 0.2, -0.35), 1.1], "lava": [Vector3(-0.45, 0.3, -0.3), 1.2], "crystal": [Vector3(0.1, 0.22, -0.35), 1.0], "storm": [Vector3(0.1, 0.38, -0.4), 1.1]}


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
	fight._lands._pile.visible = false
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
	for kind: String in SKY:
		fight.game.lands[3] = Land.new(3, kind, -1)
		fight._lands.arrange(fight.game.lands, true)
		var land: Node3D = fight._lands._beds[3].land
		for k in range(1, 6):
			fight._lands._beds[k].land.visible = k == 3
		fight._lands._beds[3].life.visible = kind == "swamp"
		fight._lands._beds[3].life.get_child(0).visible = false # its birds
		for road: Node3D in fight._lands._roads.values():
			road.visible = false
		var at: Vector3 = land.position + LOOK[kind][0]
		eye.look_at_from_position(at + Vector3(0.0, 1.0, 2.0) * LOOK[kind][1], at)
		eye.environment.background_color = SKY[kind]
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		picture.save_jpg("res://art/cards/land_%s.jpg" % kind, 0.92)
	quit()
