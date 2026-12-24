extends SceneTree
## Every character in every move at its moment of contact, on one sheet; a red dot marks the end of the weapon:
##   xvfb-run -s "-screen 0 1600x1800x24" godot --path table --rendering-driver opengl3 --resolution 1600x1800 -s tests/cast.gd -- <picture.png> [card ...]

const WIDE := 1.5
const HIGH := 1.75


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var args := OS.get_cmdline_user_args()
	var all := UnitLibrary.read_all()
	var cards := Array(args.slice(1)) if args.size() > 1 else all.keys()
	var stage := Node3D.new()
	root.add_child(stage)
	var lamp := DirectionalLight3D.new()
	lamp.look_at_from_position(Vector3(-4.4, 7, 5), Vector3.ZERO)
	stage.add_child(lamp)
	var most := 0
	for row in cards.size():
		var m := UnitModel.open(cards[row], all[cards[row]])
		var col := 0
		for clip in m.moves:
			var move := m.moves[clip]
			var at := move.hits[0] if move.hits and clip != "ready" else move.length * (0.95 if clip == "fall" else 0.3)
			_put(stage, m, clip, at, Vector3(col * WIDE, -row * HIGH, 0))
			col += 1
		most = maxi(most, col)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = maxf(cards.size() * HIGH, most * WIDE * root.size.y / root.size.x)
	eye.position = Vector3((most - 1) * WIDE / 2, -(cards.size() - 1) * HIGH / 2 + 0.6, 30)
	stage.add_child(eye)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()


func _put(stage: Node3D, m: UnitModel, clip: String, at: float, where: Vector3) -> void:
	var body: Node3D = m.scene.instantiate()
	body.position = where
	body.rotation.y = 0.7
	body.scale = Vector3.ONE * minf(m.size, 1.4)
	stage.add_child(body)
	for n: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m.skin_for(n.name)
	var player: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	player.play(clip)
	player.seek(at, true)
	player.pause()
	var bones: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var hand := bones.find_bone(m.weapon)
	if hand < 0 or m.tip <= 0:
		return
	var dot := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.04
	ball.height = 0.08
	dot.mesh = ball
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color.RED
	red.no_depth_test = true
	dot.material_override = red
	stage.add_child(dot)
	dot.position = bones.global_transform * (bones.get_bone_global_pose(hand) * (m.way * m.tip))
