class_name Cine
extends Node3D
## A draft of a richer look for the fight: painted strokes, light from high windows, ink and light where blades meet,
## and a short black and white picture at a heavy blow. Off unless `on` is set.

const S := Shapes.S
const MAX := 420
const OURS := Color("22f0b0")
const THEIRS := Color("ff3b4e")

class Stroke:
	var node: MeshInstance3D
	var look: ShaderMaterial
	var age: float = 9
	var life: float = 1

var on := false:
	set(v):
		on = v
		visible = v
		_sheet.visible = v
		_stage.fx.quiet = v
		var air := _stage.get_viewport().find_world_3d().environment if v else null
		if air: # shade where things meet
			air.ssao_enabled = true
			air.ssao_radius = 0.35
			air.ssao_intensity = 1.0
		RenderingServer.global_shader_parameter_set("cine", 1.0 if v else 0.0)

var _stage: FightView
var _paint := ShaderMaterial.new()
var _grade := ShaderMaterial.new()
var _sheet := CanvasLayer.new()
var _strokes: Array[Stroke] = []
var _many := MultiMesh.new()
var _shard := ShaderMaterial.new()
var _next: int
var _now: float
var _hit: float ## seconds since the last heavy blow
var _calm: float ## seconds until the next one may stop the picture
var _slow: float
var _at: Vector3
var _dice := RandomNumberGenerator.new()


func _init(stage: FightView) -> void:
	_stage = stage
	_hit = 9
	_dice.seed = 5
	var quad := QuadMesh.new()
	_paint.shader = load("res://draft/paint.gdshader")
	_paint.set_shader_parameter("hall", load("res://art/scene/hall.jpg"))
	_paint.render_priority = -120
	var over := Shapes.node(quad, _paint, self, false)
	over.custom_aabb = AABB(Vector3.ONE * -90, Vector3.ONE * 180)
	_grade.shader = load("res://draft/grade.gdshader")
	var rect := ColorRect.new()
	rect.material = _grade
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.layer = 0
	_sheet.add_child(rect)
	add_child(_sheet)
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.use_custom_data = true
	_many.mesh = _splinter()
	_many.instance_count = MAX
	for i in MAX:
		_many.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -50, 0)))
		_many.set_instance_custom_data(i, Color(-99, 1, 0, 0))
	_shard.shader = load("res://draft/shard.gdshader")
	_shard.render_priority = 12
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many
	node.material_override = _shard
	node.custom_aabb = AABB(Vector3.ONE * -90, Vector3.ONE * 180)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	visible = false
	_sheet.visible = false


static func _splinter() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(-1, 0.1, 0), Vector3(0.1, 0.6, 0), Vector3(1, -0.05, 0), Vector3(-1, 0.1, 0), Vector3(1, -0.05, 0), Vector3(-0.2, -0.5, 0)]:
		st.add_vertex(p)
	return st.commit()


## The slowest moment is right after a heavy blow
func pace() -> float:
	return 1.0 if not on or _slow <= 0 else 0.12 if _slow > 0.16 else 0.45


func strike(who: Fighter, by: Fighter, share: float, last: bool) -> void:
	if not on:
		return
	var heavy := last or share > 0.16
	var team := by.team if by else 1 - who.team
	var tint := OURS if team == 0 else THEIRS
	var at := who.mid(0.6)
	var eye := _stage.camera.basis
	var dir := (who.spot - by.spot).normalized() if by else Vector3.RIGHT
	var way := atan2(dir.dot(eye.y), dir.dot(eye.x)) + _dice.randf_range(0.35, 1.0) * (1 if _dice.randf() < 0.5 else -1)
	_brush(at, tint, 2.5 if last else 2.1 if heavy and _calm <= 0 else 1.3 if heavy else 0.9, way, 0.6 if heavy else 0.3, 1.0)
	if last or heavy and _calm <= 0:
		_brush(at, tint, 2.3 if last else 1.8, way + PI + _dice.randf_range(0.5, 1.0), 0.75, 0.0)
	_spray(at, dir, tint, 58 if last else 40 if heavy else 14, 5.2 if heavy else 3.2)
	if heavy and _calm <= 0:
		_calm = 2.4
		_hit = 0
		_slow = 0.34
		_at = at


func _brush(at: Vector3, tint: Color, size: float, turn: float, life: float, light: float) -> void:
	var s: Stroke = null
	for q in _strokes:
		if q.age >= q.life:
			s = q
			break
	if not s:
		if _strokes.size() > 14:
			return
		s = Stroke.new()
		s.look = ShaderMaterial.new()
		s.look.shader = load("res://draft/brush.gdshader")
		s.look.render_priority = 11
		s.node = Shapes.node(QuadMesh.new(), s.look, self, false)
		_strokes.append(s)
	s.age = 0
	s.life = life
	s.look.set_shader_parameter("tint", tint)
	s.look.set_shader_parameter("light", light)
	s.look.set_shader_parameter("seed", _dice.randf() * 40)
	s.node.position = at * S
	s.node.basis = (_stage.camera.basis * Basis(Vector3.BACK, turn) * Basis.from_scale(Vector3(1, -1 if _dice.randf() < 0.5 else 1, 1))).scaled_local(Vector3(1.3, 0.62, 1) * size * S)


func _spray(at: Vector3, dir: Vector3, tint: Color, n: int, speed: float) -> void:
	for i in n:
		_next = (_next + 1) % MAX
		var v := (dir * _dice.randf_range(0.2, 1.2) + Vector3(_dice.randfn(0, 0.5), _dice.randf_range(-0.15, 0.9), _dice.randfn(0, 0.5))) * speed * _dice.randf_range(0.3, 1) * S
		_many.set_instance_transform(_next, Transform3D(v, Vector3(_dice.randf() * 6, _dice.randf_range(-14, 14), 0), Vector3.ZERO, at * S))
		var bright := i % 4 == 0
		_many.set_instance_color(_next, tint.lightened(0.35) if bright else Color("07090e"))
		_many.set_instance_custom_data(_next, Color(_now, _dice.randf_range(0.35, 0.95), _dice.randf_range(0.012, 0.03) if bright else _dice.randf_range(0.018, 0.06), 0.9))


func run(dt: float, real: float) -> void:
	if not on:
		return
	_now += dt
	_hit += real
	_calm -= real
	_slow -= real
	for s in _strokes:
		s.age += dt if _slow > 0.16 else real
		s.node.visible = s.age < s.life
		s.look.set_shader_parameter("age", s.age / s.life)
	_shard.set_shader_parameter("now", _now)
	var cam := _stage.camera
	_paint.set_shader_parameter("sharp_at", cam.now.far)
	_grade.set_shader_parameter("now", _now)
	_grade.set_shader_parameter("hit", 1.0 if _hit < 0.066 else 2.0 if _hit < 0.115 else 0.0)
	_grade.set_shader_parameter("rush", maxf(0, 1 - _hit / 0.4))
	var size := get_viewport().get_visible_rect().size
	if _hit < 1 and size.y > 0:
		_grade.set_shader_parameter("centre", cam.unproject_position(_at * S) / size)
	_grade.set_shader_parameter("shape", size.y / maxf(1, size.x))
