class_name Snare
extends MeshInstance3D
## What holds somebody fast and is seen: a net of rope, or a cobweb. It falls over him, and flies apart when it ends.

const ROPE := Color("e8c48a")
const WEB := Color(0.93, 0.95, 1, 0.8)

static var _dome: SphereMesh
var _look := ShaderMaterial.new()
var _t: float
var _left: float ## how much of it is still to be seen


func _init() -> void:
	if not _dome:
		_dome = SphereMesh.new()
		_dome.radius = 0.5
		_dome.height = 1.0
		_dome.radial_segments = 20
		_dome.rings = 10
	mesh = _dome
	_look.shader = preload("res://shaders/snare.gdshader")
	_look.render_priority = 4
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func run(dt: float, on: bool, web: bool, at: Vector3, size: float) -> void:
	if on and not visible:
		_t = 0
		_left = 1
		_look.set_shader_parameter("web", 1.0 if web else 0.0)
		_look.set_shader_parameter("tint", WEB if web else ROPE)
		visible = true
	if not visible:
		return
	_t += dt
	if not on:
		_left -= dt * 5
		if _left <= 0:
			visible = false
			return
	_look.set_shader_parameter("shown", _left)
	var fall := clampf(_t / 0.22, 0, 1)
	var pull := sin(_t * 23) * 0.03 * exp(-_t * 1.5)
	position = at + Vector3(0, 0.42 * size + (1 - fall) * 0.7, 0)
	rotation.y = pull * 3
	scale = Vector3(0.78 + 0.5 * (1 - fall) + pull + 0.6 * (1 - _left), 1.12 - 0.3 * (1 - fall), 0.78 + 0.5 * (1 - fall) - pull + 0.6 * (1 - _left)) * size
