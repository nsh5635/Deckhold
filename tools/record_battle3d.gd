extends SceneTree
const Main = preload("res://game/main3d.tscn")
const Hand = preload("res://game/view/hud/hand_layout.gd")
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
		input.tap(Hand.card_rect(0).get_center())
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"deploy.png")
		for i in 30: main.clock.step_once()
		input.tap(view.project(view.world(main.sim.arena.tile_center(2,16))))
		while main.sim.winner()==-1:
			main.clock.step_once()
			view.frame_update()
			if main.sim.tick%120==0: await process_frame
		print("end ",main.sim.tick," winner ",main.sim.winner())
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
		var img:Image = view.vp.get_texture().get_image()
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
			u.scale = Vector3.ONE*2.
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

func _play(i:int):
	var view = main.view
	if i in [30,145,240]:
		var card := "goblin_warrior" if i==145 else "swordsman"
		var slot:int = main.deck.hand.find(card)
		if slot>=0 and main.card_input.can_afford(card):
			main.card_input.tap(Hand.card_rect(slot).get_center())
			main.card_input.tap(view.project(view.world(main.sim.arena.tile_center(2,16))))
	main.clock.step_once()