class_name Sweep
extends MeshInstance3D
## The trace a weapon leaves in the air.

var _life: float
var _a: Array[Vector3] = []
var _b: Array[Vector3] = []
var _t: Array[float] = []
var _color: Color
var _shape := ImmediateMesh.new()


func _init(color: Color, life: float = 0.24) -> void:
	_life = life
	_color = color
	mesh = _shape
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/sweep.gdshader")
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 5
	visible = false


func clear() -> void:
	_a.clear()
	_b.clear()
	_t.clear()
	visible = false


func add(a: Vector3, b: Vector3, on: bool, dt: float) -> void:
	for i in range(_t.size() - 1, -1, -1):
		_t[i] -= dt
		if _t[i] <= 0:
			_t.remove_at(i)
			_a.remove_at(i)
			_b.remove_at(i)
	if on:
		if _t and _t[0] > _life - 0.16:
			var a0 := _a[0]
			var b0 := _b[0]
			for k: float in [0.33, 0.67]:
				var m := b0.lerp(b, k) - a
				_push(a0.lerp(a, k), a + m.normalized() * lerpf(b0.distance_to(a), b.distance_to(a), k), _life - 0.01)
		_push(a, b, _life)
	visible = _t.size() > 1
	_shape.clear_surfaces()
	if not visible:
		return
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _t.size():
		_shape.surface_set_color(Color(_color, _t[i] / _life * 0.05))
		_shape.surface_add_vertex(_a[i] * Shapes.S)
		_shape.surface_set_color(Color(_color, _t[i] / _life))
		_shape.surface_add_vertex(_b[i] * Shapes.S)
	_shape.surface_end()


func _push(a: Vector3, b: Vector3, t: float) -> void:
	_a.push_front(a)
	_b.push_front(b)
	_t.push_front(t)
