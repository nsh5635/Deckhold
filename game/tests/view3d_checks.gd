extends SceneTree
const Main = preload("res://game/main3d.tscn")
const Sim = preload("res://game/sim/sim.gd")
const Demo = preload("res://game/view/demo/demo_units.gd")
const Opponent = preload("res://game/view/demo/demo_opponent.gd")
const Unit = preload("res://game/view3d/unit_model.gd")
const Hand = preload("res://game/view/hud/hand_layout.gd")
var checks := 0
var failures := 0

func _initialize():
	_run.call_deferred()

func check(ok:bool,message:String):
	checks += 1
	if not ok:
		failures += 1
		if failures<12: push_error(message)

func _run():
	var main = Main.instantiate()
	root.add_child(main)
	main.clock.running = false
	await process_frame
	var view = main.view
	var arena = main.sim.arena
	var control := Sim.new(Demo.config(),Demo.SEED)
	var enemy := Opponent.new(control)
	for y in arena.rows:
		for x in arena.cols:
			var point:Vector2 = view.project(view.world(arena.tile_center(x,y)))
			check(view.screen_to_tile(point)==Vector2i(x,y) and Rect2(0,86,440,672).has_point(point),"tile %d,%d"%[x,y])
	var water = view.board.water
	var r:Rect2i = arena.river_rect()
	check(is_equal_approx(water.position.z,view.world(r.get_center()).z) and is_equal_approx(water.mesh.size.y,float(r.size.y)/arena.tile),"water")
	for i in arena.bridge_count():
		r = arena.bridge_rect(i)
		var b:Rect2 = view.board.bridges[i]
		check(b.position*arena.tile==Vector2(r.position) and b.size*arena.tile==Vector2(r.size),"bridge")
	for i in arena.tower_count():
		var tower = view.board.castles[i]
		check(tower.position==view.world(arena.tower_slot(i).rect.get_center()),"tower")
		check(tower.get_child(0).visible and not tower.get_child(1).visible,"ruins")
	for id in Demo.UNIT_IDS:
		var model := Unit.new(id)
		var rig = model.rig
		check(rig.model.tris()<=8000,"mesh")
		var def:Dictionary = main.sim.config.cards[id]
		for key in def.attacks:
			var spec:Dictionary = def.attacks[key]
			var t:Dictionary = rig.timing[key]
			check(t.hit_ticks==spec.hit_ticks and t.total==spec.total_ticks,key)
			for h in spec.hit_ticks:
				model.show_pose(key,h)
				var tip:Vector3 = model.xf[8]*(rig.blade_b-rig.J[8])
				var axis := Vector3.BACK.rotated(Vector3.UP,TAU*h/t.period if key=="spin" else 0.)
				check(tip.dot(axis)>.62 and absf(axis.cross(Vector3.UP).dot(tip))<.035,key+" contact")
		model.free()
	var seen := {}
	for i in 300:
		if i==30:
			check(main.card_input.tap(Hand.card_rect(0).get_center()),"select")
			check(main.card_input.tap(view.project(view.world(arena.tile_center(2,16)))),"play")
			control.queue_command({"tick":i,"team":0,"card_id":"swordsman","tile_x":2,"tile_y":16})
		enemy.before_step(i)
		control.step()
		main.clock.step_once()
		view.frame_update()
		check(control.state_hash()==main.sim.state_hash(),"sim hash %d"%i)
		for ev in main.sim.last_events:
			if ev.type=="hit" and view.actors.has(ev.attacker):
				var a = view.actors[ev.attacker]
				if a.dead>=0 or a.e.status_name()!="none": continue
				check(a.key==ev.attack and int(a.time) in a.node.rig.timing[ev.attack].hit_ticks,"hit pose")
				seen[ev.attack] = true
	print("observed hits ",seen.keys())
	for key in ["attack","smash","spin","special"]: check(seen.has(key),key)
	var destroyed := 0
	var limit:int = main.sim.config.match_ticks+main.sim.config.overtime_ticks
	while main.sim.winner()==-1 and main.sim.tick<limit:
		enemy.before_step(control.tick)
		control.step()
		main.clock.step_once()
		view.frame_update()
		for ev in main.sim.last_events:
			if ev.type=="tower_destroyed":
				var node = view.towers[ev.id].node
				check(not node.get_child(0).visible and node.get_child(1).visible,"rubble")
				destroyed += 1
		if main.sim.tick%100==0: await process_frame
	check(control.state_hash()==main.sim.state_hash(),"final hash")
	check(main.sim.winner()!=-1 and main.sim.winner()==control.winner(),"winner")
	print("finished tick=",main.sim.tick," winner=",main.sim.winner()," destroyed=",destroyed)
	print("checks: %d, failures: %d"%[checks,failures])
	quit(int(failures>0))