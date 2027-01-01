class_name LandsView
extends Node3D
## The lands as they lie: any kind on any place, bridges and lanes between them, whose they are, and the two decks.

const SWAY := {"wheat": Vector4(0.055, -0.55, -0.62, 0.34), "forest": Vector4(0.03, 0.72, -0.62, 0.3), "swamp": Vector4(0.018, 9, 9, 0.1)}
const GLOOM := {"graveyard": Vector3(0.82, 0.86, 0.9), "storm": Vector3(0.86, 0.9, 0.96), "crystal": Vector3(0.9, 0.88, 0.96), "swamp": Vector3(0.84, 0.84, 0.92), "thorn": Vector3(0.8, 0.84, 0.82), "dragon": Vector3(0.86, 0.76, 0.76)} ## lands without sun
const CROWD := 5 ## with so many units on a land its words give way
const BEHIND := {1: [3, 4], 2: [3, 5], 3: [4, 5]} ## which lands lie behind a land
const SAILS := Vector3(-0.55, 0.8, -0.49) ## the mill of the wheat land, from its middle
const CASTLES := {"human": "stone", "elf": "crag", "goblin": "crag", "dark": "spell"} ## who lives in which; mixed decks: the crag
const CASTLE_Z := [3.0, -2.95]
const SIGN := 0.63 ## the name lies on the near edge of a land, so that the bridges stay free
const HEM := Vector2(2.0, 1.44)
const PILE := Vector3(0.62, 0.62, 0.1) ## the cards that wait over the middle land
const INK := Color("eadcb8")
const LIT := Color("d8ffef")

class Bed: ## one of the five places
	var kind := "?"
	var middle: Vector3
	var flag_off: Vector3
	var land: Node3D
	var sails: Node3D
	var life: LandLife
	var drop: float = 9 ## seconds since it was laid
	var lot: MeshInstance3D ## the empty place
	var lot_words: Label3D
	var sign_: MeshInstance3D
	var body: MeshInstance3D
	var bow: float ## how far its tall things have sunk, 0 to 1
	var full: float ## how crowded it is, 0 to 1
	var sign_words: Label3D
	var hem: MeshInstance3D
	var curtain: MeshInstance3D ## light all round it
	var alarm: Label3D ## how long until it changes hands
	var alarm_ring: MeshInstance3D
	var flag: Node3D
	var cloth: MeshInstance3D
	var up: float = 1
	var glow: float
	var written: String

	## base: 0 seen from our side, or a quarter from the side; a land is less deep than wide
	func face(base: float) -> void:
		var round_ := Basis(Vector3.UP, base)
		lot_words.rotation.y = base
		lot_words.scale = Vector3.ONE * (0.72 if base else 1.0)
		sign_.rotation.y = base
		sign_.scale = Vector3.ONE * (0.72 if base else 1.0)
		sign_.position = middle + (Vector3(0.9, 0.1, 0) if base else Vector3(0, 0.1, SIGN))
		flag.rotation.y = base
		flag.position = middle + (round_ * Vector3(flag_off.x * 0.7, flag_off.y, flag_off.z * 1.4) if base else flag_off)

var field: Field
var rules: Rules
var signs_on := true
var warns := false ## a person plays: tells them what happens to their lands
var _shapes: Dictionary[String, Mesh] = {}
var _looks: Dictionary[String, ShaderMaterial] = {}
const STONE := preload("res://art/real/stone.webp") ## a photo of rock, laid over every model of stone
const STONY := {"crystal": 0.15, "ice": 0.1, "lava": 0.3, "forest": 0.3, "worldtree": 0.3, "wheat": 0.3, "thorn": 0.3, "swamp": 0.4}
## Where the ground of a land lies in the picture of its model, in points of 2048; a photo is laid over it there
const LOTS: Dictionary[String, Vector4] = {"canyon": Vector4(4, 400, 588, 1186), "crystal": Vector4(639, 348, 1233, 1176), "desert": Vector4(8, 496, 561, 1249), "dragon": Vector4(5, 602, 514, 1290), "forest": Vector4(321, 1212, 613, 1605), "fort": Vector4(597, 464, 1157, 1218), "graveyard": Vector4(8, 467, 565, 1237), "ice": Vector4(5, 626, 508, 1303), "lava": Vector4(8, 221, 655, 1110), "storm": Vector4(8, 401, 586, 1188), "swamp": Vector4(560, 563, 1085, 1270), "thorn": Vector4(5, 764, 427, 1375), "wheat": Vector4(581, 507, 1126, 1240), "wind": Vector4(619, 383, 1201, 1178), "worldtree": Vector4(373, 1036, 694, 1513)}

var _curtain := _wall(HEM.x / 2 - 0.03, HEM.y / 2 - 0.03)
var _beds: Array[Bed] = []
var _ground: Node3D ## holds what belongs to this map
var _map := {}
var _faced := 0.0 ## the side it is seen from, see CameraRig.base
var _decks: Array[MeshInstance3D] = [null, null]
var _castles: Array[String] = ["", ""]
var _of: Array[String] = ["", ""] ## whose castle stands there
var aimed := -1 ## the land that a held card would go to now
var _backs: ShaderMaterial
var _pile := Node3D.new()
var _pile_words := Shapes.words(64, 0.0032, _pile)
var _roads: Dictionary[int, Node3D] = {}


func _init(f: Field, r: Rules) -> void:
	field = f
	rules = r
	spread()
	_make_pile()


## The places of the map that is played now
func spread() -> void:
	if _map == rules.map:
		return
	_map = rules.map
	field.near = _map["drawn"]
	if _ground:
		_ground.queue_free()
	_ground = Node3D.new()
	add_child(_ground)
	_roads.clear()
	_faced = 0
	_beds = [null]
	for n in range(1, 6):
		_beds.append(_make_bed(n) if rules.lies(n) else null)
	for team in 2:
		if _decks[team]:
			_decks[team].position = castle_at(team)


func castle_at(team: int) -> Vector3:
	var p: Array = field.near[rules.home(team)]
	return Vector3((p[0] - 220) / 100.0, 0, CASTLE_Z[team] + (p[1] - Field.CASTLE_Y[team]) / 100.0)


## On which side of a land its flag stands, seen from its middle; the sign of what it does is on the other one
static func flag_side(r: Rules, n: int) -> int:
	return (-1 if n % 2 else 1) * (-1 if r.map["turned"].has(float(n)) else 1)


func _piece(id: String, parent: Node3D) -> MeshInstance3D:
	return Shapes.node(_shapes[id], _looks[id], parent)


func _make_bed(n: int) -> Bed:
	var b := Bed.new()
	var at := Vector3((field.near[n][0] - 220) / 100.0, 0, (field.near[n][1] - 325) / 100.0)
	b.middle = at
	b.lot = Shapes.sheet(Vector2(1.92, 1.36), 0.1, 0.018, _ground)
	b.lot.position = at + Vector3(0, 0.012, 0)
	var look: ShaderMaterial = b.lot.material_override
	look.set_shader_parameter("dash", 0.09)
	b.lot_words = Shapes.words(46, 0.003, b.lot)
	b.lot_words.position.y = 0.002
	b.sign_ = Shapes.sheet(Vector2(1.92, 0.19), 0.095, 0, _ground)
	b.sign_.position = at + Vector3(0, 0.1, SIGN)
	(b.sign_.material_override as ShaderMaterial).set_shader_parameter("edge", Color.TRANSPARENT)
	b.sign_words = Shapes.words(42, 0.003, b.sign_)
	b.sign_words.position.y = 0.003
	b.sign_words.modulate = Color("fffaf0")
	b.sign_words.render_priority = 2
	(b.sign_.material_override as ShaderMaterial).set_shader_parameter("nearer", 0.3)
	b.sign_words.no_depth_test = true
	b.hem = Shapes.sheet(HEM, 0.09, 0, _ground)
	(b.hem.material_override as ShaderMaterial).shader = preload("res://shaders/hem.gdshader")
	b.hem.position = at + Vector3(0, 0.032, 0)
	var light := ShaderMaterial.new()
	light.shader = preload("res://shaders/curtain.gdshader")
	light.render_priority = 1
	b.curtain = Shapes.node(_curtain, light, _ground, false)
	b.curtain.position = at + Vector3(0, 0.03, 0)
	b.alarm_ring = Shapes.sheet(HEM + Vector2(0.24, 0.24), 0.2, 0.09, _ground)
	b.alarm_ring.position = at + Vector3(0, 0.04, 0)
	b.alarm = Label3D.new()
	b.alarm.font = Shapes.TEXT
	b.alarm.font_size = 96
	b.alarm.pixel_size = 0.0034
	b.alarm.outline_size = 30
	b.alarm.line_spacing = -26
	b.alarm.shaded = false
	b.alarm.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b.alarm.no_depth_test = true
	b.alarm.render_priority = 20
	b.alarm.outline_render_priority = 19
	b.alarm.position = at + Vector3(0, 0.62, 0)
	_ground.add_child(b.alarm)
	b.flag = Node3D.new()
	b.flag.position = at + Vector3(0.86 * flag_side(rules, n), 0.04, 0.58 if n == 3 else 0.6 if n < 3 else -0.58)
	b.flag_off = b.flag.position - at
	b.flag.scale = Vector3.ONE * 1.35
	_ground.add_child(b.flag)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.011
	pole.bottom_radius = 0.014
	pole.height = 0.72
	pole.radial_segments = 7
	Shapes.node(pole, Shapes.painted(null, Color("8d6547")), b.flag).position.y = 0.36
	var knob := SphereMesh.new()
	knob.radius = 0.034
	knob.height = 0.068
	knob.radial_segments = 9
	knob.rings = 5
	Shapes.node(knob, Shapes.painted(null, Color("f0c95c")), b.flag).position.y = 0.74
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(0.4, 0.25)
	cloth.center_offset = Vector3(0.2, 0, 0)
	cloth.subdivide_width = 9
	cloth.subdivide_depth = 1
	var wave := ShaderMaterial.new()
	wave.shader = preload("res://shaders/flag.gdshader")
	b.cloth = Shapes.node(cloth, wave, b.flag)
	return b


## Puts up the castles of this match; only these two are in memory
func build(tribes: Array[String]) -> void:
	for team in 2:
		if _decks[team]:
			_decks[team].visible = true
		_of[team] = tribes[team] if tribes[team] in CASTLES else "human"
		var id := "%s_%s" % [_of[team], "rust" if team else "jade"]
		if not ResourceLoader.exists("res://art/castle/%s.glb" % id): # it has no castle of its own yet
			id = "%s_%s" % [CASTLES.get(tribes[team], "crag"), "rust" if team else "jade"]
		if _castles[team] == id:
			ruin(team, 0)
			continue
		_castles[team] = id
		if _decks[team]:
			_decks[team].queue_free()
		var model := (load("res://art/castle/%s.glb" % id) as PackedScene).instantiate()
		var look := Shapes.painted(load("res://art/castle/%s.jpg" % id))
		look.set_shader_parameter("thins", true)
		look.set_shader_parameter("gritty", 1.0)
		look.set_shader_parameter("detail", STONE)
		look.set_shader_parameter("stony", 0.6)
		look.set_shader_parameter("moss", 1.0 if id.begins_with("human") else 0.0)
		_decks[team] = Shapes.node((model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, look, self)
		_decks[team].position = castle_at(team)
		_decks[team].rotation.y = -0.04 if team else 0.03
		model.free()


## A castle breaks: k from 0, whole, to 1, sunk into its own dust
func ruin(team: int, k: float) -> void:
	var d := _decks[team]
	if not d:
		return
	var q := k * k
	d.position = castle_at(team) + Vector3(randf_range(-1, 1) * 0.02 * sin(k * PI), -0.42 * q, 0)
	d.rotation = Vector3(0.10 * q, -0.04 if team else 0.03, (0.20 if team else -0.20) * q)
	(d.material_override as ShaderMaterial).set_shader_parameter("gain", Vector3.ONE.lerp(Vector3(0.55, 0.45, 0.45), q))


## Four upright sides, one unit high, open above
static func _wall(w: float, d: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector2] = [Vector2(-w, d), Vector2(w, d), Vector2(w, -d), Vector2(-w, -d)]
	for i in 4:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var p := rim[i].lerp(rim[(i + 1) % 4], c.x)
			st.set_uv(Vector2((i + c.x) / 4, 1 - c.y))
			st.add_vertex(Vector3(p.x, c.y, p.y))
	return st.commit()


## Is somebody about to take this land from the player? 0 no, 1 a foe is coming and nobody guards it, 2 it is being taken
static func danger(g: MatchSim, n: int) -> int:
	var l := g.lands[n]
	if not l.kind or l.owner != 0:
		return 0
	if l.by == 1:
		return 2
	var guarded := false
	var foe := false
	for u in g.units:
		if u.hp > 0 and u.team == 0 and u.at == n and u.to < 0:
			guarded = true
		elif u.hp > 0 and u.team == 1 and (u.to == n or u.at == n):
			foe = true
	return 1 if foe and not guarded else 0


func castle_of(team: int) -> String:
	return _of[team]


func deck_top(team: int) -> Vector3:
	return castle_at(team) + Vector3(0, 1.0, 0)


## After a land was laid, or for a new match. `fresh`: nothing falls down
func arrange(lands: Array[Land], fresh: bool = false) -> void:
	for n in range(1, 6):
		var b := _beds[n]
		if not b or b.kind == lands[n].kind:
			continue
		b.kind = lands[n].kind
		b.written = ""
		if b.land:
			b.land.queue_free()
		b.land = null
		b.sails = null
		if not b.kind:
			continue
		b.land = Node3D.new()
		_ground.add_child(b.land)
		b.land.position = b.lot.position * Vector3(1, 0, 1)
		b.body = _model(b.kind, b.land, "land")
		b.body.material_override = b.body.material_override.duplicate() # the same land may lie twice
		b.bow = 0
		if b.kind == "wheat":
			b.sails = _model("sails", b.land, "land")
			b.sails.position = SAILS
		b.life = LandLife.new(b.kind)
		b.land.add_child(b.life)
		b.drop = 9.0 if fresh else 0.0
		b.up = 1
	var roads: Array[Vector3] = []
	for i in rules.edges.size():
		var row: Array = rules.edges[i]
		var a := int(row[0])
		var c := int(row[1])
		var there := _there(lands, a) and _there(lands, c)
		if there and not _roads.has(i):
			_roads[i] = _road(a, c, row[2] if row.size() > 2 else 0.0)
		if _roads.has(i):
			_roads[i].visible = there
		if there:
			roads.append(Vector3(a, c, row[2] if row.size() > 2 else 0.0))
	field.arrange(lands, roads)


static func _there(lands: Array[Land], n: int) -> bool:
	return n == Rules.OWN_DECK or n == Rules.FOE_DECK or lands[n].kind != ""


## What joins two places: a stone bridge between lands, a drawbridge or a lane from a castle, the long lane outside
func _road(a: int, b: int, via: float) -> Node3D:
	var from: Array = field.near[a]
	var to: Array = field.near[b]
	var long := via > 0
	var castle := a == Rules.OWN_DECK or b == Rules.FOE_DECK
	var far := castle and absf(from[0] - to[0]) > 100
	if castle and field.beside(a, b):
		var none := Node3D.new() # they touch
		_ground.add_child(none)
		return none
	var id := "path" if long else "lane" if far else "gangway" if castle else "bridge"
	var n := _model(id, _ground)
	if long:
		n.position = Vector3((via - 220) / 100, 0, ((from[1] + to[1]) / 2.0 - 325) / 100)
		n.rotation.y = PI if via > 220 else 0.0
	elif far:
		var l := Field.lane(a, b)
		n.position = Vector3((l[0].x + l[1].x) / 2 - 220, 0, (l[0].y + l[1].y) / 2 - 325) / 100
		n.rotation.y = atan2(l[1].x - l[0].x, l[1].y - l[0].y)
	else:
		var e := field.ends(a, b)
		n.position = Vector3(e.x - 220, 0, (e.y + e.z) / 2 - 325) / 100
	return n


func _model(id: String, parent: Node3D, folder: String = "road") -> MeshInstance3D:
	if not _shapes.has(id):
		var model := (load("res://art/%s/%s.glb" % [folder, id]) as PackedScene).instantiate()
		_shapes[id] = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		model.free()
		_looks[id] = Shapes.painted(load("res://art/%s/%s.jpg" % [folder, id]))
		_looks[id].set_shader_parameter("thins", folder == "land")
		_looks[id].set_shader_parameter("still", SWAY.get(id, Vector4.ZERO))
		_looks[id].set_shader_parameter("gritty", 1.0)
		_looks[id].set_shader_parameter("detail", STONE)
		_looks[id].set_shader_parameter("stony", STONY.get(id, 0.8))
		_looks[id].set_shader_parameter("gloss", 1.0 if id in ["crystal", "ice"] else 0.0)
		_looks[id].set_shader_parameter("lava", 1.0 if id == "lava" else 0.0)
		if LOTS.has(id) and ResourceLoader.exists("res://art/real/%s.webp" % id):
			_looks[id].set_shader_parameter("ground", load("res://art/real/%s.webp" % id))
			_looks[id].set_shader_parameter("lot", LOTS[id] / 2048.0)
		if GLOOM.has(id):
			_looks[id].set_shader_parameter("gain", GLOOM[id])
	return _piece(id, parent)


func breathe(now: float, fx: Fx) -> void:
	for n in range(1, 6):
		if _beds[n] and _beds[n].land:
			_beds[n].life.run(now, _beds[n].land.position / Shapes.S, fx)


## The backs of the cards of the pile
func wear(back: Texture2D) -> void:
	_backs.set_shader_parameter("picture", back)


## Three card backs that hover over the middle: its owner draws from them
func _make_pile() -> void:
	add_child(_pile)
	_pile.position = PILE
	var shape := Shapes.plate(0.3, 0.42, 0.03)
	var look := ShaderMaterial.new()
	look.shader = Fx.MARK
	_backs = look
	wear(preload("res://art/card_back.png"))
	look.render_priority = 6
	for i in 3:
		var c := Shapes.node(shape, look, _pile, false)
		c.position = Vector3((i - 1) * 0.07, 0, (i - 1) * 0.012)
		c.rotation.z = (1 - i) * 0.16
	_pile_words.rotation = Vector3.ZERO
	_pile_words.position = Vector3(0, -0.3, 0.05)
	_pile_words.outline_size = 18
	_pile_words.outline_modulate = Color("1a0f20")
	_pile_words.no_depth_test = true
	_pile_words.render_priority = 12
	_pile_words.outline_render_priority = 11


func _run_pile(now: float, g: MatchSim, polar: float, turn: float) -> void:
	var l := g.lands[3]
	_pile.visible = l.kind != "" and l.owner >= 0 and g.rules.middle_draw > 0 and signs_on
	if not _pile.visible:
		return
	_pile.position = PILE + Vector3(0, 0.04 * sin(now * 2), 0)
	_pile.basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, polar - PI / 2) * Basis(Vector3.UP, 0.25 * sin(now * 1.3))
	var left := ceili(maxi(0, g.draw_at - g.tick) / float(Rules.TPS))
	_pile_words.text = str(left) if left else "뽑기"
	_pile_words.modulate = Color("9dffd6") if l.owner == 0 else Color("ffb090")


## Everything that is written or waves on the table faces the side from which it is seen
func _face(base: float) -> void:
	if base == _faced:
		return
	_faced = base
	for n in range(1, 6):
		if _beds[n]:
			_beds[n].face(base)


func captured(n: int) -> void:
	_beds[n].glow = 1
	_beds[n].up = 0


## lit: whether a held card may go on that place. polar, turn: the camera
func run(dt: float, now: float, g: MatchSim, lit: Callable, polar: float, turn: float, base: float = 0) -> void:
	_face(base)
	for n in range(1, 6):
		var b := _beds[n]
		if not b:
			continue
		var l := g.lands[n]
		var may: bool = lit.call(n)
		b.drop += dt
		if b.land:
			var k := clampf(b.drop / 0.34, 0, 1)
			b.land.position.y = (1 - k * k) * 1.1
			b.land.rotation.x = (1 - k) * 0.5
		if b.land: # it makes itself small while somebody fights behind it
			var hides: bool = BEHIND.has(n) and g.units.any(func(u: Body) -> bool: return u.hp > 0 and u.at in BEHIND[n])
			b.bow = clampf(b.bow + (dt if hides else -dt * 0.5) * 2, 0, 1)
			var k := smoothstep(0, 1, b.bow)
			(b.body.material_override as ShaderMaterial).set_shader_parameter("bow", k)
			if b.sails:
				b.sails.rotate_z(-dt * 0.9)
				b.sails.scale = Vector3.ONE * lerpf(1, 0.55, k)
				b.sails.position.y = lerpf(SAILS.y, 0.12 + (SAILS.y - 0.12) * 0.46, k)
		b.lot.visible = not l.kind
		if signs_on: # who fights there is more important than what is written there; its small sign (ui/land_marks.gd) stays
			var full := g.units.filter(func(u: Body) -> bool: return u.at == n and u.hp > 0).size() >= CROWD
			b.full = clampf(b.full + (dt if full else -dt) * 3, 0, 1)
		b.sign_.visible = l.kind and signs_on and b.full < 0.9
		b.hem.visible = l.kind != ""
		b.flag.visible = l.kind != ""
		b.curtain.visible = l.kind != "" and (l.owner >= 0 or l.by >= 0)
		_write(b, l, g, may)
		if not l.kind:
			b.alarm.visible = false
			b.alarm_ring.visible = false
			(b.lot.material_override as ShaderMaterial).set_shader_parameter("edge",
				Color(Color("ffe27a") if n == aimed else LIT if may else INK, 1.0 if n == aimed else 0.7 + 0.3 * sin(now * 5) if may else 0.5))
			(b.lot.material_override as ShaderMaterial).set_shader_parameter("fill", Color(Color("ffe27a"), 0.4) if n == aimed else Color(LIT, 0.22) if may else Color(0.05, 0.02, 0.09, 0.5))
			continue
		b.sign_.rotation.x = polar * 0.85 * maxf(0, cos(turn - base))
		b.sign_.position.y = 0.1 + sin(b.sign_.rotation.x) * 0.1
		var part := 0.0 if l.by < 0 else l.hold / float(g.capture_time(l))
		b.up += (1 - part - b.up) * minf(1, dt * 6)
		b.cloth.position.y = 0.2 + 0.42 * b.up
		b.glow *= exp(-1.4 * dt)
		var c := Color("f4e6c2") if l.owner < 0 else Shapes.TEAM[l.owner]
		var by := c if l.by < 0 else Shapes.TEAM[l.by]
		b.cloth.set_instance_shader_parameter("tint", c)
		var shine := (2.6 if n == aimed else 0.6 + 0.6 * absf(sin(now * 4)) if may else 0.0) + b.glow
		var hem: ShaderMaterial = b.hem.material_override
		hem.set_shader_parameter("band", Color(c, 0.75 if l.owner < 0 else 1.0))
		hem.set_shader_parameter("shine", shine)
		hem.set_shader_parameter("run", 0.0 if l.owner < 0 else 1.0)
		hem.set_shader_parameter("taker", Color(by, 0.0 if l.by < 0 else 1.0))
		hem.set_shader_parameter("taken", part)
		var light: ShaderMaterial = b.curtain.material_override
		light.set_shader_parameter("tint", by if part > 0 and sin(now * 12) > -0.3 else c)
		light.set_shader_parameter("strength", minf(1.9, 0.6 + b.glow * 1.3 + part * 0.8) * (1.0 - 0.5 * b.full if signs_on else 0.35))
		b.curtain.scale.y = 0.2 + b.glow * 1.5 + part * 0.5 + (1.1 if n == aimed else 0.3 if may else 0.0)
		_warn(b, now, danger(g, n) if warns else 0)
	_run_pile(now, g, polar, turn)


## A land that is about to change hands; how long that still takes: ui/land_marks.gd
func _warn(b: Bed, now: float, level: int) -> void:
	b.alarm.visible = level == 1
	b.alarm_ring.visible = level > 0
	if not level:
		return
	b.alarm.text = "!"
	b.alarm.modulate = Color.WHITE
	b.alarm.outline_modulate = Color("d8402a")
	var beat := absf(sin(now * (7 if level == 2 else 4)))
	b.alarm.scale = Vector3.ONE * (1.25 + 0.15 * beat)
	(b.alarm_ring.material_override as ShaderMaterial).set_shader_parameter("edge", Color(Color("ff5a3c"), 0.35 + 0.65 * beat))


func _write(b: Bed, l: Land, g: MatchSim, lit: bool) -> void:
	var open := g.may_take(0, l.n)
	var key := "%s %s %d %s %s %d" % [Words.now, l.kind, l.owner, lit, open, 0 if open else g.held(0)]
	if key == b.written:
		return
	b.written = key
	if not l.kind:
		var closed := l.n == 3 and not open
		b.lot_words.text = "상대 빈 자리" if l.n > 3 else Words.of("아직 못 까는 가운데\n우리 땅 %d장부터 (지금 %d장)") % [g.rules.middle_needs, g.held(0)] if closed else "먼저 깔면\n우리 땅" if l.n == 3 else "땅을 깔 자리"
		b.lot_words.modulate = Color("e6fff4") if lit else INK
		return
	var d: Dictionary = g.rules.lands[l.kind]
	var text := Words.of(d["name"]) + "  "
	if l.owner < 0:
		text += Words.of("먼저 카드를 놓으면 차지하고 카드 뽑기" if l.n == 3 and g.rules.middle_draw else "먼저 카드를 놓으면 차지") if open else Words.of("우리 땅 %d장부터 차지") % g.rules.middle_needs
	else:
		text += Words.of(d["theirs"] if l.owner == 1 else d["ours"])
		if l.n == 3 and g.rules.middle_draw:
			text = Words.of("%s  %s %d초마다 카드 뽑기") % [Words.of(d["name"]), Words.of("상대가" if l.owner else "우리가"), g.rules.middle_draw / Rules.TPS]
	b.sign_words.text = text
	var wide := Shapes.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x * 0.003
	b.sign_words.scale = Vector3.ONE * minf(1, 1.82 / wide)
	(b.sign_.material_override as ShaderMaterial).set_shader_parameter("fill", Color(Style.COAL, 0.82))
	b.sign_words.modulate = Color.WHITE if l.owner < 0 else Style.TEAM[l.owner].lightened(0.5)
	(b.sign_.mesh as PlaneMesh).size.x = minf(1.92, wide * b.sign_words.scale.x + 0.16)
	(b.sign_.material_override as ShaderMaterial).set_shader_parameter("size", (b.sign_.mesh as PlaneMesh).size)
