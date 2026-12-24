class_name Shapes
extends RefCounted
## Small meshes and materials that several parts of the table use.

const S := 0.74 ## a person is about one unit tall; on the table it is this much
const LAND := preload("res://shaders/land.gdshader")
const FLAT := preload("res://shaders/flat.gdshader")
const TEAM: Array[Color] = [Color("2fae8c"), Color("e0683a")]
const TRIBE_LIGHT := {"human": Color("cfdcec"), "elf": Color("8fe0c4"), "goblin": Color("dcd765"), "dark": Color("cfaaea"), "": Color("f0b45c")}
const TRIBE_DARK := {"human": Color("3f5f86"), "elf": Color("1d6f62"), "goblin": Color("6d6a14"), "dark": Color("5c4191"), "": Color("6a3a2a")}
const TEXT := preload("res://fonts/deckhold_bold.otf")


static func painted(picture: Texture2D, tint: Color = Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LAND
	if picture:
		m.set_shader_parameter("picture", picture)
	m.set_shader_parameter("tint", tint)
	return m


static func node(mesh: Mesh, material: Material, parent: Node3D, shadow: bool = true) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


## A rounded sheet that lies flat, drawn by flat.gdshader
static func sheet(size: Vector2, corner: float, line: float, parent: Node3D) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	var m := ShaderMaterial.new()
	m.shader = FLAT
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("corner", corner)
	m.set_shader_parameter("line", line)
	return node(plane, m, parent, false)


static func words(px: int, pixel: float, parent: Node3D) -> Label3D:
	var l := Label3D.new()
	l.font = TEXT
	l.font_size = px
	l.pixel_size = pixel
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.rotation.x = -PI / 2
	parent.add_child(l)
	return l


## An upright card shape with round corners, facing +z, its picture upright
static func plate(w: float, h: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector2] = []
	for corner in 4:
		var c := Vector2((w / 2 - r) * (1 if corner in [0, 3] else -1), (h / 2 - r) * (1 if corner < 2 else -1))
		for i in 6:
			rim.append(c + Vector2.from_angle((corner + i / 5.0) * PI / 2) * r)
	for i in rim.size():
		for p: Vector2 in [Vector2.ZERO, rim[(i + 1) % rim.size()], rim[i]]:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(p.x / w + 0.5, 0.5 - p.y / h))
			st.add_vertex(Vector3(p.x, p.y, 0))
	return st.commit()


## A turned shape: outline points (radius, height) from bottom to top
static func turned(outline: Array[Vector2], sides: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size() - 1:
		for j in sides:
			var a := TAU * j / sides
			var b := TAU * (j + 1) / sides
			var q: Array[Vector3] = []
			for e: Array in [[outline[i], a], [outline[i], b], [outline[i + 1], b], [outline[i + 1], a]]:
				q.append(Vector3(sin(e[1]) * e[0].x, e[0].y, cos(e[1]) * e[0].x))
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()
