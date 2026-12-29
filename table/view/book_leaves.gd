class_name BookLeaves
extends Node3D
## Pages of the open book on the table (art/props.glb) that a gust turns over

const SPINE := Vector3(0.5, 0.1, 4.35)
const ALONG := Vector3(-0.147, 0, 0.908) ## the way the spine runs, towards the player
const SIZE := Vector2(0.62, 0.9)
const MANY := 3
const TURN := 0.85 ## seconds one page needs
const APART := 0.2
const REST := 7.0 ## seconds until a gust can turn them again

var _pages: Array[MeshInstance3D] = []
var _t: float = 99
var _count: int


func _init() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = SIZE
	sheet.subdivide_width = 9
	sheet.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2)) # the shader bends it out of its own box
	position = SPINE
	rotation.y = atan2(ALONG.x, ALONG.z)
	for i in MANY:
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/leaf.gdshader")
		look.set_shader_parameter("size", SIZE)
		var n := Shapes.node(sheet, look, self, false)
		n.position.y = 0.006 * i
		n.visible = false
		_pages.append(n)


func turn(count: int, now: bool = false) -> void:
	if now or _t > REST:
		_t = 0
		_count = mini(count, MANY)


func run(dt: float) -> void:
	_t += dt
	for i in MANY:
		var k := (_t - i * APART) / TURN
		_pages[i].visible = i < _count and k > 0 and k < 1
		if _pages[i].visible:
			(_pages[i].material_override as ShaderMaterial).set_shader_parameter("turn", smoothstep(0, 1, k))
