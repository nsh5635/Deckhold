class_name TableProps
extends Node3D
## The wooden table with its embroidered mat, and what lies on it: candles, a spell book, potions, treasure, dice, cards.

const MAT := Vector3(5.0, 0.03, 8.0)
## Tops of the candles that belong to art/props.glb
const FLAMES: Array[Vector3] = [Vector3(-1.72, 0.59, 4.3), Vector3(-1.5, 0.41, 4.22), Vector3(-1.56, 0.29, 4.5), Vector3(-1.1, 0.52, -4.55), Vector3(1.3, 0.62, -4.6)]

var _flames: Array[MeshInstance3D] = []
var _glows: Array[ShaderMaterial] = []
var _shines: Array[MeshInstance3D] = []


func _init() -> void:
	var top := PlaneMesh.new()
	top.size = Vector2(88, 120)
	var wood := Shapes.painted(preload("res://art/table/wood.jpg"))
	wood.set_shader_parameter("repeat", Vector2(20, 27))
	wood.set_shader_parameter("gain", Vector3(1.5, 1.4, 1.35))
	Shapes.node(top, wood, self, false).position.y = -0.03
	var cloth := BoxMesh.new() # the embroidered mat; only its upper side has the picture
	cloth.size = MAT
	Shapes.node(cloth, Shapes.painted(null, Color("8a6a2c")), self).position.y = -0.017
	var face := PlaneMesh.new()
	face.size = Vector2(MAT.x, MAT.z)
	var sewn := Shapes.painted(preload("res://art/table/mat.jpg"))
	sewn.set_shader_parameter("gain", Vector3(1.55, 1.5, 1.5))
	Shapes.node(face, sewn, self, false).position.y = -0.001
	var things := (preload("res://art/props.glb") as PackedScene).instantiate()
	Shapes.node((things.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, Shapes.painted(preload("res://art/props.jpg")), self)
	things.free()
	for f: Vector3 in FLAMES:
		_fire(f)
	_shine(Vector3(0.05, 0.36, -3.85), 1.5, Color("5fa8ff")) # the seeing orb
	_shine(Vector3(-0.03, 0.46, -3.62), 0.3, Color("ffffff"))
	_shine(Vector3(0.24, 0.1, 4.3), 1.3, Color("4affdc")) # the open book
	_shine(Vector3(-2.15, 0.5, -3.45), 1.1, Color("ffc24a")) # the treasure
	_candle(Vector3(-0.95, 0, -3.35))
	for p: Vector3 in [Vector3(0.45, 0, 2.95), Vector3(0.47, 0.035, 2.93), Vector3(0.74, 0, 3.12), Vector3(0.33, 0, 3.25)]:
		_put(Shapes.turned([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.11, 0.008), Vector2(0.11, 0.026), Vector2(0.1, 0.034), Vector2(0.085, 0.034), Vector2(0.08, 0.028), Vector2(0, 0.028)], 24), Color("e8b84c"), p)
	_die(Vector3(1.72, 0.085, 3.2), Vector3(0, 0.5, 0))
	_die(Vector3(1.46, 0.085, 3.42), Vector3(PI / 2, 1.2, 0))
	var card := Shapes.plate(0.5, 0.7, 0.04)
	var back := Shapes.painted(preload("res://art/card_back.png"))
	for i in 12:
		var n := Shapes.node(card, back, self)
		n.position = Vector3(1.15 + randf_range(-0.012, 0.012), 0.012 + i * 0.012, 3.05 + randf_range(-0.012, 0.012))
		n.rotation = Vector3(-PI / 2, -0.3 + randf_range(-0.05, 0.05), 0)


func _put(mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var n := Shapes.node(mesh, Shapes.painted(null, color), self)
	n.position = at
	return n


func _candle(at: Vector3) -> void:
	var wax := Color("f6e8c8")
	_put(Shapes.turned([Vector2(0, 0), Vector2(0.34, 0), Vector2(0.38, 0.03), Vector2(0.36, 0.06), Vector2(0.16, 0.05), Vector2(0.14, 0.09), Vector2(0.17, 0.13), Vector2(0, 0.13)]), Color("c9954a"), at)
	var stick := _put(Shapes.turned([Vector2(0.13, 0.1), Vector2(0.135, 0.5), Vector2(0.12, 0.53), Vector2(0.09, 0.5), Vector2(0, 0.5)]), wax, at)
	(stick.material_override as ShaderMaterial).set_shader_parameter("glow", Color("ffb65c") * 0.25)
	for run: Vector2 in [Vector2(0.4, 0.2), Vector2(2.2, 0.3), Vector2(4.1, 0.15)]:
		var drip := CapsuleMesh.new()
		drip.radius = 0.024
		drip.height = run.y + 0.048
		drip.radial_segments = 8
		drip.rings = 2
		_put(drip, wax, at + Vector3(cos(run.x) * 0.128, 0.5 - run.y / 2, sin(run.x) * 0.128))
	_fire(at + Vector3(0, 0.55, 0), 1.0, 4.6)


func _fire(at: Vector3, size: float = 0.85, wide: float = 2.6) -> void:
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color("ffd873")
	var flame := Shapes.node(Shapes.turned([Vector2(0, 0), Vector2(0.035, 0.03), Vector2(0.045, 0.07), Vector2(0.03, 0.13), Vector2(0, 0.21)], 12), fire, self, false)
	flame.position = at
	flame.set_meta("size", size)
	_flames.append(flame)
	var light := PlaneMesh.new()
	light.size = Vector2(wide, wide)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/glow.gdshader")
	glow.set_shader_parameter("picture", preload("res://art/glow.png"))
	Shapes.node(light, glow, self, false).position = Vector3(at.x, 0.008 + _glows.size() * 0.001, at.z)
	_glows.append(glow)
	_shine(at + Vector3(0, 0.08, 0), 0.8, Color("ffb45c"))


## A light in the air that always faces the eye
func _shine(at: Vector3, size: float, color: Color) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.albedo_texture = preload("res://art/glow.png")
	look.albedo_color = Color(color, 0.5)
	look.disable_fog = true
	var n := Shapes.node(quad, look, self, false)
	n.position = at
	_shines.append(n)


func _die(at: Vector3, turn: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := {Vector3.RIGHT: 3, Vector3.LEFT: 4, Vector3.UP: 5, Vector3.DOWN: 2, Vector3.BACK: 6, Vector3.FORWARD: 1}
	for n: Vector3 in faces:
		var a := n.cross(Vector3(n.y, n.z, n.x))
		var b := n.cross(a)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			st.set_normal(n)
			st.set_uv(Vector2((faces[n] - 1 + q.x) / 6.0, q.y))
			st.add_vertex((n + a * (q.x * 2 - 1) + b * (q.y * 2 - 1)) * 0.085)
	var die := Shapes.node(st.commit(), Shapes.painted(preload("res://art/dice.png")), self)
	die.position = at
	die.basis = Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, turn.x)


func flicker(now: float) -> void:
	for i in _flames.size():
		var k := 1 + sin(now * (11 + i * 0.7) + i * 2) * 0.06 + sin(now * 17.3 + i) * 0.05
		_flames[i].scale = Vector3(1 / k, k, 1 / k) * float(_flames[i].get_meta("size"))
		_glows[i].set_shader_parameter("strength", 0.42 * k)
	for i in _shines.size():
		_shines[i].scale = Vector3.ONE * (1 + 0.06 * sin(now * 2.2 + i * 1.7) + 0.03 * sin(now * 9 + i))
