class_name Fx
extends Node3D
## Painted effects: sparks, rings and cracks on the ground, weapon sweeps, arrows.
## Places are given in body heights (see Shapes.S); this node itself lies unscaled on the table.

enum {PUFF, STAR, LEAF, RING}
const MAX := 900
const S := Shapes.S
const RING_ART := preload("res://art/ring.png")
const CRACK_ART := preload("res://art/crack.png")
const MARK := preload("res://shaders/mark.gdshader")
const WHITE: Array[Color] = [Color.WHITE]

class Mark:
	var node: MeshInstance3D
	var look: ShaderMaterial
	var life: float
	var whole: float
	var size: float
	var grow: float
	var color: Color
	var up: bool

class Shot:
	var node: MeshInstance3D
	var from: Vector3
	var to: Vector3
	var t: float
	var time: float
	var colors: Array[Color]
	var bend: float
	var leaves: bool
	var big: float

var now: float
var flair := Flair.new(self)
var breath := Breath.new(self)
var shake: float
var _next: int
var _many := MultiMesh.new()
var _look := ShaderMaterial.new()
var _marks: Array[Mark] = []
var _shots: Array[Shot] = []
var _idle_arrows: Array[MeshInstance3D] = []
var _arrow := CylinderMesh.new()
var _arrow_look := StandardMaterial3D.new()


func _init() -> void:
	var quad := QuadMesh.new()
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.use_custom_data = true
	_many.mesh = quad
	_many.instance_count = MAX
	_look.shader = preload("res://shaders/sparks.gdshader")
	_look.set_shader_parameter("sprites", preload("res://art/sprites.png"))
	_look.render_priority = 5
	for i in MAX:
		_many.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3(-99, 0, 0), Vector3.ZERO))
		_many.set_instance_custom_data(i, Color(0.01, 0, 0, 0))
	var sparks := MultiMeshInstance3D.new()
	sparks.multimesh = _many
	sparks.material_override = _look
	sparks.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 60, 100))
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	add_child(flair)
	add_child(breath)
	_arrow.top_radius = 0.009 * S
	_arrow.bottom_radius = 0.009 * S
	_arrow.height = 0.4 * S
	_arrow.radial_segments = 5
	_arrow.rings = 0
	_arrow_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_look.albedo_color = Color("fff3c0")


## One spark. fall = pull to the ground, floor_y = it does not sink below
func spark(p: Vector3, pic: int, color: Color, size: float, life: float, speed: Vector3 = Vector3.ZERO, grow: float = 0.0,
		drag: float = 1.0, fall: float = 0.0, spin: float = 0.0, alpha: float = 1.0, floor_y: float = 0.02) -> void:
	_put(p, speed * S, floor_y * S, fall * S, drag, spin, Color(color, alpha * (flair.calm if pic == PUFF else 1.0)), Color(life, size * S, grow * S, pic))


## A spark that circles round a place: turns a second, upward speed, how fast the ring widens
func circle(p: Vector3, radius: float, pic: int, color: Color, size: float, life: float, turns: float, rise: float, widen: float) -> void:
	_put(p, Vector3(turns, rise * S, widen * S), -9.0, radius * S, 0.3, randf_range(-6, 6), color, Color(life, size * S, 0, pic + 10))


func _put(p: Vector3, speed: Vector3, low: float, fall: float, drag: float, spin: float, color: Color, custom: Color) -> void:
	_next = (_next + 1) % MAX
	_many.set_instance_transform(_next, Transform3D(p * S, speed, Vector3(now, low, fall), Vector3(drag, randf() * 6, spin)))
	_many.set_instance_color(_next, color)
	_many.set_instance_custom_data(_next, custom)


func burst(p: Vector3, n: int, speed: float, pic: int, colors: Array[Color], size: float, life: float, grow: float = 0.0,
		drag: float = 1.0, fall: float = 0.0, alpha: float = 1.0, floor_y: float = 0.02) -> void:
	for i in ceili(n * flair.calm):
		var a := randf() * TAU
		var e := randf_range(-0.4, 1)
		var s := speed * randf_range(0.35, 1)
		spark(p, pic, colors.pick_random(), size * randf_range(0.6, 1.3), life * randf_range(0.6, 1.2),
			Vector3(cos(a) * s * (1 - e * 0.4), s * (e * 0.8 + 0.25), sin(a) * s * (1 - e * 0.4)), grow, drag, fall, randf_range(-7, 7), alpha, floor_y)


const DUST: Array[Color] = [Color("ecdcb8"), Color("dfca9c"), Color("f4e8cc")]

func dust(p: Vector3, n: int = 6, k: float = 1.0) -> void:
	burst(p + Vector3(0, 0.04, 0), n, 0.7 * k, PUFF, DUST, 0.22 * k, 0.65, 0.5 * k, 3.2, -0.25, 0.6)


## The moment of contact: a star, chips, a ring
func blow(p: Vector3, color: Color, heavy: bool) -> void:
	spark(p, STAR, Color("fffbe6"), 0.62 if heavy else 0.42, 0.13, Vector3.ZERO, 1.4)
	spark(p, STAR, color, 0.85 if heavy else 0.58, 0.17, Vector3.ZERO, 1.2, 1, 0, 0, 0.8)
	flair.flash(p, color.lerp(Color("ffd873"), 0.4), 0.85 if heavy else 0.55, 0.09) # small and short: he who is hit must be seen
	flair.cut(p, color.lightened(0.25), 1.15 if heavy else 0.8, randf() * TAU)
	spark(p, RING, Color("ffd873"), 0.2, 0.24, Vector3.ZERO, 4.2 if heavy else 2.8, 1, 0, 0, 0.8)
	burst(p, 16 if heavy else 10, 2.3, STAR, [Color("fff3c4"), color, Color("ffb84d")], 0.075, 0.42, 0, 1.4, 5)
	burst(p, 4, 0.7, PUFF, [Color("efe2c4")], 0.16, 0.4, 0.5, 3, 0, 0.5)


## A ring or a crack lying on the ground; up = it faces the eye instead; turn: which way it lies, INF: by chance
func mark(p: Vector3, art: Texture2D, size: float, grow: float, life: float, color: Color = Color.WHITE, up: bool = false, turn: float = INF) -> void:
	var m: Mark = null
	for q in _marks:
		if q.life <= 0:
			m = q
			break
	if not m:
		m = Mark.new()
		m.look = ShaderMaterial.new()
		m.look.shader = MARK
		m.look.render_priority = 1
		m.node = Shapes.node(QuadMesh.new(), m.look, self, false)
		_marks.append(m)
	m.look.set_shader_parameter("picture", art)
	m.life = life
	m.whole = life
	m.size = size
	m.grow = grow
	m.color = color
	m.up = up
	m.node.visible = true
	m.node.position = (p if up else p + Vector3(0, 0.03, 0)) * S
	m.node.rotation = Vector3(-PI / 2, 0.0 if up else randf() * TAU if turn == INF else turn, 0)


func ring(p: Vector3, size: float, grow: float, life: float, color: Color = Color.WHITE, up: bool = false) -> void:
	mark(p, RING_ART, size, grow, life, color, up)


func crack(p: Vector3, size: float, grow: float, life: float) -> void:
	mark(p, CRACK_ART, size, grow, life)


## Coloured dust that has settled; way: it was thrown there
func powder(p: Vector3, color: Color, size: float, way: Vector3 = Vector3.ZERO) -> void:
	mark(p, preload("res://art/powder_far.png") if way else preload("res://art/powder.png"), size, 0.05, 5.0, color, false, atan2(-way.z, way.x) if way else INF)


func jolt(k: float) -> void:
	shake = maxf(shake, k)


func shoot(from: Vector3, to: Vector3, time: float, colors: Array[Color], bend: float, leaves: bool = false, big: float = 1) -> void:
	var s := Shot.new()
	s.node = _idle_arrows.pop_back() if _idle_arrows else Shapes.node(_arrow, _arrow_look, self)
	s.node.visible = true
	s.from = from
	s.to = to
	s.time = time
	s.colors = colors
	s.bend = bend * from.distance_to(to)
	s.leaves = leaves
	s.big = big
	_shots.append(s)


func clear() -> void:
	for s in _shots:
		s.node.visible = false
		_idle_arrows.append(s.node)
	_shots.clear()
	flair.clear()
	breath.clear()


func run(dt: float, eye: Basis) -> void:
	now += dt
	_look.set_shader_parameter("now", now)
	flair.run(dt, eye)
	breath.run(dt)
	for m in _marks:
		if m.life <= 0:
			continue
		m.life -= dt
		m.size += m.grow * dt
		m.node.visible = m.life > 0
		if m.up:
			m.node.basis = eye
		m.node.scale = Vector3.ONE * maxf(m.size, 0.001) * S
		m.look.set_shader_parameter("tint", Color(m.color, minf(1, maxf(m.life, 0) / m.whole * 1.8) * 0.9))
	for i in range(_shots.size() - 1, -1, -1):
		_fly(_shots[i], dt)
		if _shots[i].t >= _shots[i].time:
			_shots[i].node.visible = false
			_idle_arrows.append(_shots[i].node)
			_shots.remove_at(i)


func _fly(s: Shot, dt: float) -> void:
	s.t += dt
	var k := s.t / s.time
	var p := _path(s, k)
	var ahead := _path(s, k + 0.05) - p
	s.node.position = p * S
	if ahead.length() > 0.001:
		s.node.quaternion = Quaternion(Vector3.UP, ahead.normalized())
	s.node.scale = Vector3.ONE * s.big
	spark(p, PUFF, s.colors.pick_random(), 0.13 * s.big, 0.34, Vector3.ZERO, -0.2, 1, 0, 0, 0.8)
	spark(p, STAR, s.colors[0], 0.07, 0.4, Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.4), randf_range(-0.4, 0.4)), 0, 1, 0, 5)
	flair.flash(p, s.colors[0], 0.5 * s.big, 0.06)
	if s.leaves and randf() < 0.3:
		spark(p, LEAF, Color("a5cc66"), 0.08, 0.5, Vector3(randf_range(-0.3, 0.3), -0.2, 0), 0, 1, 0, 5)


func _path(s: Shot, k: float) -> Vector3:
	return s.from.lerp(s.to, k) + Vector3(0, sin(PI * clampf(k, 0, 1)) * s.bend, 0)
