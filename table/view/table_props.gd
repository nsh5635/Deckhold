class_name TableProps
extends Node3D
## The wooden table with its embroidered mat, and what lies on it: candles, a spell book, potions, treasure, dice, cards.

const MAT := Vector3(5.0, 0.03, 8.0)
## Wicks of the candles that belong to art/props.glb
const STRONG := 0.05 ## a jolt (Fx) that moves the air as much as can be
const TURNS := 0.02 ## and one that turns pages
const FLAMES: Array[Vector3] = [Vector3(-1.72, 0.61, 4.3), Vector3(-1.5, 0.43, 4.22), Vector3(-1.56, 0.31, 4.5), Vector3(-1.1, 0.54, -4.55), Vector3(1.3, 0.64, -4.6)]

var _flames: Array[MeshInstance3D] = []
var _glows: Array[ShaderMaterial] = []
var _shines: Array[MeshInstance3D] = []
var _leaves := BookLeaves.new()
var _god := GodFace.new()
var _gust: float ## how hard the air is moved, 0 to 1
var _wind: float ## seconds that a wind still blows over the table


var _backs: ShaderMaterial

func _init() -> void:
	add_child(_leaves)
	add_child(_god)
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
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/prop.gdshader")
	look.set_shader_parameter("tint", Color(0.72, 0.70, 0.70))
	Shapes.node((things.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, look, self)
	things.free()
	for f: Vector3 in FLAMES:
		_fire(f)
	_shine(Vector3(0.05, 0.36, -3.85), 1.5, Color("5fa8ff")) # the seeing orb
	_shine(Vector3(-0.03, 0.46, -3.62), 0.3, Color("ffffff"))
	_shine(Vector3(0.24, 0.1, 4.3), 1.3, Color("4affdc")) # the open book
	_shine(Vector3(-2.15, 0.5, -3.45), 1.1, Color("ffc24a")) # the treasure
	_fire(Vector3(-0.95, 0.55, -3.35), 1.0, 4.6)
	var card := Shapes.plate(0.5, 0.7, 0.04)
	var back := Shapes.painted(preload("res://art/card_back.png"))
	_backs = back
	for i in 12:
		var n := Shapes.node(card, back, self)
		n.position = Vector3(1.15 + randf_range(-0.012, 0.012), 0.012 + i * 0.012, 3.05 + randf_range(-0.012, 0.012))
		n.rotation = Vector3(-PI / 2, -0.3 + randf_range(-0.05, 0.05), 0)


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


## A blow shakes the table: the candles bend, and a strong one turns pages of the book. calm: less than 1 in a crowd
func stir(jolt: float, calm: float) -> void:
	_gust = maxf(_gust, minf(1, jolt / STRONG))
	if jolt >= TURNS:
		_leaves.turn(BookLeaves.MANY if calm > 0.8 else 1)


## The mana flows faster: a wind goes over the table, and the god of victory looks on in the last minute
func blow(last: bool) -> void:
	_wind = 3.2
	_leaves.turn(BookLeaves.MANY, true)
	if last:
		_god.appear()


func hush() -> void:
	_gust = 0
	_wind = 0
	_god.hush()


func flicker(now: float, dt: float) -> void:
	_leaves.run(dt)
	_god.run(dt)
	_wind = maxf(0, _wind - dt)
	_gust = maxf(_gust * exp(-1.7 * dt), minf(1, _wind) * 0.75)
	for i in _flames.size():
		var k := 1 + sin(now * (11 + i * 0.7) + i * 2) * 0.06 + sin(now * 17.3 + i) * 0.05
		k += _gust * (0.34 * sin(now * 23 + i * 2.3) + 0.2 * sin(now * 37 + i))
		_flames[i].scale = Vector3(1 / k, k, 1 / k) * float(_flames[i].get_meta("size")) * (1 + 0.25 * _gust)
		_flames[i].rotation = Vector3(sin(now * 13 + i) * 0.35, 0, -0.75 + 0.45 * sin(now * 19 + i * 1.3)) * _gust
		_glows[i].set_shader_parameter("strength", 0.42 * k * (1 + 0.35 * _gust))
	for i in _shines.size():
		_shines[i].scale = Vector3.ONE * (1 + 0.06 * sin(now * 2.2 + i * 1.7) + 0.03 * sin(now * 9 + i)) * (1 + _gust * 0.22 * sin(now * 21 + i * 1.9))


## The backs of the cards that lie beside the board
func wear(back: Texture2D) -> void:
	_backs.set_shader_parameter("picture", back)
