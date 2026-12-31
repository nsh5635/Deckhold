class_name Casket
extends Node3D
## The casket in which the soul of a lich waits: dark wood, gold bands, green light out of the gap under the lid.

const LIGHT := Color("5ff2d0")
const PARTS := [ # middle, size, what of: 0 wood, 1 gold, 2 light
	[Vector3(0, 0.13, 0), Vector3(0.46, 0.22, 0.3), 0], [Vector3(0, 0.255, 0), Vector3(0.44, 0.035, 0.28), 2],
	[Vector3(0, 0.325, 0), Vector3(0.5, 0.1, 0.34), 0], [Vector3(0, 0.395, 0), Vector3(0.36, 0.05, 0.22), 0],
	[Vector3(-0.17, 0.2, 0), Vector3(0.05, 0.4, 0.352), 1], [Vector3(0.17, 0.2, 0), Vector3(0.05, 0.4, 0.352), 1],
	[Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.34), 1], [Vector3(0, 0.29, 0.172), Vector3(0.09, 0.12, 0.02), 1],
	[Vector3(0, 0.29, 0.185), Vector3(0.04, 0.05, 0.02), 2], [Vector3(0, 0.43, 0), Vector3(0.07, 0.07, 0.07), 2]]

var _glow: StandardMaterial3D
var _age: float
var _next: float


func _init() -> void:
	var looks: Array[StandardMaterial3D] = []
	for c: Color in [Color("3a2b3f"), Color("d9a441"), LIGHT]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.45
		looks.append(m)
	looks[1].emission_enabled = true # gold that is not lost in the dark
	looks[1].emission = Color("5a3a10")
	_glow = looks[2]
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for p: Array in PARTS:
		var box := BoxMesh.new()
		box.size = p[1]
		Shapes.node(box, looks[p[2]], self, p[2] == 0).position = p[0]
	visible = false


func open() -> void:
	_age = 0
	_next = 0
	visible = true


## It grows out of the ground, trembles more and more, and souls rise from it
func run(dt: float, at: Vector3, size: float, face: float, fx: Fx, left: float) -> void:
	_age += dt
	position = at
	var up := Fighter.ease_(clampf(_age / 0.3, 0, 1))
	var wild := clampf(1.6 - left, 0, 1)
	rotation = Vector3(0, face + sin(_age * 41) * 0.05 * wild, sin(_age * 37) * 0.04 * wild)
	scale = Vector3.ONE * maxf(0.01, up * (1 + 0.03 * sin(_age * 5))) * size
	_glow.albedo_color = LIGHT.lerp(Color.WHITE, 0.25 + 0.25 * sin(_age * (5 + 9 * wild)))
	_next -= dt
	if _next > 0:
		return
	_next = lerpf(0.16, 0.05, wild)
	var a := randf() * TAU
	fx.spark(at + Vector3(cos(a) * 0.2, 0.32, sin(a) * 0.14) * size, Fx.PUFF, [LIGHT, Color("2a9c8a")].pick_random(), randf_range(0.1, 0.2), 0.9, Vector3(0, randf_range(0.5, 1.0), 0), 0.1, 0.8, 0, 2, 0.8)
	if randf() < 0.4:
		fx.circle(at + Vector3(0, 0.1, 0), 0.4 * size, Fx.STAR, Color("c8fff0"), 0.08, 1.1, 2.5, 0.7, -0.1)
	fx.flair.flash(at + Vector3(0, 0.3, 0) * size, LIGHT, 1.1 + 0.6 * wild, 0.2)
