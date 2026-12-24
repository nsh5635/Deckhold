class_name TableProps
extends Node3D
## The cloth, and things somebody left on it: a candle, coins, two dice, a pile of cards.

var _flame: MeshInstance3D
var _glow: ShaderMaterial


func _init() -> void:
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(88, 120)
	var look := Shapes.painted(preload("res://art/table/cloth.jpg"))
	look.set_shader_parameter("repeat", Vector2(10, 8))
	look.set_shader_parameter("gain", Vector3(1.6, 1.9, 2.0))
	Shapes.node(cloth, look, self, false)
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
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color("ffd873")
	_flame = Shapes.node(Shapes.turned([Vector2(0, 0), Vector2(0.035, 0.03), Vector2(0.045, 0.07), Vector2(0.03, 0.13), Vector2(0, 0.21)], 12), fire, self, false)
	_flame.position = at + Vector3(0, 0.55, 0)
	var light := PlaneMesh.new()
	light.size = Vector2(4.6, 4.6)
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://shaders/glow.gdshader")
	_glow.set_shader_parameter("picture", preload("res://art/glow.png"))
	Shapes.node(light, _glow, self, false).position = at + Vector3(0, 0.008, 0)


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
	var k := 1 + sin(now * 11) * 0.06 + sin(now * 17.3) * 0.05
	_flame.scale = Vector3(1 / k, k, 1 / k)
	_glow.set_shader_parameter("strength", 0.42 * k)
