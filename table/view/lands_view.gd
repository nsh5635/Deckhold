class_name LandsView
extends Node3D
## The lands as they lie: any kind on any place, planks between them, whose they are, and the two decks.

const PIECES := preload("res://art/table.glb")
const SWAY := {"wheat": Vector4(0.03, -0.6, -0.38, 0.34), "forest": Vector4(0.016, 0.72, -0.4, 0.3), "swamp": Vector4(0.018, 9, 9, 0.1)}
const SAILS := Vector3(-0.565, 0.47, -0.25) ## the mill of the wheat land, from its middle
const DECK_AT: Array[Vector3] = [Vector3(-1.25, 0, 3), Vector3(1.25, 0, -2.95)]
const INK := Color("eadcb8")
const LIT := Color("d8ffef")

class Bed: ## one of the five places
	var kind := "?"
	var land: Node3D
	var sails: Node3D
	var drop: float = 9 ## seconds since it was laid
	var lot: MeshInstance3D ## the empty place
	var lot_words: Label3D
	var sign_: MeshInstance3D
	var sign_words: Label3D
	var hem: MeshInstance3D
	var flag: Node3D
	var cloth: MeshInstance3D
	var up: float = 1
	var glow: float
	var written: String

var field: Field
var rules: Rules
var signs_on := true
var _shapes: Dictionary[String, Mesh] = {}
var _looks: Dictionary[String, ShaderMaterial] = {}
var _beds: Array[Bed] = [null]
var _roads: Dictionary[int, Node3D] = {}


func _init(f: Field, r: Rules) -> void:
	field = f
	rules = r
	var model := PIECES.instantiate()
	for n: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var id := String(n.name)
		_shapes[id] = n.mesh
		var look := Shapes.painted(load("res://art/table/%s.jpg" % id))
		look.set_shader_parameter("thins", true)
		look.set_shader_parameter("still", SWAY.get(id.trim_prefix("land_"), Vector4.ZERO))
		_looks[id] = look
		if id.begins_with("deck_"):
			var deck := _piece(id, self)
			deck.transform = n.transform
	model.free()
	for n in range(1, 6):
		_beds.append(_make_bed(n))


func _piece(id: String, parent: Node3D) -> MeshInstance3D:
	return Shapes.node(_shapes[id], _looks[id], parent)


func _make_bed(n: int) -> Bed:
	var b := Bed.new()
	var at := Vector3((Field.NEAR[n][0] - 220) / 100.0, 0, (Field.NEAR[n][1] - 325) / 100.0)
	b.lot = Shapes.sheet(Vector2(1.92, 1.36), 0.1, 0.018, self)
	b.lot.position = at + Vector3(0, 0.012, 0)
	var look: ShaderMaterial = b.lot.material_override
	look.set_shader_parameter("dash", 0.09)
	b.lot_words = Shapes.words(46, 0.003, b.lot)
	b.lot_words.position.y = 0.002
	b.sign_ = Shapes.sheet(Vector2(1.92, 0.176), 0.054, 0, self)
	b.sign_.position = at + Vector3(0, 0.014 if n == 1 else 0.1, 0.82)
	(b.sign_.material_override as ShaderMaterial).set_shader_parameter("edge", Color.TRANSPARENT)
	b.sign_words = Shapes.words(42, 0.003, b.sign_)
	b.sign_words.position.y = 0.003
	b.sign_words.modulate = Color("fffaf0")
	b.sign_words.render_priority = 2
	if n == 1: # behind our castle
		(b.sign_.material_override as ShaderMaterial).set_shader_parameter("nearer", 0.3)
		b.sign_words.no_depth_test = true
	b.hem = Shapes.sheet(Vector2(1.95, 1.39), 0.09, 0.03, self)
	b.hem.position = at + Vector3(0, 0.032, 0)
	b.flag = Node3D.new()
	b.flag.position = at + Vector3(-0.86 if n % 2 else 0.86, 0.04, 0.58 if n == 3 else 0.6 if n < 3 else -0.58)
	add_child(b.flag)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.011
	pole.bottom_radius = 0.014
	pole.height = 0.5
	pole.radial_segments = 7
	Shapes.node(pole, Shapes.painted(null, Color("8d6547")), b.flag).position.y = 0.25
	var knob := SphereMesh.new()
	knob.radius = 0.022
	knob.height = 0.044
	knob.radial_segments = 9
	knob.rings = 5
	Shapes.node(knob, Shapes.painted(null, Color("f0c95c")), b.flag).position.y = 0.51
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(0.26, 0.16)
	cloth.center_offset = Vector3(0.13, 0, 0)
	cloth.subdivide_width = 9
	cloth.subdivide_depth = 1
	var wave := ShaderMaterial.new()
	wave.shader = preload("res://shaders/flag.gdshader")
	b.cloth = Shapes.node(cloth, wave, b.flag)
	return b


func deck_top(team: int) -> Vector3:
	return DECK_AT[team] + Vector3(0, 0.85, 0)


## After a land was laid, or for a new match. `fresh`: nothing falls down
func arrange(lands: Array[Land], fresh: bool = false) -> void:
	for n in range(1, 6):
		var b := _beds[n]
		if b.kind == lands[n].kind:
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
		add_child(b.land)
		b.land.position = b.lot.position * Vector3(1, 0, 1)
		_piece("land_" + b.kind, b.land)
		if b.kind == "wheat":
			b.sails = _piece("sails", b.land)
			b.sails.position = SAILS
		b.drop = 9.0 if fresh else 0.0
		b.up = 1
	var roads: Array[Vector2i] = []
	for i in rules.edges.size():
		var row: Array = rules.edges[i]
		var a := int(row[0])
		var c := int(row[1])
		var there := _there(lands, a) and _there(lands, c)
		if there and not _roads.has(i):
			_roads[i] = _stones(a, c, row[2]) if row.size() > 2 else _planks(a, c)
		if _roads.has(i):
			_roads[i].visible = there
		if there and row.size() == 2:
			roads.append(Vector2i(a, c))
	field.arrange(lands, roads)


static func _there(lands: Array[Land], n: int) -> bool:
	return n == Rules.OWN_DECK or n == Rules.FOE_DECK or lands[n].kind != ""


func _many(mesh: Mesh, color: Color, at: Array[Transform3D], parent: Node3D) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = at.size()
	for i in at.size():
		m.set_instance_transform(i, at[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = Shapes.painted(null, color)
	parent.add_child(node)


## A small bridge
func _planks(a: int, b: int) -> Node3D:
	var g := Node3D.new()
	add_child(g)
	var e := Field.ends(a, b)
	var long := absf(e.z - e.y)
	var n := maxi(3, roundi(long / 8.5))
	var plank := BoxMesh.new()
	plank.size = Vector3(0.36, 0.02, 0.068)
	var at: Array[Transform3D] = []
	for i in n + 1:
		var k := i / float(n)
		at.append(Transform3D(Basis(Vector3.UP, randf_range(-0.05, 0.05)),
			Vector3((e.x + randf_range(-1, 1) - 220) / 100, 0.062 + sin(k * PI) * 0.012, (lerpf(e.y, e.z, k) - 325) / 100)))
	_many(plank, Color("a9794a"), at, g)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.03, 0.035, long / 100 + 0.06)
	var sides: Array[Transform3D] = []
	for d: float in [-16, 16]:
		sides.append(Transform3D(Basis.IDENTITY, Vector3((e.x + d - 220) / 100, 0.05, ((e.y + e.z) / 2 - 325) / 100)))
	_many(rail, Color("a9794a"), sides, g)
	return g


## Stepping stones on the long way round
func _stones(a: int, b: int, via: float) -> Node3D:
	var g := Node3D.new()
	add_child(g)
	var stone := CylinderMesh.new()
	stone.top_radius = 0.075
	stone.bottom_radius = 0.09
	stone.height = 0.03
	stone.radial_segments = 9
	stone.rings = 0
	var at: Array[Transform3D] = []
	var y0 := minf(Field.NEAR[a][1], Field.NEAR[b][1]) + 88
	var y1 := maxf(Field.NEAR[a][1], Field.NEAR[b][1]) - 88
	for i in int((y1 - y0) / 24) + 1:
		at.append(Transform3D(Basis(Vector3.UP, randf() * 3), Vector3((via + randf_range(-6, 6) - 220) / 100, 0.015, (y0 + i * 24 - 325) / 100)))
	_many(stone, Color("b9a996"), at, g)
	return g


func captured(n: int) -> void:
	_beds[n].glow = 1
	_beds[n].up = 0


## lit: whether a held card may go on that place. polar, turn: the camera
func run(dt: float, now: float, g: MatchSim, lit: Callable, polar: float, turn: float) -> void:
	for n in range(1, 6):
		var b := _beds[n]
		var l := g.lands[n]
		var may: bool = lit.call(n)
		b.drop += dt
		if b.land:
			var k := clampf(b.drop / 0.34, 0, 1)
			b.land.position.y = (1 - k * k) * 1.1
			b.land.rotation.x = (1 - k) * 0.5
		if b.sails:
			b.sails.rotate_z(-dt * 0.9)
		b.lot.visible = not l.kind
		b.sign_.visible = l.kind and signs_on
		b.hem.visible = l.kind != ""
		b.flag.visible = l.kind != ""
		_write(b, l, g, may)
		if not l.kind:
			(b.lot.material_override as ShaderMaterial).set_shader_parameter("edge",
				Color(LIT if may else INK, 0.7 + 0.3 * sin(now * 5) if may else 0.5))
			continue
		b.sign_.rotation.x = polar * 0.85 * maxf(0, cos(turn))
		b.sign_.position.y = (0.014 if n == 1 else 0.1) + sin(b.sign_.rotation.x) * 0.1
		var goal := 1.0 if l.by < 0 else 1 - l.hold / float(g.rules.capture)
		b.up += (goal - b.up) * minf(1, dt * 6)
		b.cloth.position.y = 0.12 + 0.29 * b.up
		b.glow *= exp(-1.4 * dt)
		var c := Color("f4e6c2") if l.owner < 0 else Shapes.TEAM[l.owner]
		b.cloth.set_instance_shader_parameter("tint", c)
		var shine := (0.3 + 0.7 * absf(sin(now * 4)) if may else 0.72) + b.glow + (0.0 if l.by < 0 else sin(now * 9) * 0.25)
		(b.hem.material_override as ShaderMaterial).set_shader_parameter("edge", Color(c, clampf(shine, 0, 1)))


func _write(b: Bed, l: Land, g: MatchSim, lit: bool) -> void:
	var open := g.may_take(0, l.n)
	var key := "%s %d %s %s %d" % [l.kind, l.owner, lit, open, 0 if open else g.held(0)]
	if key == b.written:
		return
	b.written = key
	if not l.kind:
		var closed := l.n == 3 and not open
		b.lot_words.text = "상대 빈 자리" if l.n > 3 else "아직 못 까는 가운데\n우리 땅 %d장부터 (지금 %d장)" % [g.rules.middle_needs, g.held(0)] if closed else "땅을 깔 자리"
		b.lot_words.modulate = Color("e6fff4") if lit else INK
		(b.lot.material_override as ShaderMaterial).set_shader_parameter("fill", Color(LIT, 0.22) if lit else Color(0, 0, 0, 0.22))
		return
	var d: Dictionary = g.rules.lands[l.kind]
	var text: String = d["name"] + ": "
	if l.owner < 0:
		text += "%d초 머물면 차지" % (g.rules.capture / Rules.TPS) if open else "우리 땅 %d장부터 차지" % g.rules.middle_needs
	else:
		text += d["theirs"] if l.owner == 1 else d["ours"]
	b.sign_words.text = text
	var wide := Shapes.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x * 0.003
	b.sign_words.scale = Vector3.ONE * minf(1, 1.82 / wide)
	(b.sign_.material_override as ShaderMaterial).set_shader_parameter("fill", Color("1f5f4b") if l.owner == 0 else Color("8a3a1a") if l.owner == 1 else Color("4a3a54"))
