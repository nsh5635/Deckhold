class_name Breath
extends MultiMeshInstance3D
## The breath of dragons: it leaves the mouth thin, spreads, flickers, and runs sideways along the ground. And burning ground.
## Places are given in body heights, like in Fx.

const MAX := 320
const S := Shapes.S
const LOOK := preload("res://shaders/breath.gdshader")
const EVERY := 1 / 75.0
const FIRE: Dictionary[String, Color] = {"human": Color("5aa8ff"), "elf": Color("6fdc52"), "goblin": Color("ff7a18"), "dark": Color("9a4cff")}

class Stream:
	var mouth: Callable ## where it comes from now
	var to: Vector3
	var color: Color
	var tribe: String
	var wide: float ## to each side, for one of length
	var left: float
	var due: float

class Blaze:
	var at: Vector3
	var r: float
	var color: Color
	var left: float
	var due: float

var _now: float
var _next: int
var _look := ShaderMaterial.new()
var _streams: Array[Stream] = []
var _blazes: Array[Blaze] = []
var _fx: Fx


func _init(fx: Fx) -> void:
	_fx = fx
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = MAX
	_look.shader = LOOK
	_look.render_priority = 4
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	_look.set_shader_parameter("noise", ImageTexture.create_from_image(noise.get_seamless_image(128, 128)))
	material_override = _look
	custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 60, 100))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clear()


func clear() -> void:
	_streams.clear()
	_blazes.clear()
	for i in MAX:
		multimesh.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3(-99, 0, 0), Vector3.ONE))
		multimesh.set_instance_custom_data(i, Color(0.01, 0, 0, 0))


func blow(mouth: Callable, to: Vector3, tribe: String, wide: float, time: float) -> void:
	var s := Stream.new()
	s.mouth = mouth
	s.to = to
	s.tribe = tribe
	s.color = FIRE[tribe]
	s.wide = wide
	s.left = time
	_streams.append(s)


func blaze(at: Vector3, r: float, tribe: String, time: float) -> void:
	var b := Blaze.new()
	b.at = at
	b.r = r
	b.color = FIRE[tribe]
	b.left = time
	_blazes.append(b)


func _puff(p: Vector3, speed: Vector3, floor_y: float, rise: float, drag: float, color: Color, life: float, size: float, grow: float, strong: float) -> void:
	_next = (_next + 1) % MAX
	multimesh.set_instance_transform(_next, Transform3D(p * S, speed * S, Vector3(_now, floor_y * S, rise * S), Vector3(drag, randf() * TAU, randf())))
	multimesh.set_instance_color(_next, color)
	multimesh.set_instance_custom_data(_next, Color(life, size * S, grow * S, strong))


## One flame in the air, for who trails or breathes them himself
func puff(p: Vector3, speed: Vector3, color: Color, life: float, size: float, grow: float) -> void:
	_puff(p, speed, 0.05, 0.4, 1.6, color, life, size, grow, 0.9)


func run(dt: float) -> void:
	_now += dt
	_look.set_shader_parameter("now", _now)
	for i in range(_streams.size() - 1, -1, -1):
		var s := _streams[i]
		s.left -= dt
		s.due += minf(dt, 0.1)
		while s.due > EVERY:
			s.due -= EVERY
			_breathe(s)
		if s.left <= 0:
			_streams.remove_at(i)
	for i in range(_blazes.size() - 1, -1, -1):
		var b := _blazes[i]
		b.left -= dt
		b.due += minf(dt, 0.1)
		while b.due > EVERY * 3:
			b.due -= EVERY * 3
			var a := randf() * TAU
			var p := b.at + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * b.r
			_puff(p + Vector3(0, 0.08, 0), Vector3(0, randf_range(0.5, 1.1), 0), p.y, 0.4, 1.0, b.color, randf_range(0.45, 0.8), randf_range(0.28, 0.5), -0.1, 0.85)
			if randf() < 0.2:
				_fx.spark(p, Fx.STAR, b.color.lightened(0.5), 0.05, 0.8, Vector3(randf_range(-0.3, 0.3), randf_range(0.8, 1.6), 0), 0, 0.5)
		if b.left <= 0:
			_blazes.remove_at(i)


func _breathe(s: Stream) -> void:
	var from: Vector3 = s.mouth.call()
	var way := s.to - from
	var far := way.length()
	if far < 0.05:
		return
	way /= far
	var side := way.cross(Vector3.UP).normalized()
	var sway := sin(_now * 9) * 0.3
	var out_ := (side * (randfn(0, 0.5) + sway) + way.cross(side) * randfn(0, 0.28)) * s.wide
	var drag := 2.2
	_puff(from, (way + out_).normalized() * far * drag * randf_range(1.0, 1.5), s.to.y + 0.05, randf_range(0.3, 1.2), drag, s.color,
		randf_range(0.75, 1.15), randf_range(0.2, 0.34), randf_range(1.2, 1.9) * (0.6 + s.wide), 0.95)
	if randf() < 0.35:
		var leaf := s.tribe == "elf"
		_fx.spark(from, Fx.LEAF if leaf else Fx.STAR, ([Color("a9dd6b"), Color("ffe27a"), Color("e3f7b5")] as Array[Color]).pick_random() if leaf else s.color.lightened(0.6),
			0.12 if leaf else 0.06, 1.0, (way + out_ * 1.2).normalized() * far * 2.0, 0, 1.6, 0.6, 6)
