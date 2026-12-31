class_name Crescent
extends MeshInstance3D
## The moon of light that a master's blade draws round him: it opens from one side to the other, flies out a little and fades.

const LOOK := preload("res://shaders/crescent.gdshader")
const PARTS := 40
const LIFE := 0.42

static var _shape: ArrayMesh
var _look := ShaderMaterial.new()
var _age := 9.0
var _at: Vector3
var _ahead: Vector3
var _size: float


func _init() -> void:
	if not _shape:
		_shape = _arc()
	mesh = _shape
	_look.shader = LOOK
	_look.render_priority = 6
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Lies flat, open towards +z; UV.x along the arc, UV.y from the inner edge to the outer one
static func _arc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in PARTS + 1:
		var k := i / float(PARTS)
		var a := (k - 0.5) * deg_to_rad(210)
		var fat := sin(PI * k) ** 0.7 * 0.42
		for side in 2:
			var r := 1.0 - fat * (1 - side)
			st.set_uv(Vector2(k, side))
			st.add_vertex(Vector3(sin(a) * r, 0, cos(a) * r))
	return st.commit()


## at: middle of who strikes; face: which way he looks; tilt: how the blade lies; back: it runs the other way
func draw(at: Vector3, face: float, size: float, tilt: float, back: bool, color: Color) -> void:
	_age = 0
	_at = at
	_size = size
	_ahead = Vector3(sin(face), 0, cos(face))
	basis = Basis(Vector3.UP, face) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, 0.12)
	if back:
		basis = basis * Basis.from_scale(Vector3(-1, 1, 1))
	_look.set_shader_parameter("tint", color)


func run(dt: float) -> void:
	if _age > LIFE:
		visible = false
		return
	_age += dt
	visible = _age <= LIFE
	var k := clampf(_age / LIFE, 0, 1)
	position = (_at + _ahead * _size * 0.35 * k) * Shapes.S
	scale = Vector3.ONE * _size * Shapes.S * (0.82 + 0.3 * k)
	_look.set_shader_parameter("open", clampf(_age / 0.1, 0, 1))
	_look.set_shader_parameter("fade", 1 - k * k)
