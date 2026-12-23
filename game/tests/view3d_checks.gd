extends SceneTree
const Main = preload("res://game/main3d.tscn")
const Sim = preload("res://game/sim/sim.gd")
const Demo = preload("res://game/view/demo/demo_units.gd")
const Opponent = preload("res://game/view/demo/demo_opponent.gd")
const Unit = preload("res://game/view3d/unit_model.gd")
const MapPool = preload("res://game/match/map_pool.gd")
const Main3d = preload("res://game/main3d.gd")
const CardDefs = preload("res://game/data/cards/card_def_loader.gd")
const CardFace = preload("res://game/view/hud/card_face.gd")
var checks := 0
var failures := 0

func _initialize():
	_run.call_deferred()

func check(ok:bool,message:String):
	checks += 1
	if not ok:
		failures += 1
		if failures<12: push_error(message)

# Rotating fan: turning, tapping, pulling a card out and refusing bad drops.
func _fan(main):
	var input = main.card_input
	var dial = input.dial
	var plays:int = main.deck.plays
	input.show_slot(1)
	check(input.selected==1 and dial.layout()[-1].i==1,"fan middle")
	check(dial.layout()[-1].at.is_equal_approx(Vector2(220,872)),"fan middle place")
	var n:int = Main3d.DECK.size()
	check(dial.n==n and dial.layout().size()==mini(n,7),"every card turns, at most 7 show")
	check(not "watch_post" in Main3d.DECK and not "watch_post" in Main3d.READY,"no watch post")
	for step in n: # one full turn
		var want := (step+2)%n
		input.press(Vector2(300,860))
		for x in [280,250,208]: input.move(Vector2(x,860))
		dial.stop()
		input.release(Vector2(208,860))
		for i in 90: input.advance(1./60.)
		check(input.selected==want,"fan turn to %d"%want)
	input.show_slot(1)
	for c in dial.layout():
		if c.k>.5 and c.k<1.5:
			check(input.tap(c.at+Vector2(45,-40)),"tap side card")
			for i in 90: input.advance(1./60.)
			check(input.selected==c.i,"tap brings card to the middle")
			break
	input.show_slot(1)
	var notes := []
	input.rejected.connect(func(text): notes.append(text))
	var start:int = main.sim.mana_of(0)
	var field:Vector2 = main.view.project(main.view.world(main.sim.arena.tile_center(2,16)))
	var enemy_side:Vector2 = main.view.project(main.view.world(main.sim.arena.tile_center(2,4)))
	for to in [enemy_side,Vector2(220,860)]:
		input.press(Vector2(220,860))
		input.move(Vector2(222,840))
		input.move(to)
		check(input.drag_slot==input.selected and main.view.selected!="","pull")
		input.release(to)
		check(input.drag_slot==-1 and main.view.selected=="","drop")
	check(notes.size()==1 and main.deck.plays==plays,"bad drops play nothing")
	main.sim.mana.mana[0] = 0
	check(not input.play_at(0,field) and notes.size()==2,"no mana")
	main.sim.mana.mana[0] = start
	check(not input.press(Vector2(220,930)),"home zone")
	var deck = main.deck # a resting card cannot be played, other cards can
	deck.play(1,main.sim.tick,3000)
	check(not input.play_at(1,field) and notes.size()==3 and deck.plays==plays+1,"resting card")
	deck._ready_at[1] = 0
	for slot in n: check(input.is_ready(slot),"every card can be played")
	var hidden:Dictionary = main.sim.config.cards.goblin_knifer
	main.sim.config.cards.erase("goblin_knifer") # as if its unit did not exist yet
	for slot in n: # cards without a 3D unit are shown but never played
		var ready:bool = main.deck.card_in(slot)!="goblin_knifer"
		check(input.is_ready(slot)==ready and ResourceLoader.exists("res://game/art/cards/face/%s.png"%CardFace.FACES[deck.card_in(slot)]),"card %d"%slot)
		if ready: continue
		input.show_slot(slot)
		var told:int = notes.size()
		check(not input.play_at(slot,field) and notes.size()==told+1,"unready tap")
		input.press(Vector2(220,860))
		input.move(Vector2(222,820))
		input.move(field)
		check(input.drag_slot==-1 and main.view.selected=="" and notes.size()==told+2,"unready pull")
		input.release(field)
	check(deck.plays==plays+1,"unready cards play nothing")
	main.sim.config.cards.goblin_knifer = hidden
	var all := CardDefs.load_all(256,24)
	for id in all: # the printed numbers are the real ones
		var def:Dictionary = all[id]
		var printed := [def.cost/1000]
		if def.kind=="unit": printed.append_array([def.attacks.attack.damage[0]/10,def.hp/10])
		check(CardFace.NUMBERS[id]==printed,id+" numbers")
	_peek(main)

# Holding a card shows its full version and never plays, turns or picks it.
func _peek(main):
	var input = main.card_input
	var dial = input.dial
	var plays:int = main.deck.plays
	for slot in main.deck.hand.size():
		check(ResourceLoader.exists("res://game/art/cards/full/%s.webp"%CardFace.FACES[main.deck.card_in(slot)]),"full card")
	input.show_slot(1)
	var side:Dictionary = dial.layout().filter(func(c): return c.k>.5 and c.k<1.5)[0]
	for at in [Vector2(220,860),side.at+Vector2(45,-40)]:
		input.press(at)
		for i in 15: input.advance(1./60.)
		check(input.peek_slot==-1,"short hold")
		for i in 10: input.advance(1./60.)
		check(input.peek_slot==(1 if at.x==220. else side.i),"hold shows the card")
		input.move(at+Vector2(8,8))
		check(input.peek_slot>=0 and input.drag_slot==-1,"trembling finger")
		main.hud.hand.refresh()
		input.release(at)
		for i in 90: input.advance(1./60.)
		check(input.peek_slot==-1 and input.selected==1 and main.deck.plays==plays,"letting go only closes it")
	input.press(Vector2(220,860)) # hold, then pull out
	for i in 30: input.advance(1./60.)
	input.move(Vector2(222,820))
	check(input.peek_slot==-1 and input.drag_slot==1,"pull after hold")
	input.move(Vector2(220,860))
	input.release(Vector2(220,860))
	input.press(Vector2(300,860)) # hold, then turn
	for i in 30: input.advance(1./60.)
	for x in [270,240,208]: input.move(Vector2(x,860))
	check(input.peek_slot==-1 and input.drag_slot==-1,"turn after hold")
	dial.stop()
	input.release(Vector2(208,860))
	for i in 90: input.advance(1./60.)
	check(input.selected==2,"fan turned")
	input.press(Vector2(220,860)) # turning at once never opens it
	input.move(Vector2(190,860))
	for i in 40: input.advance(1./60.)
	check(input.peek_slot==-1,"no peek while turning")
	input.release(Vector2(190,860))

# Every other map is drawn where the rules put it.
func _maps():
	for id in MapPool.IDS:
		var main = Main.instantiate()
		main.map_id = id
		root.add_child(main)
		main.clock.running = false
		var view = main.view
		var arena = main.sim.arena
		check(view.board.castles.size()==arena.tower_count() and view.board.bridges.size()==arena.bridge_count() and view.board.flags.size()==arena.bridge_count(),id+" pieces")
		check(view.board.roads.size()==4*arena.bridge_count()+int(view.board.dry),id+" roads")
		check(view.board.dry==(id=="open_field"),id+" river")
		for i in arena.tower_count():
			var c:Vector3 = view.board.castles[i].position
			check(c==view.world(arena.tower_slot(i).rect.get_center()),id+" tower")
			var head:Vector2 = view.project(c+Vector3.UP*5.)
			check(Rect2(8,86,424,672).has_point(head) and Rect2(8,86,424,672).has_point(view.project(c)),id+" tower on screen")
		for i in arena.bridge_count():
			var b:Rect2 = view.board.bridges[i]
			check(b.position*arena.tile==Vector2(arena.bridge_rect(i).position),id+" bridge")
		var spot:Vector2i = MapPool.free_tiles(arena,0,[Vector2i(3,20)])[0]
		main.card_input.show_slot(0)
		check(main.card_input.tap(view.project(view.world(arena.tile_center(spot.x,spot.y)))),id+" card can be played")
		for i in 400:
			main.clock.step_once()
			if i%5==0: view.frame_update()
		check(view.actors.size()>0,id+" runs")
		main.free()
		await process_frame

# Out of the deck, but kept working: a watch post stands, shoots and falls after its time; the spell strikes anywhere.
func _post_and_spell():
	var main = Main.instantiate()
	var cards := Main3d.ready_cards()
	cards.watch_post = CardDefs.load_all(256,24).watch_post
	main.config_overrides = {"cards":cards}
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var input = main.card_input
	var deck = main.deck
	var spot := func(x,y): return view.project(view.world(main.sim.arena.tile_center(x,y)))
	deck.hand[0] = "watch_post"
	var post := 0
	var storm:int = deck.hand.find("firestorm")
	main.sim.mana.mana[0] = 10000
	check(not input.play_at(post,spot.call(4,4)),"no post on enemy ground")
	check(input.play_at(post,spot.call(6,17)),"post placed")
	main.clock.step_once()
	view.frame_update()
	check(view.posts.size()==1 and view.actors.is_empty(),"post is drawn as a building")
	deck._ready_at[post] = 0
	main.sim.mana.mana[0] = 10000
	check(not input.play_at(post,spot.call(6,17)),"no post on a post")
	var shots := 0
	var struck := false
	while view.posts.size()>0 and main.sim.tick<900 and main.sim.winner()==-1:
		if not struck:
			for u in main.sim.units():
				if u.team==1 and u.is_active() and not struck:
					var hp:int = u.hp
					var foe = u
					check(input.play_at(storm,view.project(view.world(u.pos))),"spell on enemy ground")
					main.clock.step_once()
					struck = foe.hp<=hp-100 and view.effects.any(func(f): return f.kind=="bolt" and f.from.x==2.)
					check(struck,"spell strikes")
		main.clock.step_once()
		for ev in main.sim.last_events:
			shots += int(ev.type=="hit" and view.posts.has(ev.attacker))
		view.frame_update()
	check(struck and shots>0 and view.posts.is_empty(),"post shoots and falls")
	for card in Main3d.READY:
		view.select(card)
		view.frame_update()
	view.select("")
	main.free()
	await process_frame

func _solo_archer():
	var main = Main.instantiate()
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("wall_archer")
	check(main.card_input.play_at(slot,view.project(view.world(main.sim.arena.tile_center(2,15)))),"solo drop")
	var launched := 0
	var landed := 0
	for i in 180:
		main.clock.step_once()
		view.frame_update()
		landed += view.arrivals.size()
		for f in view.effects:
			if f.kind!="arrow": continue
			if f.t==i: launched+=1
			var shooter = main.sim.entity(f.flight.shooter)
			check(shooter!=null and main.sim.entity(f.flight.target_id)!=null and f.flight.matches(shooter,i-f.t),"solo flight still valid")
	check(launched>0 and not view.effects.any(func(f):return f.kind=="arrow"),"solo cleared")
	print("solo launches ",launched," arrivals ",landed)
	main.free()
	await process_frame

func _archer():
	var main = Main.instantiate()
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("wall_archer")
	check(Main3d.READY.has("wall_archer") and main.card_input.is_ready(slot),"archer card")
	var point:Vector2 = view.project(view.world(main.sim.arena.tile_center(2,17)))
	check(main.card_input.play_at(main.deck.hand.find("goblin_warrior"),view.project(view.world(main.sim.arena.tile_center(2,15)))),"front line")
	var control := Sim.new(main.sim.config,Demo.SEED)
	var enemy := Opponent.new(control,main.opponent_period,MapPool.free_tiles(control.arena,1,main.opponent_pattern),main.opponent_cards,Main3d.DeckRing.new(Demo.DECK))
	control.queue_command({"tick":0,"team":0,"card_id":"goblin_warrior","tile_x":2,"tile_y":15})
	var model := Unit.new("wall_archer")
	check(model.rig.model.tris()+model.arrow.mesh.get_faces().size()/3<=8000,"archer budget with arrow")
	for key in ["attack","double"]:
		var t:Dictionary = model.rig.timing[key]
		var spec:Dictionary = main.sim.config.cards.wall_archer.attacks[key]
		check(t.total==spec.total_ticks and t.hit_ticks==spec.hit_ticks,"archer timing "+key)
		for hit in spec.hit_ticks:
			var release:float = hit-Unit.Pose.ArcherMotion.FLIGHT
			model.show_pose(key,release-.01)
			check(model.arrow.visible and model.xf[16].origin.distance_to(model.xf[8].origin)<.001,"draw")
			model.show_pose(key,release)
			check(not model.arrow.visible,"released")
	model.free()
	var seen := {}
	var launched := {}
	for i in 260:
		if i==20:
			check(main.card_input.play_at(slot,point),"archer drop")
			control.queue_command({"tick":i,"team":0,"card_id":"wall_archer","tile_x":2,"tile_y":17})
		enemy.before_step(i)
		control.step()
		main.clock.step_once()
		view.frame_update()
		check(control.state_hash()==main.sim.state_hash(),"archer hash %d"%i)
		for f in view.effects:
			if f.kind!="arrow": continue
			var shooter = main.sim.entity(f.flight.shooter)
			check(shooter!=null and main.sim.entity(f.flight.target_id)!=null and i-f.t<4,"no orphan arrow")
			if i==f.t: launched[i] = f.flight.target_id
		for ev in main.sim.last_events:
			if ev.type!="hit" or not view.actors.has(ev.attacker): continue
			var a = view.actors[ev.attacker]
			if a.e.card_id!="wall_archer": continue
			check(view.arrivals.size()==1 and launched.get(i-4)==ev.target,"arrival at damage tick")
			if view.arrivals.size()!=1: continue
			var arr = view.arrivals[0]
			var target = view.actors.get(ev.target,view.towers.get(ev.target))
			var center:Vector3 = view.world(target.e.contact_point(a.e.pos))+Vector3.UP*1.05
			check(arr.tick==i and arr.release==i-4 and center.distance_to(arr.tip)<.001,"arrow body contact")
			check(int(a.time)==a.node.rig.timing[ev.attack].hit_ticks[ev.index],"archer hit pose")
			seen[ev.attack+str(ev.index)] = i
	print("archer arrivals ",seen)
	for k in ["attack0","double0","double1"]: check(seen.has(k),k)
	main.free()
	await process_frame

func _mace():
	var main = Main.instantiate()
	main.opponent_period = 10
	main.opponent_pattern = [Vector2i(2,12),Vector2i(3,12)]
	main.opponent_cards = ["swordsman","goblin_warrior"]
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("mace_knight")
	check(Main3d.READY.has("mace_knight") and main.card_input.is_ready(slot),"mace card")
	var control := Sim.new(main.sim.config,Demo.SEED)
	var enemy := Opponent.new(control,main.opponent_period,MapPool.free_tiles(control.arena,1,main.opponent_pattern),main.opponent_cards,Main3d.DeckRing.new(Demo.DECK))
	var point:Vector2 = view.project(view.world(main.sim.arena.tile_center(2,16)))
	check(main.card_input.play_at(slot,point),"mace drop")
	control.queue_command({"tick":0,"team":0,"card_id":"mace_knight","tile_x":2,"tile_y":16})
	var model := Unit.new("mace_knight")
	check(model.rig.model.tris()<=8000,"mace budget")
	for k in ["attack","slam"]:
		var t:Dictionary = model.rig.timing[k]
		var spec:Dictionary = main.sim.config.cards.mace_knight.attacks[k]
		check(t.total==spec.total_ticks and t.hit_ticks==spec.hit_ticks,"mace timing "+k)
	model.free()
	var normal := false
	var multi := false
	for i in 260:
		enemy.before_step(i)
		control.step()
		main.clock.step_once()
		view.frame_update()
		check(control.state_hash()==main.sim.state_hash(),"mace hash %d"%i)
		var victims := {}
		for ev in main.sim.last_events:
			if ev.type!="hit" or not view.actors.has(ev.attacker): continue
			var a = view.actors[ev.attacker]
			if a.e.card_id!="mace_knight": continue
			check(a.key==ev.attack and int(a.time)==a.e.def.attacks[ev.attack].hit_ticks[0],"mace hit pose")
			if ev.attack=="attack": normal = true
			if ev.attack=="slam": victims[ev.target] = true
		var waves := 0
		for f in view.effects:
			if f.kind!="slam" or f.t!=i: continue
			waves += 1
			check(is_equal_approx(f.wave.radius,42./24.) and is_equal_approx(f.wave.mesh.size.x,3.5),"slam radius")
		check(waves==(1 if victims.size()>0 else 0),"one wave at damage tick %d"%i)
		if waves: print("slam ",i," targets ",victims.keys())
		if victims.size()>=2: multi = true
	check(normal and multi,"attack and multi-target slam")
	main.free()
	await process_frame

func _ogre():
	var main = Main.instantiate()
	main.opponent_period = 55
	main.opponent_pattern = [Vector2i(2,12),Vector2i(2,12)]
	main.opponent_cards = ["swordsman","goblin_warrior"]
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("bone_ogre")
	check(Main3d.READY.has("bone_ogre") and main.card_input.is_ready(slot),"ogre card")
	var control := Sim.new(main.sim.config,Demo.SEED)
	var enemy := Opponent.new(control,main.opponent_period,MapPool.free_tiles(control.arena,1,main.opponent_pattern),main.opponent_cards,Main3d.DeckRing.new(Demo.DECK))
	var model := Unit.new("bone_ogre")
	check(model.rig.model.tris()<=8000,"ogre budget")
	var timing:Dictionary = model.rig.timing.attack
	var spec:Dictionary = main.sim.config.cards.bone_ogre.attacks.attack
	check(timing.total==40 and timing.total==spec.total_ticks and timing.hit_ticks==[16] and timing.hit_ticks==spec.hit_ticks,"ogre attack")
	for action in model.rig.timing:
		var error := 0.
		for i in range(model.rig.timing[action].total*4):
			model.show_pose(action,i*.25)
			var free:bool = action=="sweep" and i>0 and i*.25<Unit.Pose.OgreMotion.CATCH[1]
			if action=="sweep" and i*.25>=8. and i*.25<=20.: # truly one-handed
				check(model.xf[5].origin.distance_to(model.xf[16]*(Vector3.RIGHT*model.rig.model.GRIP))>.25,"open left hand")
			for hand in ([8] if free else [5,8]):
				var fixed:Vector3 = model.xf[16]*(Vector3.RIGHT*model.rig.model.GRIP*(1 if hand==5 else -1))
				error = maxf(error,model.xf[hand].origin.distance_to(fixed))
		check(error<.00001,"grip "+action)
	check(model.rig.timing.sweep==timing,"sweep keeps the attack timing")
	model.free()
	var blows := []
	var pierced := false
	var normal := false
	for i in 300:
		if i==60:
			var point:Vector2 = view.project(view.world(main.sim.arena.tile_center(2,15)))
			check(main.card_input.play_at(slot,point),"ogre drop")
			control.queue_command({"tick":i,"team":0,"card_id":"bone_ogre","tile_x":2,"tile_y":15})
		enemy.before_step(i)
		control.step()
		main.clock.step_once()
		view.frame_update()
		check(control.state_hash()==main.sim.state_hash(),"ogre hash %d"%i)
		var hits := []
		for ev in main.sim.last_events:
			if ev.type!="hit" or not view.actors.has(ev.attacker): continue
			var a = view.actors[ev.attacker]
			if a.e.card_id!="bone_ogre": continue
			check(a.key in ["attack","sweep"] and a.time==16,"ogre contact")
			if not ev.get("pierce",false): blows.append(a.key)
			var target = view.actors.get(ev.target,view.towers.get(ev.target))
			if ev.get("pierce",false): pierced = true
			else: normal = true
			hits.append(view.world(target.e.contact_point(a.e.pos))+Vector3.UP*1.05)
		var trails := 0
		for f in view.effects:
			if f.kind=="pierce" and f.t==i:
				trails += 1
				check(hits.size()==2 and f.from==hits[0] and f.p==hits[1],"pierce endpoints")
				print("ogre pierce ",i)
		check(trails==(1 if hits.size()==2 else 0),"pierce only on second hit %d"%i)
	check(normal and pierced,"ogre normal and pierce")
	print("ogre blows ",blows)
	check(blows.size()>=3 and blows[0]=="sweep","ogre opens with the sweep")
	for i in range(1,blows.size()): check(blows[i]!=blows[i-1],"sweep and slam take turns")
	main.free()
	await process_frame

# One card, two goblins; both stab at tick 6 and the rules run as without a view.
func _knifer():
	var main = Main.instantiate()
	main.opponent_period = 55
	main.opponent_pattern = [Vector2i(2,12),Vector2i(2,12)]
	main.opponent_cards = ["swordsman","goblin_warrior"]
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("goblin_knifer")
	var control := Sim.new(main.sim.config,Demo.SEED)
	var enemy := Opponent.new(control,main.opponent_period,MapPool.free_tiles(control.arena,1,main.opponent_pattern),main.opponent_cards,Main3d.DeckRing.new(Demo.DECK))
	var model := Unit.new("goblin_knifer")
	check(model.rig.model.tris()<=6500,"knifer budget")
	var timing:Dictionary = model.rig.timing.attack
	var spec:Dictionary = main.sim.config.cards.goblin_knifer.attacks.attack
	check(timing.total==18 and timing.total==spec.total_ticks and timing.hit_ticks==[6] and timing.hit_ticks==spec.hit_ticks,"knifer attack")
	for action in model.rig.timing:
		for i in range(model.rig.timing[action].total*4):
			model.show_pose(action,i*.25)
			var tip:Vector3 = model.xf[8]*(model.rig.blade_b-model.rig.J[8])
			check(tip.y>-.02,"dagger above ground "+action)
	model.free()
	var stabbed := {}
	for i in 300:
		if i==60:
			check(main.card_input.play_at(slot,view.project(view.world(main.sim.arena.tile_center(2,15)))),"knifer drop")
			control.queue_command({"tick":i,"team":0,"card_id":"goblin_knifer","tile_x":2,"tile_y":15})
		enemy.before_step(i)
		control.step()
		main.clock.step_once()
		view.frame_update()
		check(control.state_hash()==main.sim.state_hash(),"knifer hash %d"%i)
		if i==62: check(view.actors.values().filter(func(a): return a.e.card_id=="goblin_knifer").size()==2,"one card, two goblins")
		for ev in main.sim.last_events:
			if ev.type!="hit" or not view.actors.has(ev.attacker): continue
			var a = view.actors[ev.attacker]
			if a.e.card_id!="goblin_knifer": continue
			check(a.key=="attack" and a.time==6,"knifer contact")
			stabbed[ev.attacker] = true
	print("knifer stabbers ",stabbed.size())
	check(stabbed.size()>=1,"knifer stabs")
	main.free()
	await process_frame

func _pike():
	var main = Main.instantiate()
	main.opponent_period = 55
	main.opponent_pattern = [Vector2i(2,12),Vector2i(2,12)]
	main.opponent_cards = ["swordsman","goblin_warrior"]
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("pikeman")
	var control := Sim.new(main.sim.config,Demo.SEED)
	var enemy := Opponent.new(control,main.opponent_period,MapPool.free_tiles(control.arena,1,main.opponent_pattern),main.opponent_cards,Main3d.DeckRing.new(Demo.DECK))
	var model := Unit.new("pikeman")
	check(model.rig.model.tris()<=6500,"pike budget")
	var timing:Dictionary = model.rig.timing.attack
	var spec:Dictionary = main.sim.config.cards.pikeman.attacks.attack
	check(timing.total==24 and timing.total==spec.total_ticks and timing.hit_ticks==[10] and timing.hit_ticks==spec.hit_ticks,"pike attack")
	for action in model.rig.timing:
		for i in range(model.rig.timing[action].total*4):
			model.show_pose(action,i*.25)
			var tip:Vector3 = model.xf[5]*(model.rig.blade_b-model.rig.J[5])
			check(tip.y>-.02,"spear above ground "+action)
	model.free()
	var stabbed := {}
	for i in 300:
		if i==60:
			check(main.card_input.play_at(slot,view.project(view.world(main.sim.arena.tile_center(2,15)))),"pike drop")
			control.queue_command({"tick":i,"team":0,"card_id":"pikeman","tile_x":2,"tile_y":15})
		enemy.before_step(i)
		control.step()
		main.clock.step_once()
		view.frame_update()
		check(control.state_hash()==main.sim.state_hash(),"pike hash %d"%i)
		if i==62: check(view.actors.values().filter(func(a): return a.e.card_id=="pikeman").size()==1,"one card, one pikeman")
		for ev in main.sim.last_events:
			if ev.type!="hit" or not view.actors.has(ev.attacker): continue
			var a = view.actors[ev.attacker]
			if a.e.card_id!="pikeman": continue
			check(a.key=="attack" and a.time==10,"pike contact")
			stabbed[ev.attacker] = true
	print("pike thrusters ",stabbed.size())
	check(stabbed.size()>=1,"pike stabs")
	main.free()
	await process_frame

# A fallen side tower opens its part of the enemy half, on screen as in the rules.
func _open_ground():
	var main = Main.instantiate()
	root.add_child(main)
	main.clock.running = false
	var view = main.view
	var slot:int = main.deck.hand.find("swordsman")
	var at:Vector2 = view.project(view.world(main.sim.arena.tile_center(3,9)))
	check(not main.card_input.play_at(slot,at),"closed ground")
	for t in main.sim.towers():
		if t.team==1 and t.tower_kind=="side" and t.lane==0: t.hp = 0
	main.clock.step_once()
	view.frame_update()
	check(main.hud.hand._note!="" and main.hud.hand._note_left>0,"ground notice")
	view.select("swordsman")
	view.frame_update()
	view.select("")
	check(not main.card_input.play_at(slot,view.project(view.world(main.sim.arena.tile_center(14,9)))),"other side stays closed")
	check(main.card_input.play_at(slot,at),"open ground")
	main.clock.step_once()
	view.frame_update()
	check(view.actors.values().any(func(a): return a.e.team==0 and a.pos.is_equal_approx(view.world(main.sim.arena.tile_center(3,9)))),"stands on enemy ground")
	main.free()
	await process_frame

# The opening shot: time stands still, the camera lands on the battle view
# without a jump, nothing blocks the lens, and a tap skips it.
func _intro():
	for id in MapPool.IDS:
		var main = Main.instantiate()
		main.map_id = id
		main.intro = true
		root.add_child(main)
		main.set_process(false)
		main.clock.set_process(false)
		var view = main.view
		check(not main.clock.running and not main.hud.hand.visible,"waits "+id)
		var trees := []
		for node in view.board.get_children():
			if node is MultiMeshInstance3D and node.multimesh.mesh is CylinderMesh: trees.append(node.multimesh)
		var points := []
		for x in [0.,9.,18.]:
			for z in [0.,14.,28.]: points.append(Vector3(x,0,z))
		var last := []
		var blocked := false
		for i in 97: # every 1/30 s
			view.intro(i/96.)
			var eye:Vector3 = view.cam.global_position+view.cam.global_basis.y*view.cam.v_offset
			if view.cam.projection==Camera3D.PROJECTION_PERSPECTIVE and eye.y<8.:
				for mm in trees:
					for k in mm.instance_count:
						var at:Transform3D = mm.get_instance_transform(k)
						var size := at.basis.get_scale()
						blocked = blocked or not (eye.y>at.origin.y+size.y*.5+.1 or Vector2(eye.x-at.origin.x,eye.z-at.origin.z).length()>size.x*.5+.25)
			for keep in main.sim.towers():
				if keep.tower_kind=="keep" and i<40:
					check(not view.cam.is_position_behind(view.world(keep.pos)) or keep.team==0,"enemy keep in front "+id)
		check(not blocked,"lens in a tree "+id)
		view.intro(.999999)
		last = points.map(func(p): return view.project(p))
		view.intro(1.)
		for k in points.size(): check(last[k].distance_to(view.project(points[k]))<2.5,"lands without a jump "+id)
		if id=="classic": print("landing ",range(points.size()).map(func(k): return snappedf(last[k].distance_to(view.project(points[k])),.01)))
		for i in 200: main.play_intro(1./60.)
		check(main.sim.tick==0 and main.hud.hand.visible,"no time passes "+id)
		if id=="classic": # a second run, skipped by a tap
			main._start_intro()
			var tap := InputEventMouseButton.new()
			tap.button_index = MOUSE_BUTTON_LEFT
			tap.pressed = true
			main._input(tap)
			check(main._shot==main.INTRO,"tap skips")
		for i in 60: main.play_intro(1./60.)
		check(main.clock.running and main.hud.hand.position.y==0. and main._shot<0.,"match starts "+id)
		main.free()
		await process_frame

func _run():
	await _intro()
	await _open_ground()
	await _knifer()
	await _pike()
	await _ogre()
	await _mace()
	await _archer()
	await _solo_archer()
	await _maps()
	await _post_and_spell()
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
		var guard = view.board.garrison[i]
		check(guard.get_parent()==tower and guard.visible and guard.keep==(arena.tower_slot(i).kind=="keep") and guard.team==arena.tower_slot(i).team,"guard")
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
	_fan(main)
	var seen := {}
	for i in 300:
		if i==30:
			main.card_input.show_slot(0)
			check(main.card_input.selected==0,"select")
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
	var shots := 0
	var stages := {}
	var limit:int = main.sim.config.match_ticks+main.sim.config.overtime_ticks
	while main.sim.winner()==-1 and main.sim.tick<limit:
		enemy.before_step(control.tick)
		control.step()
		main.clock.step_once()
		view.frame_update()
		for t in view.towers.values():
			var hp:int = t.e.hp
			var full:int = t.e.def.hp
			var stage := 3 if hp<=0 else 2 if hp*3<=full else 1 if hp*3<=full*2 else 0
			if t.wreck.level!=stage or t.node.get_child(0).visible!=(stage==0) or t.wreck.visible!=(stage>0): check(false,"damage stage")
			stages[stage] = true
		for ev in main.sim.last_events:
			if ev.type=="hit" and view.towers.has(ev.attacker):
				var guard = view.towers[ev.attacker].guard
				var dir:Vector3 = view.world(main.sim.entity(ev.target).pos)-guard.get_parent().position if main.sim.entity(ev.target) else Vector3.ZERO
				if dir!=Vector3.ZERO: check(absf(angle_difference(guard.yaw,atan2(dir.x,dir.z)))<.45,"guard aims")
				check(guard.pull_prev>.95 and guard.pull<.1 and not guard.loaded,"guard shoots on the hit tick")
				shots += 1
			if ev.type=="tower_destroyed":
				var node = view.towers[ev.id].node
				check(not node.get_child(0).visible and node.get_child(1).visible,"rubble")
				destroyed += 1
		if main.sim.tick%100==0: await process_frame
	check(shots>20,"tower shots")
	check(stages.size()==4,"every damage stage seen")
	for i in 60: view._process(.1) # the winning blow is shown to its end
	for t in view.towers.values():
		if t.e.hp<=0: check(t.wreck.settled and not t.guard.visible,"last keep falls after the match")
	for t in view.towers.values():
		var w = t.wreck
		var end := 100000
		if w.level<3: w.damage(0,1,end)
		w.settled = false
		for later in [0.,3.,9.,20.,47.,100.]:
			w.present(w.began[3]+later)
			var sound := true
			for b in w.boxes.size():
				var xf:Transform3D = w._box(w.boxes[b],w.began[3]+later,b)
				sound = sound and xf.is_finite() and xf.origin.y>-.05 and (later<47. or w.boxes[b].crack>0 or w.boxes[b].stay or xf.origin.y<1.3)
			check(sound,"bricks end on the ground")
		check(w.settled,"wreck settles")
	for t in view.towers.values():
		view.frame_update()
		check(t.guard.visible==(t.e.hp>0) or view.clock.last_tick()-t.guard.left_at<t.guard.LEAVE,"guard leaves the ruins")
	check(control.state_hash()==main.sim.state_hash(),"final hash")
	check(main.sim.winner()!=-1 and main.sim.winner()==control.winner(),"winner")
	print("finished tick=",main.sim.tick," winner=",main.sim.winner()," destroyed=",destroyed)
	print("checks: %d, failures: %d"%[checks,failures])
	quit(int(failures>0))
