class_name Flair
extends Node3D
## The bright part of the effects: flashes of light, cuts, magic circles, pillars, falling stars, numbers.
## Places are given in body heights, like in Fx.

const GLOW := preload("res://art/glow.png")
const CIRCLE := preload("res://art/circle.png")
const SLASH := preload("res://art/slash.png")
const LIGHT := preload("res://shaders/flair.gdshader")
const S := Shapes.S

const NEAR := 1.8 ## lights closer than this add up
const CROWDING := 0.55
const DIMMEST := 0.22
const LINE := 0.3 ## numbers this close are set one above the other

enum Lie {FLAT, EYE} ## on the ground, or facing the eye

class Glare:
	var node: MeshInstance3D
	var look: ShaderMaterial
	var age: float = 9
	var life: float = 1
	var at: Vector3
	var size: float
	var grow: float
	var turn: float
	var spin: float
	var color: Color
	var lie: Lie

class Column:
	var node: MeshInstance3D
	var look: ShaderMaterial
	var at: Vector3
	var bright: float
	var age: float = 9
	var life: float = 1
	var wide: float
	var high: float

class Star: ## falls from the sky
	var from: Vector3
	var to: Vector3
	var age: float
	var life: float
	var size: float

class Number:
	var node: Label3D
	var age: float = 9
	var at: Vector3
	var way: float
	var big: float
	var of: int ## whose hurt it tells, 0: nobody's
	var sum: int

var _glares: Array[Glare] = []
var _columns: Array[Column] = []
var _stars: Array[Star] = []
var _numbers: Array[Number] = []
var _tube := CylinderMesh.new()
var _fx: Fx
var calm := 1.0 ## how bright the lights are: 1 when few fight, less in a crowd (FightView)


func _init(fx: Fx) -> void:
	_fx = fx
	_tube.top_radius = 1
	_tube.bottom_radius = 0.8
	_tube.height = 1
	_tube.cap_top = false
	_tube.cap_bottom = false
	_tube.radial_segments = 24
	_tube.rings = 0


## Lights that burn close by already leave less room for one more, so that many together do not hide who stands in them
func _room(at: Vector3) -> float:
	var busy := 0.0
	for g in _glares:
		if g.lie == Lie.EYE and g.age < g.life and g.at.distance_to(at) < NEAR:
			busy += g.color.a * minf(g.size, 3) * 0.5 * (1 - g.age / g.life)
	for c in _columns:
		if c.age < c.life and c.at.distance_to(at) < NEAR:
			busy += c.bright * minf(c.wide, 1) * 2 * (1 - c.age / c.life)
	return calm * maxf(DIMMEST, 1 / (1 + CROWDING * busy))


func _glare(picture: Texture2D, core: float, at: Vector3, color: Color, size: float, life: float, grow: float, lie: Lie, turn: float, spin: float) -> void:
	var g: Glare = null
	for q in _glares:
		if q.age >= q.life:
			g = q
			break
	if not g:
		if _glares.size() > 70:
			return
		g = Glare.new()
		g.look = ShaderMaterial.new()
		g.look.shader = LIGHT
		g.look.render_priority = 6
		g.node = Shapes.node(QuadMesh.new(), g.look, self, false)
		g.node.visible = false # until its first picture
		_glares.append(g)
	g.look.set_shader_parameter("picture", picture)
	g.look.set_shader_parameter("core", core)
	g.look.set_shader_parameter("soft", 1.0 if picture == GLOW else 0.0)
	g.age = 0
	g.life = life
	g.at = at
	g.size = size
	g.grow = grow
	g.turn = turn
	g.spin = spin
	g.color = Color(color, color.a * (_room(at) if lie == Lie.EYE else 1.0))
	g.lie = lie


func flash(at: Vector3, color: Color, size: float, life: float = 0.22, grow: float = 0.0) -> void:
	_glare(GLOW, 0.7, at, color, size, life, grow, Lie.EYE, 0, 0)


## A cut through the air; turn = which way it goes on the screen
func cut(at: Vector3, color: Color, size: float, turn: float, life: float = 0.2) -> void:
	_glare(SLASH, 0.9, at, color, size, life, size * 1.6, Lie.EYE, turn, 5)


func circle(at: Vector3, color: Color, size: float, life: float, spin: float = 1.2) -> void:
	_glare(CIRCLE, 0.25, at + Vector3(0, 0.04, 0), color, size, life, size * 0.12, Lie.FLAT, randf() * TAU, spin)


func pillar(at: Vector3, color: Color, wide: float, high: float, life: float) -> void:
	var c: Column = null
	for q in _columns:
		if q.age >= q.life:
			c = q
			break
	if not c:
		if _columns.size() > 12:
			return
		c = Column.new()
		c.look = ShaderMaterial.new()
		c.look.shader = preload("res://shaders/pillar.gdshader")
		c.look.render_priority = 4
		c.node = Shapes.node(_tube, c.look, self, false)
		c.node.visible = false # until its first picture
		_columns.append(c)
	c.at = at
	c.bright = 0 # not counted against itself
	c.bright = color.a * _room(at)
	c.look.set_shader_parameter("tint", Color(color, c.bright))
	c.node.position = (at + Vector3(0, high / 2, 0)) * S
	c.age = 0
	c.life = life
	c.wide = wide
	c.high = high


func star(from: Vector3, to: Vector3, life: float, size: float) -> void:
	var s := Star.new()
	s.from = from
	s.to = to
	s.life = life
	s.size = size
	_stars.append(s)


## What a blow took from somebody; blows that follow at once are added up in one number
func hurt(whose: int, at: Vector3, much: int, color: Color, big: float) -> void:
	for n in _numbers:
		if n.of == whose and n.age < 0.3:
			n.sum += much
			n.node.text = str(n.sum)
			if big > n.big:
				n.big = big
				n.node.modulate = color
				n.node.outline_modulate = color.darkened(0.8)
			return
	var told := number(at, str(much), color, big)
	if told:
		told.of = whose
		told.sum = much


## A free place for a new number: above those that have just come up there
func _free(at: Vector3, wide: float) -> Vector3:
	for i in 4:
		if not _numbers.any(func(n: Number) -> bool: return n.age < 0.55 and absf(n.at.x - at.x) < 0.1 * (wide + n.node.text.length() * n.big) and absf(n.at.y - at.y) < LINE * 0.9 and absf(n.at.z - at.z) < 0.8):
			break
		at.y += LINE
	return at


func number(at: Vector3, text: String, color: Color, big: float) -> Number:
	var n: Number = null
	for q in _numbers:
		if q.age > 1:
			n = q
			break
	if not n:
		if _numbers.size() > 24:
			return null
		n = Number.new()
		n.node = Label3D.new()
		n.node.font = Shapes.TEXT
		n.node.font_size = 64
		n.node.pixel_size = 0.0026
		n.node.outline_size = 22
		n.node.shaded = false
		n.node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		n.node.no_depth_test = true
		n.node.render_priority = 15
		n.node.outline_render_priority = 14
		add_child(n.node)
		n.node.visible = false # until its first picture
		_numbers.append(n)
	n.node.text = text
	n.node.modulate = color
	n.node.outline_modulate = color.darkened(0.8)
	n.age = 0
	n.at = _free(at, text.length() * big)
	n.way = randf_range(-0.2, 0.2)
	n.big = big
	n.of = 0
	return n


func clear() -> void:
	_stars.clear()
	for g in _glares:
		g.age = 9
		g.life = 1
		g.node.visible = false
	for c in _columns:
		c.age = 9
		c.life = 1
		c.node.visible = false
	for n in _numbers:
		n.age = 9
		n.node.visible = false


func run(dt: float, eye: Basis) -> void:
	for g in _glares:
		if g.age >= g.life:
			continue
		g.age += dt
		g.node.visible = g.age < g.life
		g.turn += g.spin * dt
		var k := g.age / g.life
		g.node.basis = (eye * Basis(Vector3.BACK, g.turn) if g.lie == Lie.EYE else Basis(Vector3.UP, g.turn) * Basis(Vector3.RIGHT, -PI / 2)).scaled_local(Vector3.ONE * maxf(0.001, g.size + g.grow * g.age) * S)
		g.node.position = g.at * S
		var strong := 1 - k * k if g.lie == Lie.EYE else minf(1, k * 6) * minf(1, (1 - k) * 2.5)
		g.look.set_shader_parameter("tint", Color(g.color, g.color.a * strong))
	for c in _columns:
		if c.age >= c.life:
			continue
		c.age += dt
		c.node.visible = c.age < c.life
		var k := c.age / c.life
		var wide := c.wide * (1 - 0.45 * k)
		c.node.scale = Vector3(wide, c.high, wide) * S
		c.look.set_shader_parameter("age", k)
	for i in range(_stars.size() - 1, -1, -1):
		var s := _stars[i]
		s.age += dt
		var k := minf(1, s.age / s.life)
		var p := s.from.lerp(s.to, k * k)
		var back := (s.from - s.to).normalized()
		flash(p, Color("ffb04a"), s.size * 2.6, 0.07)
		for j in 3:
			var q := p + back * j * 0.12
			_fx.spark(q, Fx.PUFF, [Color("fff0b0"), Color("ffa030"), Color("e8431e")][j], s.size * (0.9 - j * 0.2), 0.3 + j * 0.1, back * 1.5 + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), -0.6)
		if k >= 1:
			_stars.remove_at(i)
	for n in _numbers:
		if n.age > 1:
			continue
		n.age += dt * 1.25
		n.node.visible = n.age < 1
		var pop := 1 + 0.9 * exp(-n.age * 16)
		n.node.scale = Vector3.ONE * n.big * pop
		n.node.position = (n.at + Vector3(n.way * n.age, 0.75 * n.age - 0.5 * n.age * n.age, 0)) * S
		n.node.modulate.a = 1 - smoothstep(0.65, 1, n.age)
		n.node.outline_modulate.a = n.node.modulate.a
