extends RefCounted
# Collect repeated geometry by shape. Dimensions below are in arena tiles.
var groups := {}
var rng := RandomNumberGenerator.new()
static var shapes := {}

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
			if key.begins_with("roof"):
				var level := float(key.right(1))
				mesh.top_radius = .5*(level-1.)/level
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
	var roof := Color("#386dc2") if team==0 else Color("#c54b3f")
	var wood := Color("#73482d")
	put("round",p+Vector3.UP*s*.87,Vector3(1.92,1.74,1.92)*s,wall.darkened(.24))
	for i in 8:
		for j in 18:
			var a := TAU*(j+.5*(i%2))/18
			var q := Vector3(sin(a)*.925,.11+i*.216,cos(a)*.925)
			put("box",p+q*s,Vector3(.33,.211,.104)*s,wall.darkened(rng.randf_range(0.,.08)),Vector3(0,a,0))
	for j in 12:
		var a := TAU*j/12
		put("box",p+Vector3(sin(a)*.89,1.8,cos(a)*.89)*s,Vector3(.26,.24,.2)*s,wall,Vector3(0,a,0))
	for j in 7:
		var y := 1.94+j*.154
		var w := 2.23*(1.-j/7.)
		put("roof"+str(7-j),p+Vector3.UP*(y+.078)*s,Vector3(w,.156,w)*s,roof.lightened(.012*j))
		put("round",p+Vector3.UP*y*s,Vector3(w+.014,.027,w+.014)*s,roof.darkened(.24))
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
	put("round",p+Vector3.UP*3.3*s,Vector3(.052,.87,.052)*s,Color("#a77132"))
	put("ball",p+Vector3.UP*3.75*s,Vector3.ONE*.103*s,Color("#ffca6a"))
	for i in 6:
		put("box",p+Vector3(.06+.102*i,3.54+.025*sin(i),sin(i)*.051)*s,Vector3(.112,.304,.047)*s,roof.lightened(.08))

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