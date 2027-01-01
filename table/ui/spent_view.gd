class_name SpentView
extends Control
## A magic card is used up: it comes out of its place in the hand, large, and its own magic eats it. Fire burns it to ash,
## ice freezes and shatters it, lightning tears it, earth turns it to stone that crumbles, wind shreds it, and an enchantment
## melts into light that flows to all own units. What it does to the table is shown by MagicShow.
## The paper: shaders/spent.gdshader with art/casts; its pieces: data/casts.json; flames and smoke: wisp_flow and wisp_look.

const RISE := 0.42 ## seconds until it is there
const CRACK := 0.5 ## it begins to tear, freeze, glow
const OUT := 1.25 ## it gives way
const CARD := Vector2(176, 246.4)
const FACE := Vector2i(500, 700)
const WISPS := Vector2i(200, 360)
const REACH := Vector2(330, 594) ## what the flames may cover, in points
const DEEP := 0.62 ## where in it the card stands
const GRAVITY := 900.0
const MOST := 9 ## to so many units ribbons of light are seen to flow
const PAPER := ["fire", "ice", "lightning", "earth", "wind", "light"]
## by element: how long the change takes, when the pieces come off, seconds until nothing is left
const LASTS: Dictionary[String, float] = {"fire": 2.1, "ice": 0.95, "lightning": 1.15, "earth": 0.85, "wind": 1.0, "light": 1.0}
const BEGINS: Dictionary[String, float] = {"fire": 1.25, "ice": 0.5, "lightning": 1.25, "earth": 0.42, "wind": 0.5, "light": 0.62}
const ENDS: Dictionary[String, float] = {"fire": 3.9, "ice": 3.0, "lightning": 2.7, "earth": 2.9, "wind": 3.3, "light": 2.7}
const LIGHT: Dictionary[String, Color] = {"fire": Color("ff8a30"), "ice": Color("8fdcff"), "lightning": Color("8e9dff"), "earth": Color("e0a45a"), "wind": Color("9ff0e0"),
	"human": Color("ffd070"), "elf": Color("7dff8e"), "goblin": Color("ff6a3c"), "dark": Color("c070ff")}
const HEARD := {"fire": ["pack_tear", "fire"], "ice": ["focus", "pack_burst"], "lightning": ["pack_tear", "thunder"], "earth": ["thud", "boom"], "wind": ["swing", "pack_tear"], "light": ["pack_gather", "bless"]}


class Piece:
	var mesh: ArrayMesh
	var mid: Vector2 ## of it on the card, in points from the middle of the card
	var when: float
	var free: bool
	var born: float
	var at: Vector2
	var speed: Vector2
	var turn: float
	var spin: float
	var tip: float ## how far it has turned over
	var tips: float
	var axis: float
	var round_: float ## for what the wind carries: how far out, which way, how fast
	var way: float
	var fast: float


class Spark:
	var at: Vector2
	var speed: Vector2
	var age: float
	var life: float
	var size: float
	var falls: float
	var color: Color


var where: Callable ## id of a unit -> where it is on the screen
var _kinds: Dictionary = {} ## element -> its meshes, with their middles
var _element := ""
var _people := ""
var _light: Color
var _t: float
var _from: Rect2
var _mid: Vector2
var _big: float
var _bursts: bool ## something leaps out of it: its halves are thrown aside
var _pieces: Array[Piece] = []
var _sparks: Array[Spark] = []
var _ours: Array = [] ## whom an enchantment flows to
var _ways: PackedFloat32Array = []
var _dice := RandomNumberGenerator.new()
var _face := SubViewport.new()
var _picture := TextureRect.new()
var _look := ShaderMaterial.new()
var _fuel_look := ShaderMaterial.new()
var _flow := ShaderMaterial.new()
var _seen := ShaderMaterial.new()
var _now := SubViewport.new() ## the flames of this moment
var _was := SubViewport.new() ## and those of the last one
var _fuel := Control.new()
var _puffs := Control.new()
var _wisps := TextureRect.new()
var _body := Control.new()
var _air := Control.new()
var _faces: CardFaces
var _card := "" ## whose large picture is still on its way


func _init(faces: CardFaces) -> void:
	_faces = faces
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_face.size = FACE
	_face.transparent_bg = true
	_picture.size = FACE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.add_child(_picture)
	_look.shader = preload("res://shaders/spent.gdshader")
	var adds := Shader.new()
	adds.code = _look.shader.code.replace("shader_type canvas_item;", "shader_type canvas_item;\nrender_mode blend_add;")
	_fuel_look.shader = adds
	_fuel_look.set_shader_parameter("fuel", true)
	for v: SubViewport in [_now, _was]:
		v.size = WISPS
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	for v: SubViewport in [_face, _now, _was]:
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(v)
	var step := ColorRect.new()
	step.size = WISPS
	_flow.shader = preload("res://shaders/wisp_flow.gdshader")
	_flow.set_shader_parameter("grain", noise())
	_flow.set_shader_parameter("last", _was.get_texture())
	step.material = _flow
	_now.add_child(step)
	_fuel.material = _fuel_look
	_fuel.draw.connect(_draw_pieces.bind(_fuel))
	_now.add_child(_fuel)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_puffs.material = add
	_puffs.draw.connect(_draw_puffs)
	_now.add_child(_puffs)
	var copy := TextureRect.new()
	copy.texture = _now.get_texture()
	copy.size = WISPS
	_was.add_child(copy)
	_body.material = _look
	_body.draw.connect(_draw_pieces.bind(_body))
	_seen.shader = preload("res://shaders/wisp_look.gdshader")
	_wisps.material = _seen
	_wisps.texture = _now.get_texture()
	_wisps.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_air.material = add
	_air.draw.connect(_draw_air)
	for c: Control in [_body, _wisps, _air]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)


## Two grains in one picture, red and green, that can be laid side by side
static func noise() -> ImageTexture:
	var from := FastNoiseLite.new()
	from.frequency = 0.03
	from.seed = 3
	var a := from.get_seamless_image(128, 128)
	from.seed = 8
	var b := from.get_seamless_image(128, 128)
	var both := Image.create(128, 128, false, Image.FORMAT_RG8)
	for y in 128:
		for x in 128:
			both.set_pixel(x, y, Color(a.get_pixel(x, y).r, b.get_pixel(x, y).r, 0))
	both.generate_mipmaps()
	return ImageTexture.create_from_image(both)


## What eats up this card
static func element_of(c: CardDef) -> String:
	return "light" if c.aura else c.element if c.element in PAPER else "fire"


## A card that may be used soon: its picture is fetched in the background
func prepare(cards: Array) -> void:
	for id: String in cards:
		_faces.ask(id, "full")


## from: the place of the card in the hand. ours: the units that an enchantment goes to
func play(c: CardDef, team: int, from: Rect2, ours: Array = []) -> void:
	_element = element_of(c)
	_bursts = false
	_people = c.tribe
	_light = LIGHT.get(c.tribe if c.aura else _element, Color.WHITE)
	_ours = ours.slice(0, MOST)
	_t = 0
	_card = c.id
	_faces.ask(c.id, "full")
	_show_face(_faces.face(c.id))
	_from = from
	_mid = Vector2(size.x / 2, size.y - HandView.high() - 25) if team == 0 else Vector2(size.x / 2, size.y * 0.2 + 60)
	_big = 1.0 if team == 0 else 0.66
	if ScreenFit.wide:
		_mid = Vector2(size.x / 2, (size.y - HandView.high()) * 0.52)
		_big *= 0.9
	_dice.seed = hash(c.id)
	_sparks.clear()
	_cut()
	_ways.clear()
	for i in _ours.size() * 3 * 5:
		_ways.append(_dice.randf_range(-1, 1))
	for m: ShaderMaterial in [_look, _fuel_look]:
		m.set_shader_parameter("map", load("res://art/casts/%s.webp" % _element))
		m.set_shader_parameter("face", _face.get_texture())
		m.set_shader_parameter("kind", PAPER.find(_element))
		m.set_shader_parameter("hue", _light)
		m.set_shader_parameter("flame", Vector3(1.3, 0.52, 0.13))
	_flow.set_shader_parameter("rise", {"fire": 0.5, "light": 0.3, "earth": 0.06, "ice": 0.05}.get(_element, 0.14))
	_flow.set_shader_parameter("cool", {"light": 2.4}.get(_element, 1.5))
	_seen.set_shader_parameter("soot", _element == "fire")
	_seen.set_shader_parameter("glow", _light)
	_seen.set_shader_parameter("mist", {"ice": Color(0.72, 0.86, 0.95, 0.6), "earth": Color(0.52, 0.42, 0.31, 0.8), "fire": Color(0.16, 0.14, 0.13, 0.5), "lightning": Color(0.35, 0.36, 0.5, 0.45)}.get(_element, Color(0.7, 0.8, 0.8, 0.25)))
	for v: SubViewport in [_now, _was]:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true
	Sound.play("flick")


## Any other card that is torn and burnt by a fire of this colour (ui/dragon_rise.gd)
func tear(c: CardDef, fire: Color, from: Rect2, to: Vector2, large: float) -> void:
	play(c, 0, from)
	_bursts = true
	_mid = to
	_big = large
	_light = fire
	for m: ShaderMaterial in [_look, _fuel_look]:
		m.set_shader_parameter("flame", Vector3(fire.r, fire.g, fire.b) * 1.3)
	_seen.set_shader_parameter("soot", false)
	_seen.set_shader_parameter("glow", fire)


func _show_face(picture: Texture2D) -> void:
	_picture.texture = picture
	_face.render_target_update_mode = SubViewport.UPDATE_ONCE


func hush() -> void:
	visible = false
	_pieces.clear()
	_sparks.clear()
	_picture.texture = null
	_card = ""
	for v: SubViewport in [_now, _was]:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED


# ---- the pieces

func _meshes(element: String) -> Array:
	if _kinds.is_empty():
		_kinds = JSON.parse_string(FileAccess.get_file_as_string("res://data/casts.json"))
	var rows: Array = _kinds[element]
	if rows[0][0] is not float:
		return rows
	var out: Array = []
	for row: Array in rows:
		var spots := PackedVector2Array()
		var share := PackedVector2Array()
		var mid := Vector2.ZERO
		for i in range(0, row.size(), 2):
			share.append(Vector2(row[i], row[i + 1]))
			mid += share[-1]
		mid /= share.size()
		for s in share:
			spots.append((s - mid) * CARD)
		var order := Geometry2D.triangulate_polygon(spots)
		if order.is_empty():
			continue
		var parts := []
		parts.resize(Mesh.ARRAY_MAX)
		parts[Mesh.ARRAY_VERTEX] = spots
		parts[Mesh.ARRAY_TEX_UV] = share
		parts[Mesh.ARRAY_INDEX] = order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
		out.append([mesh, (mid - Vector2(0.5, 0.5)) * CARD])
	_kinds[element] = out
	return out


func _cut() -> void:
	_pieces.clear()
	for row: Array in _meshes(_element):
		var p := Piece.new()
		p.mesh = row[0]
		p.mid = row[1]
		var out := p.mid / (CARD / 2)
		match _element:
			"earth": p.when = OUT - 0.15 + 0.7 * (0.5 - out.y / 2) + _dice.randf_range(-0.1, 0.1)
			"wind": p.when = CRACK + 0.05 + 1.2 * clampf(1 - out.length() * 0.75, 0, 1) + _dice.randf_range(-0.14, 0.14)
			"ice": p.when = OUT
			_: p.when = INF
		_pieces.append(p)


## Where the card is, and how large
func _stand() -> Transform2D:
	var k := 1 - pow(1 - clampf(_t / RISE, 0, 1), 3)
	var at := _from.get_center().lerp(_mid, k)
	var grown := lerpf(_from.size.x / CARD.x, _big, k)
	var fear: float = {"ice": 0.25, "lightning": 1.6, "earth": 1.5, "wind": 1.2, "fire": 1.2}.get(_element, 0.0) * smoothstep(CRACK, OUT, _t) * (1.0 if _t < OUT else 0.0)
	return Transform2D(0, Vector2.ONE * grown, 0, at + fear * Vector2(sin(_t * 91), 0.6 * sin(_t * 77 + 1)))


func _let_go(p: Piece) -> void:
	p.free = true
	p.born = _t
	p.at = _stand() * p.mid
	p.axis = _dice.randf() * PI
	match _element:
		"ice":
			var far := p.mid.length() + 8
			p.speed = p.mid / far * _dice.randf_range(190, 420) * (0.45 + 30 / (far + 25)) + Vector2(_dice.randfn(0, 45), -_dice.randf_range(60, 230))
			p.spin = _dice.randfn(0, 5)
			p.tips = _dice.randfn(0, 9)
		"earth":
			p.speed = Vector2(_dice.randfn(0, 38) + p.mid.x * 0.5, _dice.randf_range(-60, 30))
			p.spin = _dice.randfn(0, 3)
			for i in 4:
				_spark(p.at, Vector2(_dice.randfn(0, 55), _dice.randf_range(-90, 40)), _dice.randf_range(0.5, 1.1), _dice.randf_range(1, 2.6), GRAVITY, Color(0.55, 0.43, 0.3))
		"wind":
			p.spin = _dice.randfn(0, 4)
			p.tips = _dice.randf_range(6, 14) * (1 if _dice.randf() < 0.5 else -1)
			var off := (p.at - _mid) * Vector2(1, 1.6)
			p.round_ = off.length() + 12
			p.way = off.angle()
			p.fast = _dice.randf_range(4.5, 7.5)


func _spark(at: Vector2, speed: Vector2, life: float, large: float, falls: float, color: Color) -> void:
	if _sparks.size() > 260:
		return
	var s := Spark.new()
	s.at = at
	s.speed = speed
	s.life = life
	s.size = large
	s.falls = falls
	s.color = color
	_sparks.append(s)


func run(dt: float) -> void:
	if not visible:
		return
	var before := _t
	_t += dt
	if _card:
		var large := _faces.got(_card, "full")
		if large:
			_show_face(large)
			_card = ""
	var at := func(s: float) -> bool: return before < s and _t >= s
	if at.call(CRACK):
		Sound.play(HEARD[_element][0])
	if at.call(OUT):
		Sound.play(HEARD[_element][1])
		_burst()
	if _t >= ENDS[_element]:
		hush()
		return
	for p in _pieces:
		if not p.free and _t >= p.when:
			_let_go(p)
		if p.free:
			_fly(p, dt)
	_feed(dt)
	for s in _sparks:
		s.speed.y += s.falls * dt
		s.speed *= 1 - 0.9 * dt
		s.at += s.speed * dt
		s.age += dt
	_sparks = _sparks.filter(func(s: Spark) -> bool: return s.age < s.life)
	var torn := smoothstep(CRACK, OUT - 0.1, _t)
	for m: ShaderMaterial in [_look, _fuel_look]:
		m.set_shader_parameter("t", (_t - BEGINS[_element]) / LASTS[_element])
		m.set_shader_parameter("torn", torn)
		m.set_shader_parameter("clock", _t)
	_flow.set_shader_parameter("dt", minf(dt, 0.04))
	_flow.set_shader_parameter("clock", _t)
	_seen.set_shader_parameter("seen", 1 - smoothstep(ENDS[_element] - 0.5, ENDS[_element], _t))
	_wisps.size = REACH * _big
	_wisps.position = _mid - _wisps.size * Vector2(0.5, DEEP)
	for c: Control in [_body, _fuel, _puffs, _air]:
		c.queue_redraw()


func _fly(p: Piece, dt: float) -> void:
	p.turn += p.spin * dt
	p.tip += p.tips * dt
	if _element != "wind":
		p.speed.y += GRAVITY * (0.7 if _element == "ice" else 1.15) * dt
		p.at += p.speed * dt
		return
	var a := _t - p.born # round and round, wider, up and away over the table
	p.way += p.fast * minf(1, a * 2.2) * dt
	p.round_ += 46 * dt
	var goal := _mid + Vector2(0, -70 * a - 120 * a * a) + Vector2(cos(p.way), sin(p.way) * 0.5) * p.round_
	p.at = p.at.lerp(goal, minf(1, a * 5))


## What the moment gives: sparks along the tear, splinters, drifting ash
func _burst() -> void:
	var here := _stand()
	match _element:
		"fire":
			for i in 40:
				_spark(here * Vector2(_dice.randfn(0, 14), _dice.randf_range(-120, 120)), Vector2(_dice.randfn(0, 120), _dice.randf_range(-320, -20)), _dice.randf_range(0.5, 1.4), _dice.randf_range(0.8, 2), -60, Color(1.0, 0.55, 0.16))
		"ice":
			for i in 130:
				_spark(here * Vector2(_dice.randf_range(-80, 80), _dice.randf_range(-115, 115)), Vector2(_dice.randfn(0, 190), _dice.randfn(-90, 190)), _dice.randf_range(0.5, 1.7), _dice.randf_range(0.7, 1.9), 160, Color(0.7, 0.92, 1.0))
		"lightning":
			for i in 80:
				_spark(here * Vector2(_dice.randfn(0, 12), _dice.randf_range(-120, 120)), Vector2(_dice.randfn(0, 330), _dice.randfn(-160, 230)), _dice.randf_range(0.3, 1.0), _dice.randf_range(0.7, 1.8), 520, Color(0.75, 0.82, 1.0))


func _feed(dt: float) -> void:
	var here := _stand()
	var burns := _t - BEGINS[_element]
	if _element == "fire" and burns > 0 and burns < LASTS["fire"] + 0.2 and _dice.randf() < dt * 46:
		_spark(here * Vector2(_dice.randf_range(-85, 85), _dice.randf_range(-115, 115)), Vector2(_dice.randfn(0, 22), _dice.randf_range(-130, -40)), _dice.randf_range(0.6, 1.8), _dice.randf_range(0.7, 1.7), -30, Color(1.0, 0.5, 0.14))
	elif _element == "lightning" and _t > CRACK and _t < OUT and _dice.randf() < dt * 60:
		_spark(here * Vector2(_dice.randfn(0, 14), _dice.randf_range(-120, lerpf(-110, 120, smoothstep(CRACK, OUT, _t)))), Vector2(_dice.randfn(0, 130), _dice.randf_range(-260, 20)), _dice.randf_range(0.25, 0.7), _dice.randf_range(0.6, 1.3), 520, Color(0.75, 0.82, 1.0))
	elif _element == "light" and burns > 0 and burns < 1.3 and _dice.randf() < dt * 80:
		_spark(here * Vector2(_dice.randf_range(-85, 85), _dice.randf_range(-115, 115)), Vector2(_dice.randfn(0, 22), _dice.randf_range(-110, -20)), _dice.randf_range(0.6, 1.5), _dice.randf_range(0.8, 1.9), -20, _light)


## The two halves of a torn card lean away from each other
func _place(p: Piece) -> Transform2D:
	if p.free:
		var lean := Transform2D(p.axis, Vector2.ZERO)
		var thin := cos(p.tip)
		var tipped := lean * Transform2D(0, Vector2(1, signf(thin) * maxf(absf(thin), 0.1)), 0, Vector2.ZERO) * lean.affine_inverse()
		var small := _big * (1 - 0.5 * smoothstep(0.6, 2.0, _t - p.born) if _element == "wind" else 1.0)
		return Transform2D(p.turn, Vector2.ONE * small, 0, p.at) * tipped
	var stand := _stand()
	if _pieces.size() == 2 and _t > CRACK:
		var side := signf(p.mid.x)
		var open := 0.13 * smoothstep(CRACK, OUT, _t) + (0.87 * (1 - pow(1 - clampf((_t - OUT) / 1.1, 0, 1), 3)) if _t > OUT else 0.0)
		var after := maxf(_t - OUT, 0)
		var foot := Vector2(0, CARD.y * 0.46)
		var far := 105.0 if _bursts else 26.0 if _element == "fire" else 62.0
		var turn := side * open * (0.42 if _bursts else 0.17 if _element == "fire" else 0.27)
		return stand * Transform2D(0, Vector2(side * (1.2 * open + open * far), after * after * (5 if _element == "fire" and not _bursts else 26))) * Transform2D(turn, foot - foot.rotated(turn)) * Transform2D(0, p.mid)
	if _element == "wind" and _t > CRACK: # it flutters before it goes
		var loose := smoothstep(p.when - 0.28, p.when, _t) * sin(_t * 38 + p.mid.x * 0.06 + p.mid.y * 0.04)
		return stand * Transform2D(0, Vector2(1 + 0.1 * loose, 1 - 0.06 * loose), 0, p.mid + Vector2(2.4 * loose, 0))
	return stand * Transform2D(0, p.mid)


func _draw_pieces(on: Control) -> void:
	var feeds := on == _fuel
	if feeds and _element in ["earth", "wind"]:
		return
	var to := Transform2D(0, Vector2(WISPS) / (REACH * _big), 0, Vector2(WISPS) * Vector2(0.5, DEEP)) * Transform2D(0, -_mid) if feeds else Transform2D()
	if not feeds and _t < RISE: # its shade on the table
		var r := _stand() * Rect2(-CARD / 2, CARD)
		_body.draw_rect(Rect2(r.position, Vector2.ZERO), Color.BLACK)
	for p in _pieces:
		if p.free and p.at.y > size.y + 60:
			continue
		var at := to * _place(p)
		var light := 1.0
		if p.free:
			light = 1.0 if _element == "earth" else 0.72 + 0.5 * absf(sin(p.tip + 0.6))
			if _element == "earth" and not feeds: # stone is thick
				for z: int in [6, 4, 2]:
					_body.draw_mesh(p.mesh, null, at.translated(Vector2(z * 0.3, z * 0.5)), Color(0.34, 0.34, 0.34))
		var seen := 1.0 if _element != "wind" or not p.free else 1 - smoothstep(1.1, 1.9, _t - p.born)
		on.draw_mesh(p.mesh, null, at, Color(light, light, light, seen))


## Clouds that no edge gives off: cold mist, dust
func _draw_puffs() -> void:
	var k := Vector2(WISPS) / (REACH * _big)
	var put := func(at: Vector2, r: float, much: float) -> void:
		var q := (at - _mid) * k + Vector2(WISPS) * Vector2(0.5, DEEP)
		_puffs.draw_texture_rect(Flair.GLOW, Rect2(q - Vector2.ONE * r * k.x, Vector2.ONE * 2 * r * k.x), false, Color(0, much, 0))
	if _element == "ice" and _t > OUT and _t < OUT + 0.12:
		put.call(_mid, 130, 0.5)
	elif _element == "earth":
		for p in _pieces:
			if p.free and _t - p.born < 0.09:
				put.call(p.at, 24, 0.35)


# ---- light

func _draw_air() -> void:
	var here := _stand()
	var up := smoothstep(CRACK - 0.2, OUT, _t) * (1 - smoothstep(OUT + 0.1, OUT + 0.9, _t))
	_glow(here.origin, 190 * _big, Color(_light, 0.34 * up))
	if _t > OUT and _t < OUT + 0.18 and _element != "earth":
		_glow(here.origin, 230 * _big, Color(_light.lightened(0.4), 1 - (_t - OUT) / 0.18))
	for s in _sparks:
		var k := 1 - s.age / s.life
		_air.draw_line(s.at, s.at - s.speed * 0.02 - Vector2(0, 0.6), Color(s.color, k if s.falls != GRAVITY else k * 0.6), s.size, true)
	match _element:
		"lightning":
			_draw_current(here)
		"wind":
			_draw_gusts()
		"light":
			_draw_ways(here)


func _glow(at: Vector2, r: float, color: Color) -> void:
	if color.a > 0.01:
		_air.draw_texture_rect(Flair.GLOW, Rect2(at - Vector2(r, r), Vector2(r, r) * 2), false, color)


func _zap(a: Vector2, b: Vector2, bright: float, wide: float) -> void:
	var spots := PackedVector2Array([a, b])
	for i in 4: # each half is bent again, less and less
		var finer := PackedVector2Array()
		for k in spots.size() - 1:
			finer.append(spots[k])
			finer.append((spots[k] + spots[k + 1]) / 2 + (spots[k + 1] - spots[k]).orthogonal() * _dice.randfn(0, 0.16))
		finer.append(b)
		spots = finer
	_air.draw_polyline(spots, Color(0.4, 0.5, 1, 0.3 * bright), 7 * wide, true)
	_air.draw_polyline(spots, Color(0.65, 0.75, 1, 0.7 * bright), 3 * wide, true)
	_air.draw_polyline(spots, Color(1, 1, 1, bright), 1.3 * wide, true)


func _draw_current(here: Transform2D) -> void:
	if _t > RISE and _t < OUT:
		var f := smoothstep(RISE, OUT, _t)
		for i in 1 + int(4 * f):
			if _dice.randf() < 0.5 + 0.4 * f:
				var a := Vector2(_dice.randf_range(-0.5, 0.5), _dice.randf_range(-0.5, 0.5)) * CARD
				_zap(here * a, here * (a + Vector2(_dice.randfn(0, 45), _dice.randfn(0, 45))), 0.4 + 0.5 * f, 0.6)
	elif _t >= OUT and _t < OUT + 0.7 and _pieces.size() == 2:
		var fade := 1 - (_t - OUT) / 0.7
		for i in 4:
			var y := _dice.randf_range(-0.48, 0.48) * CARD.y
			_zap(_place(_pieces[0]) * (Vector2(0, y) - _pieces[0].mid), _place(_pieces[1]) * (Vector2(0, y + _dice.randfn(0, 20)) - _pieces[1].mid), fade * _dice.randf_range(0.4, 1), 0.8)
		if _t < OUT + 0.25:
			for i in 2:
				_zap(here * Vector2(_dice.randfn(0, 10), -110), Vector2(here.origin.x + _dice.randfn(0, 130), -10), fade, 1.4)


func _draw_gusts() -> void:
	var f := smoothstep(CRACK - 0.2, CRACK + 0.3, _t) * (1 - smoothstep(OUT + 0.6, OUT + 1.3, _t))
	if f <= 0:
		return
	var same := RandomNumberGenerator.new()
	same.seed = 5
	for j in 34:
		var r := same.randf_range(55, 165) * _big
		var h := same.randf_range(-150, 130) * _big
		var a := same.randf_range(0, TAU) + _t * same.randf_range(5, 8.5)
		var long := same.randf_range(0.5, 1.5)
		var spots := PackedVector2Array()
		for i in 12:
			var b := a + long * i / 11
			spots.append(_mid + Vector2(cos(b) * r, h - 60 * maxf(_t - OUT, 0) + sin(b) * r * 0.34))
		_air.draw_polyline(spots, Color(0.72, 0.95, 0.9, f * same.randf_range(0.10, 0.34)), same.randf_range(0.8, 2.2), true)


## Ribbons of light on their way to all own units
func _draw_ways(here: Transform2D) -> void:
	for k in _ours.size():
		var goal: Vector2 = where.call(_ours[k])
		if goal == Vector2.INF:
			continue
		for j in 3:
			var w := (k * 3 + j) * 5
			var q := (_t - (0.98 + 0.07 * (_ways[w] + 1))) / 0.74
			if q <= 0 or q >= 1.42:
				continue
			var a := here * Vector2(_ways[w + 1] * 60, _ways[w + 2] * 70)
			var bend := Vector2(a.x + _ways[w + 3] * 120, (here.origin.y + goal.y) / 2 + _ways[w + 4] * 45 - 20)
			var last := Vector2.INF
			for i in 17:
				var u := clampf(q - 0.42 * (1 - i / 16.0), 0, 1)
				u = u * u * (3 - 2 * u)
				var at := a.lerp(bend, u).lerp(bend.lerp(goal, u), u)
				if last != Vector2.INF and last.distance_squared_to(at) > 0.5:
					var f := pow(i / 16.0, 1.6)
					_air.draw_line(last, at, Color(_light, f * 0.55), 1 + 4.5 * f, true)
					_air.draw_line(last, at, Color(1, 1, 1, f * 0.55), 0.5 + 1.1 * f, true)
				last = at
