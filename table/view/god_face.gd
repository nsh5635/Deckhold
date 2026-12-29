class_name GodFace
extends Node3D
## The god of victory looks over the far end of the table for a moment when the mana flows three times as fast.
## Without its picture nothing is shown.

const PICTURE := "res://art/scene/god.webp"
const AT := Vector3(0.1, 0.6, -5.2)
const SIZE := 3.5
const LONG := 4.6 ## seconds
const BRIGHT := 0.95

var _look: ShaderMaterial
var _node: MeshInstance3D
var _t := LONG


func appear() -> void:
	if not _node:
		if not ResourceLoader.exists(PICTURE):
			return
		_look = ShaderMaterial.new()
		_look.shader = preload("res://shaders/god.gdshader")
		_look.set_shader_parameter("picture", load(PICTURE))
		var quad := QuadMesh.new()
		quad.size = Vector2(SIZE, SIZE)
		_node = Shapes.node(quad, _look, self, false)
		_node.position = AT
	_t = 0
	_node.visible = true


func hush() -> void:
	_t = LONG
	if _node:
		_node.visible = false


func run(dt: float) -> void:
	if _t >= LONG:
		return
	_t += dt
	_look.set_shader_parameter("seen", smoothstep(0, 1.3, _t) * BRIGHT)
	_look.set_shader_parameter("gone", smoothstep(LONG - 1.6, LONG, _t))
	_node.position.y = AT.y + 0.12 * _t
	if _t >= LONG:
		hush()
