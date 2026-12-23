extends Node3D
const Pose = preload("unit_pose.gd")
const BONES = Pose.MeshBuilder.BONES
static var library := {}
static var outlines := {}
var rig: Pose
var sk: Skeleton3D
var xf := []
var stars: Node3D
var arrow: MeshInstance3D
const Garrison = preload("garrison.gd")

func _init(id:String, blue := false):
	if not library.has(id): library[id] = Pose.new(id)
	rig = library[id]
	var J := rig.J
	var mesh := rig.model.mesh
	var skin := rig.model.skin
	sk = Skeleton3D.new()
	add_child(sk)
	for i in BONES.size():
		sk.add_bone(BONES[i])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, J[i]))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.layers = 3
	if blue:
		var team := mesh.surface_get_material(0).duplicate() as ShaderMaterial
		team.set_shader_parameter("blue",true)
		mi.material_override = team
	mi.skin = skin
	mi.set_meta("team_outline",_outline(blue))
	mi.material_overlay = mi.get_meta("team_outline")
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = AABB(Vector3(-1,-.2,-1), Vector3(2,2.2,2))

	if rig.profile.stars: _stars()
	if rig.profile.bow:
		arrow = MeshInstance3D.new()
		arrow.mesh = Garrison._mesh("arrow")
		arrow.material_override = Garrison._material()
		arrow.layers = 3
		add_child(arrow)
	show_pose("idle",0.)

func show_pose(key:String,tick:float):
	xf = rig.pose(key,tick)
	for i in BONES.size():
		sk.set_bone_pose_position(i, xf[i].origin)
		sk.set_bone_pose_rotation(i, xf[i].basis.get_rotation_quaternion())


	if arrow:
		arrow.visible = Pose.ArcherMotion.loaded(rig.timing[key],tick)
		arrow.transform = xf[16]
		if arrow.visible:
			arrow.basis = Basis.looking_at((xf[5].origin-xf[16].origin).normalized(),Vector3.UP,true)
	if stars:
		stars.visible = key=="fall"
		stars.position = xf[2].origin+Vector3.UP*.49
		stars.rotation.y = tick*.34

# Dark team-coloured rim that keeps overlapping units apart.
static func _outline(blue:bool)->StandardMaterial3D:
	var key := "blue" if blue else "red"
	if not outlines.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_FRONT
		m.albedo_color = Color("#06205c") if blue else Color("#5c0808")
		m.grow = true
		m.grow_amount = .0135
		outlines[key] = m
	return outlines[key]

func _stars():
	stars = Node3D.new()
	add_child(stars)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ffba04")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var star := ImmediateMesh.new()
	star.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for i in 10:
		star.surface_add_vertex(Vector3.ZERO)
		for j in [i,i+1]:
			star.surface_add_vertex(Vector3.UP.rotated(Vector3.BACK,j*PI/5)*(.058 if j%2==0 else .026))
	star.surface_end()
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = star
		m.position = Vector3(.22,.025*i,0).rotated(Vector3.UP,i*TAU/3)
		stars.add_child(m)