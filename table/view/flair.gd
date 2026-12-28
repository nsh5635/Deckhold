class_name Flair
extends Node3D
## The bright part of the effects: flashes of light, cuts, magic circles, pillars, falling stars, numbers.
## Places are given in body heights, like in Fx.

const GLOW := preload("res://art/glow.png")
const CIRCLE := preload("res://art/circle.png")
const SLASH := preload("res://art/slash.png")
const LIGHT := preload("res://shaders/flair.gdshader")
const S := Shapes.S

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

var _glares: Array[Glare] = []
var _columns: Array[Column] = []
var _stars: Array[Star] = []
var _numbers: Array[Number] = []
var _tube := CylinderMesh.new()
var _fx: Fx


func _init(fx: Fx) -> void:
	_fx = fx
	_tube.top_radius = 1
	_tube.bottom_radius = 0.8
	_tube.height = 1
	_tube.cap_top = false
	_tube.cap_bottom = false
	_tube.radial_segments = 24
	_tube.rings = 0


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
	g.color = color
	g.lie = lie


func flash(at: Vector3, color: Color, size: float, life: float = 0.22, grow: float = 0.0) -> void:
	if _fx.quiet: # the richer look has a light of its own
		color.a *= 0.3
	_glare(GLOW, 0.7, at, color, size, life, grow, Lie.EYE, 0, 0)


## A cut through the air; turn = which way it goes on the screen
func cut(at: Vector3, color: Color, size: float, turn: float, life: float = 0.2) -> void:
	if _fx.quiet:
		color.a *= 0.35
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
	c.look.set_shader_parameter("tint", color)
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


func number(at: Vector3, text: String, color: Color, big: float) -> void:
	var n: Number = null
	for q in _numbers:
		if q.age > 1:
			n = q
			break
	if not n:
		if _numbers.size() > 24:
			return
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
	n.at = at
	n.way = randf_range(-0.35, 0.35)
	n.big = big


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
