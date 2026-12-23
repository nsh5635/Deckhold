extends Node2D
const Meadow = preload("meadow.gd")
const Unit = preload("unit_model.gd")
const Post = preload("post_model.gd")
const Anim = preload("res://game/view/unit_anim.gd")
const Layout = preload("res://game/view/layout.gd")
const COLORS = [Color("#2385ff"),Color("#ff4735")]
const SCREEN = Vector2(440,672) # the arena on screen
const FULL = Vector2(Layout.SCREEN_W,Layout.SCREEN_H) # the map runs on behind the hand and status bar
const OFFSET = Vector2(0,Layout.ARENA_Y)
const RES = 3
var vp := SubViewport.new()
var board := Meadow.new()
var cam := Camera3D.new()
var sim
var clock
var towers := {}
var actors := {}
var posts := {} # buildings: id -> {"e","node","dead"}
var effects := []
const SlamWave = preload("slam_wave.gd")
const Summon = preload("summon.gd")
var arrival := true # units rise from their card (summon.gd) instead of a see-through ghost
var summons := []
const Flight = preload("arrow_flight.gd")
var arrivals := []
var ghost
var selected := ""
var low := false
var debug_orbit := false
var yaw := 1.24
var shake_until := -1
var after := 0. # ticks shown since the match ended, so the last keep still falls
var lens_y := 0. # keeps the arena in its place inside the full picture
var shadow_mesh := PlaneMesh.new()
var shadow_mats := []
var overlay := Node2D.new()
var neutral := Color("#fff0b4")

func setup(game,timer):
	sim = game
	clock = timer
	vp.size = Vector2i(FULL*RES)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp.add_child(board)
	board.build(sim.arena)
	vp.add_child(cam)
	cam.far = 100
	var display := Sprite2D.new()
	display.centered = false
	display.texture = vp.get_texture()
	display.scale = Vector2.ONE/RES
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(display)
	add_child(overlay)
	overlay.draw.connect(_overlay)
	for i in sim.towers().size():
		var e = sim.towers()[i]
		towers[e.id] = {"e":e,"node":board.castles[i],"guard":board.garrison[i],"wreck":board.wrecks[i]}
	shadow_mesh.size = Vector2(.99,.99)
	var sh := Shader.new()
	sh.code = """shader_type spatial;render_mode unshaded,depth_draw_never;
	uniform vec3 team:source_color;
	void fragment(){vec2 d=(UV-.5)*2.;float r=length(d);
	float dark=.84*pow(max(0.,1.-dot(d*vec2(1.,1.2),d*vec2(1.,1.2))),2.1);
	float ring=smoothstep(.70,.76,r)*(1.-smoothstep(.86,.94,r))*.9;
	ALBEDO=mix(vec3(.028,.038,.015),team,ring);ALPHA=max(dark,ring);}"""
	for color in COLORS: # soft contact shadow inside a team ring
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("team",color)
		shadow_mats.append(mat)
	sim.tick_finished.connect(_tick)
	debug_orbit = OS.is_debug_build() and "orbit" in OS.get_cmdline_user_args()
	low = "low" in OS.get_cmdline_user_args()
	_camera()

func world(p:Vector2i)->Vector3:
	return Vector3(p.x,0,p.y)/sim.arena.tile

func project(p:Vector3)->Vector2:
	return cam.unproject_position(p)/RES

func screen_to_tile(point:Vector2)->Vector2i:
	var bad := Vector2i(-1,-1)
	if not Rect2(OFFSET,SCREEN).has_point(point): return bad
	var uv := point*RES
	var at = Plane(Vector3.UP,0.).intersects_ray(cam.project_ray_origin(uv),cam.project_ray_normal(uv))
	if at==null: return bad
	var cell := Vector2i(floori(at.x),floori(at.z))
	return cell if sim.arena.tile_in_bounds(cell.x,cell.y) else bad

func _camera():
	var a = sim.arena
	var center := Vector3(a.cols*.5,0,a.rows*.5)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = .05
	cam.far = 100
	board.sun.directional_shadow_max_distance = Meadow.SHADOW_FAR
	cam.size = maxf(a.cols+3.3,(a.rows+2.)*.85*SCREEN.x/SCREEN.y)*SCREEN.y/SCREEN.x
	var eye := Vector3(0, .845,.535).normalized()
	if low:
		center = world(a.bridge_rect(0).get_center())+Vector3.UP*.87
		eye = Vector3(sin(yaw),.48,cos(yaw)).normalized()
		cam.size = 9.8
	lens_y = (OFFSET.y+SCREEN.y*.5-FULL.y*.5)*cam.size/SCREEN.y
	cam.size *= FULL.y/SCREEN.y
	cam.v_offset = lens_y
	cam.position = center+eye*42.
	cam.look_at_from_position(cam.position,center)

# Opening shot, t = 0..1: from low behind our keep, over the field, up to the
# battle camera. The lens narrows while the camera backs off, so the perspective
# picture ends as the flat one and the switch at t = 1 is not seen.
func intro(t:float):
	_camera()
	if t>=1.: return
	var a = sim.arena
	var size := cam.size
	var offset := lens_y/size
	var pitch := lerpf(deg_to_rad(19.),atan2(.845,.535),smoothstep(.2,1.,t))
	var focus := Vector3(a.cols*.5,1.4,a.rows-6.).lerp(Vector3(a.cols*.5,0,a.rows*.5),smoothstep(0.,.72,t))
	size = lerpf(14.5,size,smoothstep(.12,1.,t))
	var away := 15.*pow(2000./15.,smoothstep(.3,1.,t))
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = rad_to_deg(2.*atan(size*.5/away))
	cam.near = maxf(.1,away-60.)
	cam.far = away+140.
	board.sun.directional_shadow_max_distance = away+Meadow.SHADOW_FAR
	lens_y = offset*size
	cam.v_offset = lens_y
	cam.look_at_from_position(focus+Vector3(0,sin(pitch),cos(pitch))*away,focus)

func _unhandled_input(event):
	if debug_orbit and event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		low = true
		yaw += event.relative.x*.008
		_camera()

func select(card:String):
	selected = card
	if ghost: ghost.queue_free()
	ghost = null
	if card=="": return
	var kind:String = sim.config.cards[card].kind
	if kind=="building":
		ghost = Post.new(0)
		board.add_child(ghost)
		ghost.hide()
	elif kind=="unit":
		ghost = Unit.new(card,true)
		board.add_child(ghost)
		ghost.scale = Vector3.ONE*Unit.Pose.SCALE
		ghost.rotation.y = PI
		_ghost(ghost,true)
		ghost.hide()

func _ghost(model,active:bool):
	var mesh = model.sk.get_child(0)
	if active:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(.53,.84,1.,.42)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.set_meta("normal",mesh.material_override)
		mesh.material_override = mat
		mesh.material_overlay = null
	elif mesh.has_meta("normal"):
		mesh.material_override = mesh.get_meta("normal")
		mesh.remove_meta("normal")
		mesh.material_overlay = mesh.get_meta("team_outline")

func _spawn(e):
	var model := Unit.new(e.card_id,e.team==0)
	board.add_child(model)
	var shadow := MeshInstance3D.new()
	shadow.mesh = shadow_mesh
	shadow.material_override = shadow_mats[e.team]
	shadow.position.y = .009
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(shadow)
	model.scale = Vector3.ONE*Unit.Pose.SCALE
	model.rotation.y = PI if e.team==0 else 0.
	model.position = world(e.pos)
	actors[e.id] = {"e":e,"node":model,"prev":model.position,"pos":model.position,
		"freeze":-1,"hurt":-100,"dead":-1,"key":"idle","time":0.,"walk_start":model.position,
		"yaw":model.rotation.y,"yaw_prev":model.rotation.y,"heading":Vector3.ZERO,"side":0.,"side_prev":0.,
		"blow":0,"blow_at":-100,"blow_time":0}
	if e.is_active(): return
	if not arrival:
		_ghost(model,true)
		return
	var show := Summon.new(e,COLORS[e.team])
	board.add_child(show)
	show.position = model.position
	actors[e.id].show = show
	actors[e.id].born = sim.tick
	summons.append({"node":show,"born":sim.tick})

func _tick(tick:int,events:Array):
	for e in sim.units():
		if e.building:
			if not posts.has(e.id):
				var post := Post.new(e.team)
				board.add_child(post)
				post.position = world(e.pos)
				posts[e.id] = {"e":e,"node":post,"born":tick,"dead":-1}
			continue
		if not actors.has(e.id): _spawn(e)
		var a = actors[e.id]
		a.prev = a.pos
		a.pos = world(e.pos)
		if e.walk_elapsed>0 and (e.walk_elapsed-1)%e.def.walk_step==0:
			a.walk_start = a.prev
		_face(a)
		if a.node.rig.ogre: _pair(a,tick)
		if e.attack_name()=="slam" and e.phase_elapsed in e.def.attacks.slam.hit_ticks:
			var wave := SlamWave.new(float(e.def.attacks.slam.area_radius)/sim.arena.tile)
			board.add_child(wave)
			wave.position = a.pos+Vector3.UP*.06
			effects.append({"kind":"slam","t":tick,"p":wave.position,"wave":wave})
			shake_until = maxi(shake_until,tick+4)
	_arrows(tick,events)
	for t in towers.values():
		var foe = sim.entity(t.e.target_id)
		if t.wreck.damage(t.e.hp,t.e.def.hp,tick):
			t.node.get_child(0).hide()
			shake_until = maxi(shake_until,tick+3)
		t.guard.follow(t.e,world(foe.pos)-t.node.position if foe else Vector3.ZERO)
	var first_hit := {}
	for ev in events:
		match ev.type:
			"deployed":
				if actors.has(ev.id): _ghost(actors[ev.id].node,false)
			"death":
				if actors.has(ev.id): actors[ev.id].dead = tick
				if posts.has(ev.id): _fall(posts[ev.id],tick)
			"expired":
				if posts.has(ev.id): _fall(posts[ev.id],tick)
			"spell":
				_fx("bolt",world(Vector2i(ev.x,ev.y)),tick,Vector3(float(ev.radius)/sim.arena.tile,0,0))
				shake_until = tick+6
			"tower_destroyed":
				towers[ev.id].guard.leave(tick)
				shake_until = tick+7
			"hit":
				var target = actors.get(ev.target,towers.get(ev.target,posts.get(ev.target)))
				if target==null: continue
				var at:Vector3 = world(target.e.pos)+Vector3.UP*1.05
				if actors.has(ev.target): target.hurt = tick
				if towers.has(ev.attacker): _fx("shot",at,tick,towers[ev.attacker].guard.muzzle())
				if posts.has(ev.attacker): _fx("shot",at,tick,posts[ev.attacker].node.muzzle())
				if actors.has(ev.attacker):
					var attacker = actors[ev.attacker]
					if ev.get("attack","")!="spin": attacker.freeze = tick
					at = world(target.e.contact_point(attacker.e.pos))+Vector3.UP*1.05
					if not attacker.node.rig.profile.bow: at += (attacker.pos-at).normalized()*.4
					if attacker.node.rig.ogre:
						var center := world(target.e.contact_point(attacker.e.pos))+Vector3.UP*1.05
						if not ev.get("pierce",false):
							first_hit[ev.attacker] = center
						elif first_hit.has(ev.attacker):
							_fx("pierce",center,tick,first_hit[ev.attacker])
				_fx("spark",at,tick)
				if ev.get("heavy",false):
					shake_until = tick+4
					_fx("dust",Vector3(at.x,.1,at.z),tick)
			"state_change":
				if ev.state in ["fall","knockback"] and actors.has(ev.id):
					_fx("dust",actors[ev.id].pos,tick+10)
	for f in effects:
		if f.kind=="slam" and tick-f.t>=10: f.wave.queue_free()
	effects = effects.filter(func(f):return tick-f.t<(18 if f.kind=="bolt" else 10))

# The ogre alternates a one-handed sweep and the two-handed slam. Only the look
# differs: both are the same attack to the rules. After a pause it sweeps first.
func _pair(a:Dictionary,tick:int):
	if a.e.attack_name()=="": return
	if tick-a.blow_at>10: a.blow = 0
	elif tick-a.blow_at>1 or a.e.phase_elapsed<a.blow_time: a.blow = 1-a.blow
	a.blow_at = tick
	a.blow_time = a.e.phase_elapsed

# Walkers move only every walk_step ticks, so the heading is averaged over steps.
# Facing the target on the ticks in between made units shake left and right.
func _face(a:Dictionary):
	var e = a.e
	var walking:bool = e.walk_elapsed>0
	var attack:String = e.attack_name()
	a.yaw_prev = a.yaw
	a.side_prev = a.side
	a.side = move_toward(a.side,.28 if not a.node.rig.ogre and attack in ["attack","special","smash"] else 0.,.07)
	a.heading = a.heading*.8+(a.pos-a.prev) if walking else Vector3.ZERO
	if e.status_name()!="none" or attack=="spin": return
	var dir:Vector3 = a.heading
	var target = sim.entity(e.target_id)
	if not walking and target: dir = world(target.contact_point(e.pos))-a.pos
	if dir.length_squared()>.0004:
		a.yaw = lerp_angle(a.yaw,atan2(dir.x,dir.z),.3 if walking else .55)

# Resolve against the actual hit events before discarding a killed target.
func _arrows(tick:int,events:Array):
	arrivals.clear()
	for f in effects.duplicate():
		if f.kind!="arrow": continue
		var flight = f.flight
		var target = sim.entity(flight.target_id)
		var source = sim.entity(flight.shooter)
		var due:bool = tick==f.t+Flight.TICKS
		if due:
			for ev in events:
				if ev.type=="hit" and ev.attacker==flight.shooter and ev.target==flight.target_id:
					var victim = actors.get(ev.target,towers.get(ev.target,posts.get(ev.target)))
					flight.aim(world(victim.e.contact_point(actors[ev.attacker].e.pos)))
					flight.present(Flight.TICKS)
					arrivals.append({"attacker":ev.attacker,"target":ev.target,"release":f.t,"tick":tick,"tip":flight.tip()})
		if due or not target or not source or not flight.matches(source,tick-f.t):
			effects.erase(f)
			flight.hide()
			flight.queue_free()
		else:
			flight.aim(world(target.contact_point(source.pos)))
	for a in actors.values():
		var e = a.e
		if a.dead>=0 or not a.node.rig.profile.bow: continue
		var key:String = e.attack_name()
		var target = sim.entity(e.target_id)
		if key=="" or not target: continue
		if e.phase_elapsed+Flight.TICKS not in e.def.attacks[key].hit_ticks: continue
		var angle:float = a.yaw_prev
		var root_xf := Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*Unit.Pose.SCALE),a.pos)
		root_xf.origin += root_xf.basis.x.normalized()*a.side_prev
		var joints:Array = a.node.rig.pose(key,e.phase_elapsed-.001)
		var flight := Flight.new()
		board.add_child(flight)
		flight.launch(e,root_xf*joints[5].origin,world(target.contact_point(e.pos)))
		effects.append({"kind":"arrow","t":tick,"flight":flight})

func _fx(kind:String,p:Vector3,t:int,from:=Vector3.ZERO):
	effects.append({"kind":kind,"p":p,"t":t,"from":from})

func _process(delta):
	if sim.winner()!=-1: after += delta*20.
	frame_update()

func frame_update():
	var tick:int = clock.last_tick()
	var alpha:float = clock.alpha
	var now := tick+alpha+after
	if not board.dry: board.water.mesh.material.set_shader_parameter("seconds",now/20.)
	for i in board.flags.size():
		var owner:int = sim.bridge_owner(i)
		board.flags[i].material_override.albedo_color = COLORS[owner] if owner in [0,1] else neutral
	cam.h_offset = .028*maxf(0,shake_until-now)*sin(now*5.)
	cam.v_offset = lens_y+.017*maxf(0,shake_until-now)*cos(now*4.)
	for t in towers.values():
		t.guard.present(alpha,now)
		t.wreck.present(now)
	for id in posts.keys():
		var p = posts[id]
		if not p.node.present(now-p.born,float(p.e.def.spawn_delay_ticks),now-p.dead if p.dead>=0 else -1.,now):
			p.node.queue_free()
			posts.erase(id)
	for id in actors.keys():
		var a = actors[id]
		var e = a.e
		var m:Unit = a.node
		var pose := Anim.pose(e,tick)
		var key:String = e.attack_name() if pose.kind=="attack" else pose.name
		if key=="attack" and m.rig.ogre and a.blow==0: key = "sweep"
		var time:float = pose.t+alpha
		m.position = a.pos
		m.rotation.x = 0.
		if a.dead<0: m.scale = Vector3.ONE*Unit.Pose.SCALE
		m.rotation.y = lerp_angle(a.yaw_prev,a.yaw,alpha)
		if a.dead>=0:
			key = "death"
			time = now-a.dead
			if time>=m.rig.timing.death.total:
				m.queue_free()
				actors.erase(id)
				continue
			m.scale = Vector3.ONE*maxf(.01,Unit.Pose.SCALE*(1.-smoothstep(.74,1.,time/m.rig.timing.death.total)))
		elif key=="walk":
			var step:int = e.def.walk_step
			var phase:float = ((e.walk_elapsed-1)%step+alpha)/step
			m.position = a.walk_start.lerp(a.pos,phase)
			time = maxf(0.,e.walk_elapsed-1+alpha)
			if m.rig.knifer: time += e.id%2*m.rig.timing.walk.total*.5 # a pair runs out of step
		elif key=="knockback": m.position = a.prev.lerp(a.pos,alpha)
		elif key=="idle" and now-a.hurt<m.rig.timing.hit.total:
			key = "hit"
			time = now-a.hurt
		elif a.freeze==tick: time = pose.t
		m.position += m.basis.x.normalized()*lerpf(a.side_prev,a.side,alpha)
		if a.dead<0 and key not in ["knockback","walk"] and now-a.hurt<3.:
			m.position -= m.basis.z.normalized()*.115*sin(PI*(now-a.hurt)/3.)
		if a.has("show"):
			if e.is_active(): a.erase("show")
			else:
				var at:Array = a.show.pose(now-a.born)
				m.position.y += at[0]
				m.scale = Vector3.ONE*at[1]*Unit.Pose.SCALE
				m.rotation.x = at[2]*(-1. if e.team==0 else 1.) # head towards the top of the picture
		a.key = key
		a.time = time
		m.show_pose(key,time)
	for s in summons.duplicate():
		s.node.present(now-s.born)
		if s.node.over(now-s.born):
			s.node.queue_free()
			summons.erase(s)
	for effect in effects:
		if effect.kind=="arrow": effect.flight.present(now-effect.t)
		if effect.kind=="slam": effect.wave.present(now-effect.t)
	if ghost:
		var cell := screen_to_tile(get_global_mouse_position())
		ghost.visible = sim.play_problem(0,selected,cell.x,cell.y) in ["","no_mana"]
		if ghost.visible: ghost.position = world(sim.arena.tile_center(cell.x,cell.y))
	overlay.queue_redraw()

func _overlay():
	var spell:Dictionary = sim.config.cards.get(selected,{}).get("spell",{})
	if not spell.is_empty(): # where it will strike
		var cell := screen_to_tile(get_global_mouse_position())
		if cell.x>=0:
			var c := world(sim.arena.tile_center(cell.x,cell.y))
			overlay.draw_colored_polygon(_circle(c,float(spell.radius)/sim.arena.tile),Color(1.,.55,.16,.36))
			overlay.draw_polyline(_circle(c,float(spell.radius)/sim.arena.tile),Color(1.,.85,.45,.95),2.,true)
	elif selected!="":
		for x in sim.arena.cols:
			for y in sim.arena.rows:
				if sim.play_problem(0,selected,x,y) in ["","no_mana"]:
					var points := PackedVector2Array()
					for q in [Vector3.ZERO,Vector3.RIGHT,Vector3(1,0,1),Vector3.BACK]:
						points.append(project(Vector3(x,.03,y)+q))
					overlay.draw_colored_polygon(points,Color(.13,.69,1.,.21))
					overlay.draw_circle(project(Vector3(x+.5,.04,y+.5)),1.,Color(.77,.96,1.,.69))
	for t in towers.values():
		if t.e.hp>0:
			_bar(t.e,t.node.position+Vector3.UP*(5.55 if t.e.tower_kind=="keep" else 4.4),33.)
	for p in posts.values():
		if p.dead>=0 or not p.e.is_active(): continue
		var at:Vector3 = p.node.position+Vector3.UP*4.6
		_bar(p.e,at,28.)
		var q := project(at).round()+Vector2(-14,2) # time it still stands
		overlay.draw_rect(Rect2(q-Vector2.ONE,Vector2(30,4)),Color("#352f2c"))
		overlay.draw_rect(Rect2(q,Vector2(28.*p.e.life_left/p.e.def.life_ticks,2)),Color("#ffe08a"))
	for a in actors.values():
		if a.dead>=0: continue
		var m:Unit = a.node
		if a.e.is_active(): _bar(a.e,m.position+Vector3.UP*(4.82 if m.rig.ogre else (3.8 if m.rig.mace else 2.62)),24.)
		if not m.rig.profile.bow and a.key in ["attack","sweep","special","smash","spin","slam"]:
			var hits:Array = m.rig.timing[a.key].hit_ticks
			if a.key!="spin" and m.rig._nearest(a.time,hits)>2.2: continue
			var last := Vector2.ZERO
			for j in 7:
				var hand := 16 if m.rig.ogre else (5 if m.rig.mace else 8)
				var xf = m.rig.pose(a.key,maxf(0,a.time-j*.24))[hand]
				var tip:Vector3 = xf*(Vector3.RIGHT*(.6 if a.key=="sweep" else 0.)) if m.rig.ogre else xf*(m.rig.blade_b-m.rig.J[hand])
				var point := project(m.transform*tip)
				if j>0: overlay.draw_line(last,point,Color(1.,.91,.56,.79-.117*j),4.-.53*j,true)
				last = point
	for f in effects:
		var age:float = clock.last_tick()+clock.alpha+after-f.t
		if age<0: continue
		if f.kind=="arrow": continue
		var p := project(f.p)
		match f.kind:
			"slam":
				var u := age/10.
				for i in 16:
					var d := Vector3.BACK.rotated(Vector3.UP,i*TAU/16.)
					var pos := project(f.p+d*f.wave.radius*(.52+.45*u)+Vector3.UP*u*(.3+i%3*.15))
					overlay.draw_circle(pos,(7. if low else 3.)*(.6+u+i%3*.22),Color(.91,.74,.5,.83*(1.-u)))
			"bolt": _bolt(f,p,age)
			"pierce":
				if age>=5.: continue
				var start := project(f.from).lerp(p,age*.2)
				var opacity := 1.-age*.2
				overlay.draw_line(start,p,Color(1.,.49,.09,.7*opacity),7.*opacity,true)
				overlay.draw_line(start,p,Color(1.,.97,.78,opacity),3.*opacity,true)
			"shot":
				var q := project(f.from)
				if age<3: overlay.draw_line(q.lerp(p,age/3.),p,Color(1.,.75,.24,1.-age/3.),2.5,true)
			"spark":
				if age>=4.: continue
				for i in 8:
					var d := Vector2.from_angle(i*TAU/8+.31)
					overlay.draw_line(p+d*age*3.,p+d*(age*2.+9.+i%2*5.),Color(1.,.79,.22,1.-age/4.),2.,true)
				overlay.draw_circle(p,6.*(1.-age/4.),Color("#fff8d9"))
			"dust":
				var fade := 1.-age/10.
				overlay.draw_arc(p,5.+age*(6.5 if low else 3.5),0,TAU,32,Color(1.,.84,.52,fade),2.,true)
				for i in 11:
					var d := Vector2.from_angle(i*TAU/11)*Vector2(1.,.54)
					overlay.draw_circle(p+d*(9.+age*(4.6 if low else 2.6))-Vector2(0,age),(6. if low else 3.)+age*.6,Color(.89,.75,.54,.68*fade))

func _bar(e,at:Vector3,width:float):
	if low: width *= 1.55
	var p := project(at).round()-Vector2(width*.5,4)
	overlay.draw_rect(Rect2(p-Vector2.ONE,Vector2(width+2,5)),Color("#352f2c"))
	overlay.draw_rect(Rect2(p,Vector2(width*maxf(0,e.hp)/e.def.hp,3)),COLORS[e.team])

func _fall(post:Dictionary,tick:int):
	if post.dead>=0: return
	post.dead = tick
	_fx("dust",post.node.position,tick)

# A ground circle as it looks on screen.
func _circle(c:Vector3,r:float)->PackedVector2Array:
	var out := PackedVector2Array()
	for i in 33:
		out.append(project(c+Vector3(sin(i*TAU/32),.05,cos(i*TAU/32))*Vector3(r,1.,r)))
	return out

# Fire lightning: a jagged strike from the sky, a flash and a burning circle.
func _bolt(f:Dictionary,p:Vector2,age:float):
	var burn := 1.-clampf(age/18.,0.,1.)
	var ring := _circle(f.p,f.from.x*(.45+.55*minf(1.,age/3.)))
	overlay.draw_colored_polygon(ring,Color(1.,.36,.08,.5*burn))
	overlay.draw_polyline(ring,Color(1.,.78,.3,burn),2.5,true)
	for i in int(12*f.from.x):
		var a := i*2.4
		var up := fmod(age*.09+i*.29,1.)
		var at := project(f.p+Vector3(sin(a),0,cos(a))*f.from.x*(.25+.7*fmod(i*.37,1.)))
		overlay.draw_circle(at-Vector2(0,up*26.),(1.-up)*4.5*burn+.3,Color(1.,.55+.35*fmod(i*.23,1.),.18,(1.-up)*burn))
	if age>=7.: return
	var glow := 1.-age/7.
	for k in 4: # two bolts in the middle, one on each side
		var foot := p if k<2 else project(f.p+Vector3((k*2-5)*.62,0,(5-k*2)*.3)*f.from.x)
		var line := PackedVector2Array([foot])
		for i in range(1,10):
			var sway := 17.*sin(i*4.7+k*2.1+floorf(age*.7)*1.9)*(1. if i<9 else .3)
			line.append(foot+Vector2(sway+i*(3. if k==0 else -4.),-i*36.))
		overlay.draw_polyline(line,Color(1.,.42,.1,.55*glow),13. if k==0 else 6.,true)
		overlay.draw_polyline(line,Color(1.,.95,.7,glow),5. if k==0 else 2.,true)
	overlay.draw_circle(p,(18.+12.*f.from.x)*glow,Color(1.,.93,.66,.8*glow))
