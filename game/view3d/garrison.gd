extends Node3D
# The archer on a side tower or the king on the keep. View only: it follows the
# tower's own attack timing (windup, hit, cycle) and never touches the battle.
const TEAM = [Color("#2f78e0"),Color("#d8443a")]
const SIZE = {"side":1.75,"keep":2.}
const READY = .3 # how far the string is held back while waiting
const LEAVE = 14. # ticks to tumble off a destroyed tower
const LINE = Vector3(.13,.5,.42) # middle of the bow string at rest
static var meshes := {}
static var skin_mat:StandardMaterial3D
var keep := false
var team := 0
var home := 0.
var yaw := 0.
var yaw_prev := 0.
var pull := READY
var pull_prev := READY
var swing := 0.
var swing_prev := 0.
var loaded := true
var waiting := 0
var left_at := -1
var body := Node3D.new()
var arm:MeshInstance3D
var hand:MeshInstance3D
var arrow:MeshInstance3D
var strings := []

func _init(kind:String,side:int,home_yaw:float):
	keep = kind=="keep"
	team = side
	home = home_yaw
	yaw = home
	yaw_prev = home
	scale = Vector3.ONE*SIZE[kind]
	add_child(body)
	_part(body,("king" if keep else "archer")+str(team))
	if keep:
		arm = _part(body,"scepter"+str(team))
		arm.position = Vector3(-.25,.43,.04)
	else:
		hand = _part(body,"hand")
		arrow = _part(body,"arrow")
		arm = _part(body,"sleeve")
		for i in 2: strings.append(_part(body,"string"))
	present(0.,0.)

# One simulation tick: aim at the target and follow the attack clock.
func follow(e,target_dir:Vector3):
	yaw_prev = yaw
	pull_prev = pull
	swing_prev = swing
	var busy:bool = e.phase!=0
	waiting = 0 if busy else waiting+1
	if busy and target_dir.length_squared()>.001:
		yaw = lerp_angle(yaw,atan2(target_dir.x,target_dir.z),.5)
	elif waiting>24: yaw = lerp_angle(yaw,home,.12)
	var t:float = e.phase_elapsed
	var hit:float = e.def.windup_ticks
	var total:float = e.def.cycle_ticks
	if not busy:
		pull = move_toward(pull,READY,.2)
		swing = move_toward(swing,0.,.3)
		loaded = true
	elif t<hit:
		pull = lerpf(READY,1.,minf(1.,(t+1.)/hit))
		swing = -.75*minf(1.,(t+1.)/hit)
		loaded = true
	else:
		var rest := (t-hit)/(total-hit)
		loaded = rest>.45
		pull = READY*smoothstep(.45,.9,rest)
		swing = 1.15*(1.-smoothstep(.2,.9,rest))

func leave(tick:int):
	left_at = tick

func present(alpha:float,now:float):
	var p := lerpf(pull_prev,pull,alpha)
	var s := lerpf(swing_prev,swing,alpha)
	rotation.y = lerp_angle(yaw_prev,yaw,alpha)
	body.position = Vector3.ZERO
	body.rotation = Vector3(.12*s if keep else .1*(READY-p),.06*sin(now*.045+team*2.) if waiting>0 else 0.,0)
	body.scale = Vector3(1.,1.+.013*sin(now*.17+team),1.)
	if keep: arm.rotation = Vector3(s,0,-.12)
	else:
		var nock := LINE-Vector3.BACK*.2*p
		hand.position = nock
		arrow.position = nock
		arrow.visible = loaded
		_span(arm,Vector3(-.19,.46,.05),nock)
		for i in 2: _span(strings[i],LINE+Vector3.UP*(.383 if i==0 else -.383),nock)
	if left_at>=0: # thrown off as the tower breaks
		var t := (now-left_at)/LEAVE
		visible = t<1.
		body.position = Vector3(0,3.2*t*(1.-t)-1.15*t*t,-.9*t)
		body.rotation.x = -4.2*t
		body.scale = Vector3.ONE*maxf(.02,1.-smoothstep(.6,1.,t))

# Where the shot starts, in arena space.
func muzzle()->Vector3:
	var at := arm.transform*Vector3(-.1,.62,.24) if keep else LINE+Vector3.BACK*.3
	return get_parent().transform*(transform*(body.transform*at))

func _part(on:Node3D,key:String)->MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _mesh(key)
	node.material_override = _material()
	node.layers = 3
	on.add_child(node)
	return node

func _span(node:Node3D,a:Vector3,b:Vector3):
	var y := b-a
	var x := y.cross(Vector3(.31,.2,.93)).normalized()
	node.transform = Transform3D(Basis(x,y,x.cross(y.normalized())),(a+b)*.5)

static func _material()->StandardMaterial3D:
	if skin_mat==null:
		var rim := StandardMaterial3D.new()
		rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rim.cull_mode = BaseMaterial3D.CULL_FRONT
		rim.vertex_color_use_as_albedo = true
		rim.vertex_color_is_srgb = true
		rim.albedo_color = Color(.24,.24,.24)
		rim.grow = true
		rim.grow_amount = .02
		skin_mat = StandardMaterial3D.new()
		skin_mat.vertex_color_use_as_albedo = true
		skin_mat.vertex_color_is_srgb = true
		skin_mat.roughness = .62
		skin_mat.next_pass = rim
	return skin_mat

# --- meshes: simple solids merged into one coloured mesh each ---
static func _mesh(key:String)->ArrayMesh:
	if meshes.has(key): return meshes[key]
	var b := Solid.new()
	var side := int(key.right(1)) if key.right(1).is_valid_int() else 0
	match key.rstrip("01"):
		"archer": _archer(b,TEAM[side])
		"king": _king(b,TEAM[side])
		"scepter":
			var gold := Color("#f0b52e")
			b.limb(Vector3.ZERO,Vector3(-.1,-.07,.19),.085,TEAM[side])
			b.ball(Vector3(-.1,-.07,.24),Vector3.ONE*.14,Color("#dba680"))
			b.limb(Vector3(-.1,-.33,.24),Vector3(-.1,.5,.24),.025,gold)
			b.ball(Vector3(-.1,.5,.24),Vector3(.12,.05,.12),gold)
			b.ball(Vector3(-.1,.6,.24),Vector3.ONE*.17,TEAM[side].lightened(.2))
		"hand": b.ball(Vector3.ZERO,Vector3.ONE*.15,Color("#4d8f43"))
		"sleeve": b.cone(Vector3.ZERO,.05,.065,1.,Color("#dcc6a4"))
		"string": b.cone(Vector3.ZERO,.007,.007,1.,Color("#f3e3b0"))
		"arrow":
			b.limb(Vector3.ZERO,Vector3(0,0,.42),.014,Color("#c08a50"))
			b.cone(Vector3(0,0,.46),0.,.04,.1,Color("#8d97a5"),Vector3(PI/2,0,0))
			b.ball(Vector3(0,0,.03),Vector3(.06,.06,.09),Color("#ffc928"))
	meshes[key] = b.done()
	return meshes[key]

static func _archer(b:Solid,cloth:Color):
	var green := Color("#4d8f43")
	var brown := Color("#76492f")
	var face := Color("#dcc6a4")
	for s in [-1,1]: b.limb(Vector3(.1*s,.06,.01),Vector3(.1*s,.2,0),.075,brown.darkened(.25))
	b.cone(Vector3(0,.33,0),.17,.235,.36,brown)
	b.ring(Vector3(0,.27,0),.2,.245,Color("#4a2d1e"))
	b.cone(Vector3(0,.3,-.09),.13,.255,.44,cloth,Vector3(.08,0,0)) # cape shows the team from behind
	b.ring(Vector3(0,.5,0),.15,.235,cloth)
	b.ball(Vector3(0,.76,-.02),Vector3(.64,.66,.62),green)
	b.ball(Vector3(0,.735,.09),Vector3(.5,.5,.46),face)
	b.ring(Vector3(0,.745,.17),.215,.275,green.lightened(.12),Vector3(PI/2-.08,0,0))
	b.cone(Vector3(0,.93,-.28),.01,.16,.38,green,Vector3(-1.95,0,0))
	for s in [-1,1]: b.ball(Vector3(.085*s,.75,.315),Vector3(.062,.105,.04),Color("#15131a"))
	b.limb(Vector3(.19,.46,.05),Vector3(.13,.5,.5),.06,face)
	b.ball(Vector3(.13,.5,.56),Vector3.ONE*.17,green)
	var last := Vector3.ZERO
	for i in 13: # bow, tips level with the string
		var a := -1.15+i*2.3/12
		var p := Vector3(LINE.x,LINE.y+sin(a)*.42,LINE.z-.106+cos(a)*.26)
		if i>0: b.limb(last,p,.024,Color("#6b3d22"))
		last = p
	b.cone(Vector3(-.13,.42,-.25),.085,.07,.3,brown.darkened(.15),Vector3(-.15,0,.3))
	for i in 4: b.limb(Vector3(-.17-.03*i,.56,-.27+.03*(i%2)),Vector3(-.2-.04*i,.67,-.28+.04*(i%2)),.026,Color("#ffc928"))

static func _king(b:Solid,cloth:Color):
	var skin := Color("#dba680")
	var gold := Color("#f0b52e")
	var fur := Color("#d6d0c2")
	var beard := Color("#cfcabd")
	b.cone(Vector3(0,.28,0),.2,.33,.5,cloth)
	b.ring(Vector3(0,.31,0),.23,.31,gold)
	b.cone(Vector3(0,.28,-.07),.21,.42,.52,cloth.darkened(.3))
	b.ring(Vector3(0,.045,-.07),.34,.44,fur)
	b.ring(Vector3(0,.52,0),.16,.3,fur)
	b.ball(Vector3(0,.76,0),Vector3(.56,.54,.52),skin)
	b.ball(Vector3(0,.62,.13),Vector3(.45,.32,.33),beard)
	for s in [-1,1]:
		b.ball(Vector3(.075*s,.695,.27),Vector3(.17,.07,.09),beard.lightened(.35))
		b.ball(Vector3(.1*s,.86,.235),Vector3(.12,.04,.06),beard.lightened(.35))
		b.ball(Vector3(.085*s,.79,.25),Vector3(.06,.1,.04),Color("#15131a"))
	b.ball(Vector3(0,.735,.29),Vector3.ONE*.085,skin.darkened(.08))
	b.cone(Vector3(0,.99,-.01),.265,.235,.13,gold)
	b.ball(Vector3(0,1.03,-.01),Vector3(.44,.2,.44),cloth.darkened(.1))
	for i in 7:
		var a := TAU*i/7
		var p := Vector3(sin(a)*.235,1.11,cos(a)*.235-.01)
		b.cone(p,0.,.065,.17,gold)
		b.ball(p+Vector3.UP*.09,Vector3.ONE*.06,cloth.lightened(.2))
	b.limb(Vector3(.24,.44,.02),Vector3(.34,.36,.2),.08,cloth)
	b.ball(Vector3(.35,.36,.25),Vector3.ONE*.14,skin)

class Solid:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	func put(m:PrimitiveMesh,xf:Transform3D,color:Color):
		var data := m.get_mesh_arrays()
		var first := v.size()
		var turn := xf.basis.inverse().transposed()
		for p in data[Mesh.ARRAY_VERTEX]:
			v.append(xf*p)
			c.append(color)
		for d in data[Mesh.ARRAY_NORMAL]: n.append((turn*d).normalized())
		for i in data[Mesh.ARRAY_INDEX]: ix.append(first+i)

	func ball(p:Vector3,size:Vector3,color:Color):
		var m := SphereMesh.new()
		m.radial_segments = 20
		m.rings = 10
		put(m,Transform3D(Basis.from_scale(size),p),color)

	func cone(p:Vector3,top:float,bottom:float,h:float,color:Color,rot:=Vector3.ZERO):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = 18
		m.rings = 1
		put(m,Transform3D(Basis.from_euler(rot),p),color)

	func ring(p:Vector3,inner:float,outer:float,color:Color,rot:=Vector3.ZERO):
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 24
		m.ring_segments = 8
		put(m,Transform3D(Basis.from_euler(rot),p),color)

	func limb(a:Vector3,b:Vector3,r:float,color:Color):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = a.distance_to(b)+r*2
		m.radial_segments = 10
		m.rings = 3
		var y := (b-a).normalized()
		var x := y.cross(Vector3(.31,.2,.93)).normalized()
		put(m,Transform3D(Basis(x,y,x.cross(y)),(a+b)*.5),color)

	func done()->ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = v
		data[Mesh.ARRAY_NORMAL] = n
		data[Mesh.ARRAY_COLOR] = c
		data[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return mesh
