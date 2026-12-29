class_name LandLife
extends Node3D
## What lives on a land: birds over it, wind through it, and the unquiet things of the swamp.

const BIRDS := { ## how many, wing length, ring, height, speed, colours
	"forest": [5, 0.105, 0.62, 1.05, 0.62, ["f4f1e6", "7fc3e8", "f2c14e"]],
	"wheat": [6, 0.10, 0.7, 0.92, 0.75, ["3a3550", "4b4668", "f4f1e6"]],
	"canyon": [2, 0.24, 0.62, 1.2, 0.36, ["7a4a2c", "9a6238"]],
	"ice": [4, 0.13, 0.66, 1.0, 0.5, ["ffffff", "e6f1fa"]],
	"swamp": [6, 0.125, 0.6, 0.95, 0.68, ["1a1322", "2a1c34"]],
	"desert": [2, 0.22, 0.62, 1.2, 0.34, ["5a3a22", "3a2618"]],
	"graveyard": [5, 0.12, 0.6, 1.0, 0.6, ["14101a", "231a2c"]],
	"lava": [3, 0.13, 0.5, 1.1, 0.8, ["2a1216", "ff7a2a"]],
	"crystal": [6, 0.07, 0.6, 0.6, 0.55, ["8fe8ff", "d8a0ff", "ffffff"]],
	"storm": [3, 0.15, 0.66, 1.1, 0.7, ["e6edf6", "aab6c8"]],
	"wind": [4, 0.1, 0.7, 1.1, 0.95, ["f4f1e6", "c9d6dc"]],
	"fort": [5, 0.11, 0.6, 1.1, 0.6, ["3a3550", "f4f1e6"]],
	"thorn": [4, 0.09, 0.55, 0.9, 0.7, ["1f1a22", "7a2436"]],
	"worldtree": [7, 0.09, 0.6, 1.15, 0.5, ["ffe9a0", "9be0c0", "ffffff"]],
	"dragon": [3, 0.12, 0.62, 1.2, 0.6, ["5a1a1c", "ff8a3a"]], ## small ones; the mother is part of the nest
}
const EYES := [Vector3(-0.8, 0.2, -0.42), Vector3(0.62, 0.17, -0.5), Vector3(0.84, 0.15, 0.12)]

var _wisps: Array[Vector3] = []
var _eyes: Array[MeshInstance3D] = []
var _kind: String


func _init(kind: String) -> void:
	_kind = kind
	_fly(BIRDS[kind])
	if kind == "graveyard":
		_mist()
	elif kind == "swamp":
		_mist()
		_graves()
	else:
		for i in 2:
			_blow(i)


static func _bird(wing: float) -> ArrayMesh:
	var k := wing / 0.1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: Array[Vector3] = [Vector3(0, 0.004, 0.062), Vector3(0.013, 0.006, 0.02), Vector3(0, 0.017, 0.012), Vector3(-0.013, 0.006, 0.02), Vector3(0, 0, -0.045), Vector3(0.017, 0.002, -0.085), Vector3(-0.017, 0.002, -0.085)]
	for t: Array in [[0, 1, 2], [0, 2, 3], [1, 4, 2], [3, 2, 4], [0, 1, 4], [0, 4, 3], [4, 5, 6]]:
		for i: int in t:
			st.add_vertex(body[i] * k)
	for s: float in [1, -1]: # an arm and a pointed hand, bent back
		var w: Array[Vector3] = [Vector3(0.01 * s, 0.01, 0.034), Vector3(0.055 * s, 0.012, 0.045), Vector3(0.1 * s, 0.01, 0.0), Vector3(0.05 * s, 0.01, -0.004), Vector3(0.01 * s, 0.008, -0.022)]
		for t: Array in [[0, 1, 3], [0, 3, 4], [1, 2, 3]]:
			for i: int in t:
				st.add_vertex(w[i] * k)
	return st.commit()


func _fly(b: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = _bird(b[1])
	many.instance_count = b[0]
	var way := 1.0 if randf() < 0.5 else -1.0
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_color(i, Color((b[5] as Array)[i % b[5].size()]))
		var near := i % 3 == 0 # some fly alone, the others behind one another
		many.set_instance_custom_data(i, Color(randf() * TAU if near else 1.0 + i * 0.42, b[2] * randf_range(0.75, 1.15), b[3] + randf_range(-0.12, 0.2), b[4] * way * (-0.8 if near else 1.0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/birds.gdshader")
	node.material_override = look
	node.custom_aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 2, 3))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A ribbon with one curl in it
func _blow(n: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 61:
		var k := i / 60.0
		var p := Vector2(-1.15 + 2.3 * k, 0.07 * sin(k * 9.0))
		var c := clampf((k - 0.55) / 0.22, 0, 1) # the curl
		p += Vector2(-sin(c * TAU) * 0.13 - c * 0.12, (1 - cos(c * TAU)) * 0.13)
		for s: float in [1, -1]:
			st.set_uv(Vector2(k, 0.5 + 0.5 * s))
			st.add_vertex(Vector3(p.x, p.y + s * 0.011, 0))
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/gust.gdshader")
	look.set_shader_parameter("start", randf())
	look.render_priority = 4
	var r := Shapes.node(st.commit(), look, self, false)
	r.position = Vector3(randf_range(-0.1, 0.1), 0.55 + n * 0.2, 0.25 - n * 0.55)
	r.rotation.y = randf_range(-0.15, 0.15)


## Fog on the ground and two that find no rest
func _mist() -> void:
	for i in 2:
		var mist := PlaneMesh.new()
		mist.size = Vector2(1.9, 1.34)
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/fog.gdshader")
		look.set_shader_parameter("seed", float(i))
		look.render_priority = 2 + i
		Shapes.node(mist, look, self, false).position.y = 0.15 + i * 0.13
	for i in 2:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.3, 0.42)
		quad.center_offset.y = 0.2
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/ghost.gdshader")
		look.set_shader_parameter("start", i * 0.5)
		look.render_priority = 5
		Shapes.node(quad, look, self, false).position = Vector3(-0.42 if i else 0.4, 0.1, -0.3 if i else 0.16)


func _graves() -> void:
	var stone := Shapes.painted(null, Color("8b8698"))
	for g: Array in [[Vector3(-0.72, 0.08, 0.2), 0.16, 0.12], [Vector3(-0.5, 0.08, 0.36), -0.12, -0.1], [Vector3(0.74, 0.09, -0.2), 0.1, 0.2]]:
		var grave := Node3D.new()
		grave.position = g[0]
		grave.rotation = Vector3(-0.1, g[2], g[1])
		add_child(grave)
		var slab := BoxMesh.new()
		slab.size = Vector3(0.15, 0.17, 0.04)
		Shapes.node(slab, stone, grave).position.y = 0.07
		var round_ := CylinderMesh.new()
		round_.top_radius = 0.075
		round_.bottom_radius = 0.075
		round_.height = 0.04
		round_.radial_segments = 18
		var top := Shapes.node(round_, stone, grave)
		top.position.y = 0.155
		top.rotation.x = PI / 2
		for bar: Vector3 in [Vector3(0.016, 0.1, 0.05), Vector3(0.066, 0.016, 0.05)]:
			var cross := BoxMesh.new()
			cross.size = bar
			Shapes.node(cross, Shapes.painted(null, Color("4a4458")), grave, false).position.y = 0.13 if bar.x < bar.y else 0.148
	var spot := SphereMesh.new()
	spot.radius = 0.016
	spot.height = 0.032
	spot.radial_segments = 8
	spot.rings = 4
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color("ffe04a")
	for p: Vector3 in EYES: # somebody looks out of the reeds
		for s: float in [-1, 1]:
			var e := Shapes.node(spot, lit, self, false)
			e.position = p + Vector3(s * 0.034, 0, 0)
			_eyes.append(e)
	for i in 3:
		_wisps.append(Vector3(randf() * 9, 0, 0))


## at: the middle of the land in body heights
func run(now: float, at: Vector3, fx: Fx) -> void:
	if _kind != "swamp":
		return
	for i in _eyes.size():
		var t := fposmod(now * 0.5 + (i / 2) * 1.7, 4.0)
		_eyes[i].scale = Vector3(1, clampf(sin(t * PI / 2.6) * 6, 0, 1) if t < 2.6 else 0.0, 1) + Vector3.ONE * 0.001
	if randf() > 0.4:
		return
	var w := randi() % _wisps.size() # a light that leads people astray
	var t := now * 0.45 + _wisps[w].x
	var p := at + Vector3(sin(t * 1.3 + w) * 0.95, 0.38 + 0.16 * sin(t * 2.1), sin(t * 0.9 + w * 2) * 0.55)
	fx.spark(p, Fx.PUFF, Color("6dffb8"), 0.2, 0.7, Vector3(0, 0.25, 0), -0.18, 0.5, 0, 0, 0.45)
	fx.spark(p, Fx.PUFF, Color("eafff4"), 0.085, 0.35, Vector3(0, 0.1, 0), -0.05)
