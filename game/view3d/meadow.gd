extends Node3D
const Parts = preload("scenery.gd")
const Garrison = preload("garrison.gd")
const Wreck = preload("wreck.gd")
const Ground = preload("meadow.gdshader")
const SHADOW_FAR := 76.
var water:MeshInstance3D
var bridges := []
var castles := []
var wrecks := [] # breaking version of each castle, same order
var garrison := [] # archer or king on each castle, same order
var flags := []
var river:Rect2
var roads := PackedVector4Array()
var sun := DirectionalLight3D.new()
var dry := false # no river at all: the crossings cover the whole width
var rng := RandomNumberGenerator.new()

func build(arena):
	rng.seed = 20261221
	var tile:float = arena.tile
	var w:float = arena.cols
	var h:float = arena.rows
	var size := Vector2(w,h)
	river = _rect(arena.river_rect(),tile)
	roads.clear()
	var keeps := {}
	for slot in arena.tower_slots():
		if slot.kind=="keep": keeps[slot.team] = _rect(slot.rect,tile).get_center()
	for slot in arena.tower_slots():
		var r := _rect(slot.rect,tile)
		var c := r.get_center()
		if slot.kind=="side":
			var keep:Vector2 = keeps[slot.team]
			roads.append(Vector4(c.x,c.y,keep.x,keep.y))
			roads.append(Vector4(c.x,c.y,arena.bridge_center_x(slot.lane)/tile,river.get_center().y))
		_castle(c,slot,w)
	var crossing := 0.
	for i in arena.bridge_count(): crossing += arena.bridge_rect(i).size.x/tile
	dry = crossing>=w
	if dry: # a road along the border instead of water
		roads.append(Vector4(-3.,river.get_center().y,w+3.,river.get_center().y))
	var margin := 22.
	_plane(Rect2(-margin,-margin,w+2*margin,river.position.y+margin),size,roads,false)
	_plane(Rect2(-margin,river.end.y,w+2*margin,h-river.end.y+margin),size,roads,false)
	water = _plane(river.grow_individual(margin,0,margin,0),size,roads,not dry)
	var parts := Parts.new()
	for i in arena.bridge_count():
		var r := _rect(arena.bridge_rect(i),tile)
		bridges.append(r)
		if not dry: parts.bridge(r)
		var x := r.position.x-.22 if i==0 else r.end.x+.22
		var pole := Vector3(x,.44,r.get_center().y)
		parts.put("round",pole,Vector3(.075,1.23,.075),Color("#795335"))
		var flag := MeshInstance3D.new()
		flag.mesh = BoxMesh.new()
		flag.scale = Vector3(.44,.33,.05)
		flag.position = pole+Vector3(.22*(-1 if i==0 else 1),.42,0)
		flag.material_override = StandardMaterial3D.new()
		add_child(flag)
		flags.append(flag)
	_decorate(parts,w,h)
	_outskirts(parts,w,h)
	parts.flush(self)
	sun.rotation = Vector3(-.97,-2.2,0)
	sun.light_color = Color("#fff1d5")
	sun.light_energy = .49
	sun.shadow_enabled = true
	sun.shadow_opacity = .55
	sun.shadow_blur = 1.8
	sun.directional_shadow_max_distance = SHADOW_FAR
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#c7dfd3")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#dbe9ff")
	sky.ambient_light_energy = .69
	var skybox := Sky.new()
	skybox.sky_material = ProceduralSkyMaterial.new()
	sky.sky = skybox
	sky.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var fill := DirectionalLight3D.new()
	fill.light_cull_mask = 2
	fill.rotation = Vector3(-.52,.55,0)
	fill.light_energy = .62
	add_child(fill)
	var env := WorldEnvironment.new()
	env.environment = sky
	add_child(env)

func _rect(r:Rect2i,tile:float)->Rect2:
	return Rect2(Vector2(r.position)/tile,Vector2(r.size)/tile)

func _plane(r:Rect2,bounds:Vector2,lines:PackedVector4Array,wet:bool)->MeshInstance3D:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = r.size
	var mat := ShaderMaterial.new()
	mat.shader = Ground
	mat.set_shader_parameter("water",wet)
	mat.set_shader_parameter("bounds",bounds)
	mat.set_shader_parameter("roads",lines)
	mat.set_shader_parameter("road_count",lines.size())
	plane.material = mat
	node.mesh = plane
	node.position = Vector3(r.get_center().x,-.042 if wet else 0.,r.get_center().y)
	add_child(node)
	return node

func _castle(c:Vector2,slot:Dictionary,w:float):
	var castle := Node3D.new()
	castle.position = Vector3(c.x,0,c.y)
	add_child(castle)
	castles.append(castle)
	var parts := Parts.new()
	var keep:bool = slot.kind=="keep"
	# [place, size, foot of its banner or null]
	var spires := [[Vector3.ZERO,1.2 if keep else 1.,null]]
	if keep:
		for side in [-1,1]: spires.append([Vector3(side*1.5,0,-.4),.76,Vector3(side*1.5,1.52,-.4)])
	for one in spires:
		parts.spire(one[0],one[1],slot.team)
		if one[2]: parts.banner(one[2],slot.team)
	var standing := Node3D.new()
	castle.add_child(standing)
	parts.flush(standing)
	var wreck := Wreck.new() # takes over from the standing castle at the first damage stage
	castle.add_child(wreck)
	wreck.build(spires,slot.team)
	wrecks.append(wreck)
	for i in 44*6: rng.randf() # used by older rubble; keeps the forest where it was
	# Everyone turns a little towards the middle, so faces and bows can be seen.
	var turn := 0. if keep and slot.team==1 else (.5 if slot.team==1 else -.75)*(1. if c.x<w*.5 else -1.)
	var home := turn if slot.team==1 else PI+turn
	var guard := Garrison.new(slot.kind,slot.team,home)
	guard.position.y = 2.42 if keep else 2.02
	castle.add_child(guard)
	garrison.append(guard)

# Forest behind the hand and the status bar, outside the arena. Own random
# numbers, so the arena's surroundings stay as they were.
func _outskirts(parts,w:float,h:float):
	var own := RandomNumberGenerator.new()
	own.seed = 7
	for row in 10:
		for i in 13:
			var at := Vector3(-3.+(i+own.randf_range(-.35,.35)+.5*(row%2))*2.,0,h+5.6+row*1.35+own.randf_range(-.4,.4))
			parts.pine(at,own.randf_range(2.2,3.9))
	for row in 5:
		for i in 13:
			var at := Vector3(-3.+(i+own.randf_range(-.35,.35)+.5*(row%2))*2.,0,-5.4-row*1.4+own.randf_range(-.4,.4))
			parts.pine(at,own.randf_range(2.2,3.7))

func _decorate(parts,w:float,h:float):
	for side in [-1,1]:
		var z:float = river.get_center().y+side*river.size.y*.5
		for j in 110:
			var x := rng.randf_range(-4,w+4)
			var clear := true
			for b in bridges:
				if x>b.position.x-.09 and x<b.end.x+.09: clear = false
			if clear:
				var s := rng.randf_range(.14,.64)
				parts.put("rock",Vector3(x,0,z+side*rng.randf_range(.03,.42)),Vector3(1.,.69,.86)*s,Color("#6a6961").lerp(Color("#979288"),rng.randf()),Vector3(.1,x,.2))
		for i in 57:
			var x:float = (0 if side<0 else w)+side*rng.randf_range(.73,1.35)
			var y := rng.randf_range(-8,h+9)
			if absf(y-river.get_center().y)<river.size.y*.5+.55 and not dry: continue
			parts.put("cliff",Vector3(x,-.12,y),Vector3(1.6,rng.randf_range(1.4,3.45),1.95),Color("#867f6c").lightened(rng.randf()*.18),Vector3(.08,y,.1))
			parts.pine(Vector3(x+side*.37,.53,y),rng.randf_range(1.5,3.6))
			parts.put("rock",Vector3(x-side*.49,.45,y),Vector3(1.14,1.32,1.12),Color("#397039"))
		for i in 28:
			var x := rng.randf_range(-3,w+3)
			var y:float = (0 if side<0 else h)+side*rng.randf_range(.8,1.7)
			parts.put("cliff",Vector3(x,-.23,y),Vector3(1.84,rng.randf_range(.9,2.),1.62),Color("#766f61"),Vector3(.08,x,.07))
			parts.put("rock",Vector3(x,.42,y),Vector3(1.47,.65,1.22),Color("#416c35"))
			parts.pine(Vector3(x,.2,y+side*1.35),rng.randf_range(1.6,3.4))
		for i in 48:
			var x:float = (0 if side<0 else w)+side*rng.randf_range(2.5,12.)
			var y := rng.randf_range(-3,h+3)
			if absf(y-river.get_center().y)>river.size.y*.5+.7:
				parts.pine(Vector3(x,.1,y),rng.randf_range(2.5,5.))
		for i in 22:
			var y:float = (0 if side<0 else h)+side*rng.randf_range(1.4 if side<0 else 2.85,4.7)
			parts.pine(Vector3(i*w/21.,0,y),rng.randf_range(2.,3.5))
		for i in 54:
			var x := rng.randf_range(-5,w+5)
			var y:float = (0 if side<0 else h)+side*rng.randf_range(2.4 if side>0 else .68,8.)
			parts.pine(Vector3(x,0,y),rng.randf_range(1.9,4.))
		for i in 45:
			var x := rng.randf_range(0.,w)
			var y:float = z+side*rng.randf_range(.6,2.1)
			if absf(x-w*.5)<w*.23 or absf(absf(x-w*.5)-w*.36)<1.: continue
			var s := rng.randf_range(.4,1.4)
			if roads.size()!=8 or bridges[0].position.x>1.: # other maps: keep stones off their roads
				var blocked := false
				for r in roads:
					var near := Geometry2D.get_closest_point_to_segment(Vector2(x,y),Vector2(r.x,r.y),Vector2(r.z,r.w))
					blocked = blocked or near.distance_to(Vector2(x,y))<1.15
				if blocked: continue
			parts.put("rock",Vector3(x,0,y),Vector3(.39,.27,.36)*s,Color("#9c9988"))
		for i in 22:
			var x:float = (0 if side<0 else w)-side*rng.randf_range(.08,1.45)
			var y := rng.randf_range(0,h)
			if absf(y-river.get_center().y)>2.: parts.flowers(Vector3(x,0,y))
		for i in 16:
			parts.flowers(Vector3(rng.randf_range(0,w),0,(0 if side<0 else h)-side*rng.randf_range(.05,2.5)))