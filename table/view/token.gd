class_name Token
extends Fighter
## A card without a body of its own yet: a small standing card with its mark.

var _body := Node3D.new()
var _face: ShaderMaterial
var _base: ShaderMaterial
var _tall: float
var _hop: float
var _step: float


func _init(view: FightView, card_id: String) -> void:
	stage = view
	card = card_id
	var c := stage.rules.cards[card]
	_tall = 0.42 + c.r * 0.016
	size = _tall + 0.12
	tint = Shapes.TRIBE_LIGHT[c.tribe]
	var plate := Shapes.plate(_tall * 0.72, _tall, 0.05)
	_face = Shapes.painted(stage.faces.token(card))
	var front := Shapes.node(plate, _face, _body, false)
	var back := Shapes.node(plate, Shapes.painted(null, Shapes.TRIBE_DARK[c.tribe]), _body)
	back.rotation.y = PI
	front.position.y = _tall / 2 + 0.05
	back.position = Vector3(0, _tall / 2 + 0.05, -0.012)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.17 + c.r * 0.004
	disc.bottom_radius = disc.top_radius + 0.02
	disc.height = 0.06
	disc.radial_segments = 24
	disc.rings = 0
	_base = Shapes.painted(null)
	Shapes.node(disc, _base, self).position.y = 0.03
	add_child(_body)


func begin(body: Body, where: Vector3) -> void:
	super(body, where)
	_base.set_shader_parameter("tint", Shapes.TEAM[team])
	_body.rotation = Vector3.ZERO
	_hop = 0
	_step = randf() * 6


func greet(foe: Fighter) -> void:
	super(foe)
	_hop = 1


func act(dt: float, f: float) -> void:
	age += dt
	_hop = maxf(0, _hop - dt * 1.6)
	var rock := 0.0
	var thrust := 0.0
	var up := absf(sin(_hop * TAU)) * 0.12 + up_in_air()
	if u:
		var speed := follow(dt, f).length()
		if speed > 0.08:
			_step += dt * 9
			up += absf(sin(_step)) * 0.07
			rock = sin(_step) * 0.09
		if u.target:
			var goal := stage.field.at(u.target.x, u.target.y)
			want = atan2(goal.x - spot.x, goal.z - spot.z)
		if u.atk and not u.stun:
			for h in u.atk.hits:
				var q := (u.t + f - h.tick) / 20
				if q > -0.25 and q < 0.2:
					thrust = maxf(thrust, 1 + q * 4 if q < 0 else 1 - q * 5)
		meet()
		shimmer(dt)
	else:
		dead += dt
		if dead > 0.75:
			vanish(8, 0.2)
			return
	settle(dt)
	var far := -0.05 if u and u.c.ranged else 0.16
	var p := spot + off + Vector3(sin(want), 0, cos(want)) * thrust * far
	spot.y = lerpf(spot.y, stage.field.height(p.x, p.z), 1 - exp(-12 * dt))
	var rise := clampf((age - 0.5) / 0.35, 0, 1)
	position = Vector3(p.x, spot.y + up, p.z)
	scale = Vector3.ONE * (0.001 if age < 0.5 and u else 0.4 + 0.6 * ease_(rise) + sin(rise * PI) * 0.12)
	var eye := stage.eye() / Shapes.S
	rotation.y = atan2(eye.x - p.x, eye.z - p.z)
	var bend := lean.rotated(rotation.y) # as he sees it
	_body.rotation.x = bend.y - 0.22 + thrust * 0.3 - (ease_(dead / 0.4) * 1.35 if dead else 0.9 if u and u.down > 0 else 0.0)
	_body.rotation.z = rock - bend.x
	var hidden := u != null and stage.game.has(u, "cloak")
	_face.set_shader_parameter("glow", Color.WHITE * (shine * 0.8) + Color(stain, 1) * (stain.a * 0.7))
	_face.set_shader_parameter("gain", Vector3.ONE * (0.5 if hidden else 1.3))
