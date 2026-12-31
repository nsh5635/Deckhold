class_name Token
extends Fighter
## A card without a body of its own yet: its painted figure cut out of card (units/<card>/stand.webp), or else a small
## standing card with its mark.

const STAND := preload("res://shaders/stand.gdshader")
const HIGH := 0.6 ## where flyers hang
const TALL: Dictionary[String, float] = {"falcon": 0.8, "owl": 0.8, "raven": 0.62, "vulture": 0.95, "sprite": 0.6, "glider": 0.95, "wisp": 1.0,
	"balloon": 1.6, "boar_rider": 1.25, "pegasus": 1.4, "winged_stag": 1.3, "moss_bear": 1.25, "moth_rider": 1.15, "gargoyle": 1.2, "drummer": 1.15,
	"wind_elemental": 1.35, "guardian_angel": 1.2, "ornithopter": 1.1, "tinkerer": 1.05, "wasp_rider": 1.1, "reaper": 1.2}
const STIFF: Array[String] = ["balloon", "glider", "night_witch", "rocket_goblin"] ## fly without wings

var _body := Node3D.new()
var _face: ShaderMaterial
var _base: ShaderMaterial
var _tall: float
var _hop: float
var _step: float
var _high: float
var _wings: bool


func _init(view: FightView, card_id: String) -> void:
	stage = view
	card = card_id
	var c := stage.rules.cards[card]
	tint = Shapes.TRIBE_LIGHT[c.tribe]
	var figure := "res://units/%s/stand.webp" % card
	if ResourceLoader.exists(figure):
		_cut_out(load(figure), c)
	else:
		_plain_card(c)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.17 + c.r * 0.004
	disc.bottom_radius = disc.top_radius + 0.02
	disc.height = 0.06 if _face.shader != STAND else 0.02
	disc.radial_segments = 24
	disc.rings = 0
	_base = Shapes.painted(null)
	Shapes.node(disc, _base, self).position.y = disc.height / 2
	add_child(_body)


func _plain_card(c: CardDef) -> void:
	_tall = 0.42 + c.r * 0.016
	size = _tall + 0.12
	var plate := Shapes.plate(_tall * 0.72, _tall, 0.05)
	_face = Shapes.painted(stage.faces.token(card))
	var front := Shapes.node(plate, _face, _body, false)
	var back := Shapes.node(plate, Shapes.painted(null, Shapes.TRIBE_DARK[c.tribe]), _body)
	back.rotation.y = PI
	front.position.y = _tall / 2 + 0.05
	back.position = Vector3(0, _tall / 2 + 0.05, -0.012)


func _cut_out(picture: Texture2D, c: CardDef) -> void:
	_high = HIGH if c.fly else 0.0
	_wings = c.fly and card not in STIFF
	_tall = TALL.get(card, 1.05)
	size = _tall
	var quad := QuadMesh.new()
	quad.size = Vector2(_tall * picture.get_width() / picture.get_height(), _tall)
	quad.subdivide_width = 12
	_face = ShaderMaterial.new()
	_face.shader = STAND
	_face.set_shader_parameter("picture", picture)
	Shapes.node(quad, _face, _body, false).position.y = _tall / 2 + 0.03


func begin(body: Body, where: Vector3) -> void:
	super(body, where)
	lift = _high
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
			if not _high:
				up += absf(sin(_step)) * 0.07
			rock = sin(_step) * (0.03 if _high else 0.09)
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
	_go_in(dt)
	if _high: # he hangs on the wind while he lives
		lift = _high * (1 - minf(1, dead / 0.4) ** 2) + (0.0 if dead else sin(age * 1.7 + _step) * 0.05)
		lift *= 1 - 0.9 * pulled
		if _wings:
			_face.set_shader_parameter("beat", 0.5 + 0.5 * sin(age * 9) if not dead else 0.3)
	_body.position.y = lift
	var far := -0.05 if u and u.c.ranged else 0.16
	var p := spot + off + Vector3(sin(want), 0, cos(want)) * thrust * far
	spot.y = lerpf(spot.y, stage.field.height(p.x, p.z), 1 - exp(-12 * dt))
	var rise := clampf((age - 0.5) / 0.35, 0, 1)
	position = Vector3(p.x, spot.y + up, p.z)
	scale = Vector3.ONE * (0.001 if age < 0.5 and u else 0.4 + 0.6 * ease_(rise) + sin(rise * PI) * 0.12) * maxf(0.001, 1 - swallowed)
	var eye := stage.eye() / Shapes.S
	rotation.y = atan2(eye.x - p.x, eye.z - p.z)
	var bend := lean.rotated(rotation.y) # as he sees it
	_body.rotation.x = bend.y - 0.22 + thrust * 0.3 - (ease_(dead / 0.4) * 1.35 if dead else 0.9 if u and u.down > 0 else 0.0)
	_body.rotation.z = rock - bend.x
	var hidden := u != null and stage.game.has(u, "cloak")
	_face.set_shader_parameter("glow", Color.WHITE * (shine * 0.8) + Color(stain, 1) * (stain.a * 0.7))
	_face.set_shader_parameter("gain", Vector3.ONE * (0.5 if hidden else 1.12 if _face.shader == STAND else 1.3))
