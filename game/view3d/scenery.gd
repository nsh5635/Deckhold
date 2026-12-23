extends RefCounted
# Collect repeated geometry by shape. Dimensions below are in arena tiles.
var groups := {}
var rng := RandomNumberGenerator.new()
static var shapes := {}
const TEAM = [Color("#2f78e0"),Color("#d8443a")]

func _init(seed_value:=17):
	rng.seed = seed_value

func put(shape:String,p:Vector3,size:Vector3,color:Color,rot:=Vector3.ZERO):
	if not groups.has(shape): groups[shape] = []
	groups[shape].append([Transform3D(Basis.from_euler(rot)*Basis.from_scale(size),p),color])

func flush(parent:Node3D):
	for key in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = shape_mesh(key)
		mm.instance_count = groups[key].size()
		for i in mm.instance_count:
			var item = groups[key][i]
			mm.set_instance_transform(i,item[0])
			mm.set_instance_color(i,item[1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		parent.add_child(node)
	groups.clear()

static func shape_mesh(key:String)->Mesh:
	if shapes.has(key): return shapes[key]
	var mesh:PrimitiveMesh
	match key:
		"box": mesh = BoxMesh.new()
		"ball","rock":
			mesh = SphereMesh.new()
			mesh.radial_segments = 16 if key=="ball" else 7
			mesh.rings = 8 if key=="ball" else 3
		_:
			mesh = CylinderMesh.new()
			mesh.height = 1.
			mesh.radial_segments = 7 if key in ["fir","cliff"] else 32
			mesh.bottom_radius = .5
			mesh.top_radius = {"fir":.018,"cliff":.42}.get(key,.5)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .88
	mesh.material = mat
	shapes[key] = mesh
	return mesh

func pine(p:Vector3,h:float):
	put("round",p+Vector3.UP*h*.21,Vector3(.14,.52,.14)*h,Color("#674833"))
	var green := Color("#0e4536").lerp(Color("#346939"),rng.randf())
	for i in 5:
		var w := (.54-.071*i)*h
		put("fir",p+Vector3.UP*h*(.37+i*.122),Vector3(w,h*.37,w),green.lightened(i*.029),Vector3(.025,i*1.65,.04))
		for j in 5:
			var a := j*TAU/5+i
			var q := Vector3(sin(a),0,cos(a))
			put("fir",p+Vector3.UP*h*(.29+i*.122)+q*w*.31,Vector3(w*.36,h*.22,w*.36),green.lightened(i*.025),Vector3(-.38,a,0))

func flowers(p:Vector3):
	for j in rng.randi_range(3,7):
		var q := p+Vector3(rng.randf_range(-.34,.34),.055,rng.randf_range(-.31,.31))
		var c := Color("#ffda36") if rng.randf()<.8 else Color("#fff5cd")
		put("rock",q-Vector3.UP*.035,Vector3(.17,.08,.1),Color("#629335"))
		for k in 4:
			put("rock",q+Vector3(.041,.021,0).rotated(Vector3.UP,k*PI/2),Vector3(.075,.057,.072),c)
		put("ball",q+Vector3.UP*.047,Vector3.ONE*.047,Color("#ed9320"))

func spire(p:Vector3,s:float,team:int):
	var wall := Color("#d4c39d")
	var cloth:Color = TEAM[team]
	var wood := Color("#73482d")
	put("round",p+Vector3.UP*s*.87,Vector3(1.92,1.74,1.92)*s,wall.darkened(.24))
	for i in 8:
		for j in 18:
			var a := TAU*(j+.5*(i%2))/18
			var q := Vector3(sin(a)*.925,.11+i*.216,cos(a)*.925)
			put("box",p+q*s,Vector3(.33,.211,.104)*s,wall.darkened(rng.randf_range(0.,.08)),Vector3(0,a,0))
	# Open top: team band, floor boards and battlements around whoever stands there.
	put("round",p+Vector3.UP*1.76*s,Vector3(2.06,.13,2.06)*s,wall.darkened(.12))
	put("round",p+Vector3.UP*1.88*s,Vector3(2.2,.16,2.2)*s,cloth)
	put("round",p+Vector3.UP*1.975*s,Vector3(2.16,.05,2.16)*s,wall)
	put("round",p+Vector3.UP*2.005*s,Vector3(1.72,.02,1.72)*s,Color("#8d7c62"))
	for i in 5:
		put("box",p+Vector3(-.62+i*.31,2.018,0)*s,Vector3(.018,.01,1.3*(1.-.12*absf(i-2)))*s,Color("#6f604b"))
	for i in 11:
		var a := TAU*(i+.5)/11
		put("box",p+Vector3(sin(a)*.96,2.13,cos(a)*.96)*s,Vector3(.33,.3,.21)*s,wall.lightened(.03*(i%2)),Vector3(0,a,0))
	for side in [-1,1]:
		for k in 2:
			var r := .67-k*.16
			var c := wall.lightened(.1) if k==0 else wood
			var z:float = side*(1.+k*.041)
			put("box",p+Vector3(0,.31,z)*s,Vector3(r,.62,.085)*s,c)
			put("round",p+Vector3(0,.62,z)*s,Vector3(r,.087,r)*s,c,Vector3(PI/2,0,0))
		put("box",p+Vector3(0,.062,1.12*side)*s,Vector3(.78,.124,.38)*s,wall)
		for j in [-1,1]:
			put("box",p+Vector3(.66*j,1.34,.74*side)*s,Vector3(.126,.32,.105)*s,Color("#58463b"),Vector3(0,j*side*.73,0))
		put("box",p+Vector3(0,1.35,1.03*side)*s,Vector3(.42,.72,.05)*s,cloth)
		put("box",p+Vector3(0,1.35,1.04*side)*s,Vector3(.16,.16,.06)*s,Color("#ffd873"),Vector3(0,0,PI/4))

func banner(p:Vector3,team:int):
	put("round",p+Vector3.UP*.75,Vector3(.06,1.5,.06),Color("#a77132"))
	put("ball",p+Vector3.UP*1.53,Vector3.ONE*.12,Color("#ffca6a"))
	for i in 6:
		put("box",p+Vector3(.08+.105*i,1.27+.025*sin(i),sin(i)*.051),Vector3(.115,.4,.047),TEAM[team].lightened(.04))

# What is left of a tower: a jagged ring of wall, its band and torn cloth.
func stump(p:Vector3,s:float,team:int):
	var wall := Color("#b8a784")
	put("round",p+Vector3.UP*.06*s,Vector3(1.8,.12,1.8)*s,Color("#6b5c49"))
	for j in 18:
		var a := TAU*j/18
		var high := 1+int(2.6*absf(sin(j*1.7))+(1.2 if j in [9,10,11] else 0.))
		for i in high:
			put("box",p+Vector3(sin(a)*.925,.11+i*.216,cos(a)*.925)*s,Vector3(.33,.211,.16)*s,wall.darkened(rng.randf_range(0.,.12)),Vector3(0,a+rng.randf_range(-.06,.06),0))
	for j in 4:
		var a := j*1.7+.5
		put("box",p+Vector3(sin(a)*1.02,.17+.12*(j%2),cos(a)*1.02)*s,Vector3(.5,.06,.3)*s,TEAM[team].darkened(.12),Vector3(.5,a,.25))

func bridge(rect:Rect2):
	var n := ceili(rect.size.y*5)
	var mid := rect.get_center()
	for i in n:
		var z := rect.position.y+(i+.5)*rect.size.y/n
		put("box",Vector3(mid.x,-.072,z),Vector3(rect.size.x,.15,rect.size.y/n-.009),Color("#8a6444").lightened(rng.randf()*.08))
	for side in [-1,1]:
		var x:float = mid.x+side*(rect.size.x*.5-.087)
		put("box",Vector3(x,.045,mid.y),Vector3(.13,.125,rect.size.y),Color("#785129"))
		for end in [-1,1]:
			var p := Vector3(x,.06,mid.y+end*rect.size.y*.5)
			put("box",p,Vector3(.24,.53,.24),Color("#97603b"))
			put("box",p+Vector3.UP*.261,Vector3(.27,.065,.27),Color("#a97951"))