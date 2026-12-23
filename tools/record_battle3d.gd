extends SceneTree
const Main = preload("res://game/main3d.tscn")
const Unit = preload("res://game/view3d/unit_model.gd")
var out := ProjectSettings.globalize_path("res://../3d_test/out2/")
var main
var args := OS.get_cmdline_user_args()

func _initialize():
	_run.call_deferred()

func _run():
	main = Main.instantiate()
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	main.sim.tick_finished.connect(_events)
	await process_frame
	if "trace" not in args: await RenderingServer.frame_post_draw
	if "proof" in args:
		var input = main.card_input
		input.show_slot(0)
		input.press(Vector2(220,860))
		input.move(Vector2(220,800))
		var spot:Vector2 = view.project(view.world(main.sim.arena.tile_center(5,19)))
		Input.warp_mouse(spot)
		input.move(spot)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"deploy.png")
		input.release(Vector2(220,860))
		for i in 30: main.clock.step_once()
		input.tap(view.project(view.world(main.sim.arena.tile_center(2,16))))
		while main.sim.winner()==-1:
			main.clock.step_once()
			view.frame_update()
			if main.sim.tick%120==0: await process_frame
		print("end ",main.sim.tick," winner ",main.sim.winner())
		for i in 40: view._process(.1)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"result.png")
		quit()
		return
	if "bench" in args:
		await _bench()
		if "map" not in args:
			quit()
			return
	if "map" in args or "game" in args:
		var img:Image = view.vp.get_texture().get_image().get_region(Rect2i(Vector2i(view.OFFSET*view.RES),Vector2i(view.SCREEN*view.RES)))
		img.save_png(out+"meadow_game.png")
		var ref := Image.load_from_file(out+"../input/Meadow.png")
		ref.convert(Image.FORMAT_RGB8)
		img.convert(Image.FORMAT_RGB8)
		img.resize(768,1173,Image.INTERPOLATE_LANCZOS)
		var both := Image.create_empty(1536,1344,false,Image.FORMAT_RGB8)
		both.fill(Color("#17202b"))
		both.blit_rect(ref,Rect2i(0,0,768,1344),Vector2i.ZERO)
		both.blit_rect(img,Rect2i(0,0,768,1173),Vector2i(768,85))
		both.save_png(out+"map_compare.png")
		both.resize(1024,896,Image.INTERPOLATE_LANCZOS)
		both.save_png(out+"compare_small.png")
		if "game" not in args:
			quit()
			return
	if "trace" in args:
		for i in 300:
			_play(i)
		quit()
		return
	var mode := "low" if view.low else "game"
	var path := out+"frames/"+mode+"/"
	DirAccess.make_dir_recursive_absolute(path)
	for i in 300:
		_play(i)
		view.frame_update()
		if i in [85,115,118,121,126,145,156,185,220,260]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+mode+str(i)+".png")
		if "preview" in args or i<54 or i>=254: continue
		await RenderingServer.frame_post_draw
		var image:Image = root.get_texture().get_image()
		if view.low: image = image.get_region(Rect2i(0,86,440,672))
		image.save_png(path+"%04d.png"%i)
	print("hash ",main.sim.state_hash())
	quit()

func _events(t,events):
	for ev in events:
		if ev.type in ["attack_start","death","deployed"]: print(t," ",ev)

func _bench():
	var models := []
	for n in [10,30]:
		for j in range(models.size(),n):
			var u := Unit.new("swordsman" if j%2 else "goblin_warrior",j%3==0)
			u.scale = Vector3.ONE*Unit.Pose.SCALE
			u.position = Vector3(2.8+(j%5)*3.1,0,6+(j/5)*3)
			main.view.board.add_child(u)
			models.append(u)
		var start := 0
		var calls := 0
		for f in 135:
			if f==15: start = Time.get_ticks_usec()
			for j in n: models[j].show_pose("walk",j+f/3.)
			await RenderingServer.frame_post_draw
			if f>=15: calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print(n," actors: ",(Time.get_ticks_usec()-start)/120000.," ms, ",calls/120.," draw calls")

	for model in models: model.queue_free()
	await RenderingServer.frame_post_draw

var finger:Node2D
var finger_at = null

# Shows the hand in recordings: a swipe, taps and cards pulled onto the field.
func _gestures(i:int):
	var input = main.card_input
	if not finger:
		input.set_process(false) # recordings step at 20 fps, not in real time
		input.set_process_unhandled_input(false) # the real mouse must not join in
		finger = Node2D.new()
		main.hud.add_child(finger)
		finger.draw.connect(func():
			if finger_at!=null:
				finger.draw_circle(finger_at,15.,Color(1,1,1,.38))
				finger.draw_arc(finger_at,15.,0,TAU,32,Color(1,1,1,.9),2.,true))
	for s in [[62,72,Vector2(330,872),Vector2(150,868)],[84,94,Vector2(110,868),Vector2(290,872)],
			[108,110,Vector2(330,880),Vector2(330,880)],[172,184,Vector2(340,872),Vector2(60,868)]]:
		_stroke(i,s[0],s[1],s[2],s[3])
	var drop:Vector2 = main.view.project(main.view.world(main.sim.arena.tile_center(2,16)))
	for at in [145,240]:
		if i==at-14: input.show_slot(maxi(0,main.deck.hand.find("goblin_warrior" if at==145 else "swordsman")))
		_stroke(i,at-10,at,Vector2(220,868),drop)
	input.advance(.05)
	finger.queue_redraw()

func _stroke(i:int,from:int,to:int,a:Vector2,b:Vector2):
	if i<from or i>to: return
	var input = main.card_input
	finger_at = a.lerp(b,smoothstep(0.,1.,float(i-from)/(to-from)))
	if i==from: input.press(finger_at)
	elif i<to:
		Input.warp_mouse(finger_at)
		input.move(finger_at)
	else:
		input.release(finger_at)
		finger_at = null

func _play(i:int):
	var view = main.view
	_gestures(i)
	if i==30:
		var card := "swordsman"
		var slot:int = main.deck.hand.find(card)
		if slot>=0 and main.card_input.can_afford(card):
			main.card_input.show_slot(slot)
			main.card_input.tap(view.project(view.world(main.sim.arena.tile_center(2,16))))
	main.clock.step_once()