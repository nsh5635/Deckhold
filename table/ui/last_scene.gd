class_name LastScene
extends Control
## The last scene, made of the pictures of the characters: the winners leap forward before the light, or our card
## cracks and falls to pieces while they stand behind it. The words over it are ui/finale_view.gd.

const BREAK := 1.25 ## seconds until the lost card falls to pieces
const PARTY: Array[Color] = [Color("ffd24a"), Color("5fe0b0"), Color("ff7aa0"), Color("7ab8ff"), Color("fff3c4")]
const CARD := Vector2(250, 350)

class Hero:
	var rect := TextureRect.new()
	var look := ShaderMaterial.new()
	var at: Vector2 ## the middle of its foot, in parts of the screen
	var from: Vector2 ## where it comes from, in widths
	var tall: float ## in parts of the height
	var start: float
	var team: int

class Piece:
	var shape: PackedVector2Array ## round its own middle
	var uv: PackedVector2Array
	var at: Vector2
	var way: Vector2
	var turn: float

var _sky := ColorRect.new()
var _look := ShaderMaterial.new()
var _behind := Control.new()
var _crowd := Control.new()
var _front := Control.new()
var _heroes: Array[Hero] = []
var _pieces: Array[Piece] = []
var _cracks: Array[PackedVector2Array] = []
var _lost: Texture2D ## the picture on the card that breaks
var _side: int
var _t: float
var _hit: Vector2


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_look.shader = preload("res://shaders/last_sky.gdshader")
	_sky.material = _look
	for c: Control in [_sky, _behind, _crowd, _front]:
		c.set_anchors_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	_behind.draw.connect(_draw_behind)
	_front.draw.connect(_draw_front)


static func picture(card: String) -> Texture2D:
	var path := "res://units/%s/hero.webp" % card
	return load(path) if ResourceLoader.exists(path) else null


## Who still stands comes first, then the others of the deck; nobody twice
static func party(g: MatchSim, team: int, most: int) -> Array[String]:
	var all: Array[String] = []
	for u in g.units:
		if u.team == team and u.hp > 0:
			all.append(u.card)
	for h: HandCard in g.hands[team]:
		all.append(h.card)
	var some: Array[String] = []
	for card in all:
		if some.size() < most and not some.has(card) and ResourceLoader.exists("res://units/%s/hero.webp" % card):
			some.append(card)
	return some


func open(g: MatchSim) -> void:
	_side = g.winner
	for h in _heroes:
		h.rect.queue_free()
	_heroes.clear()
	_pieces.clear()
	_lost = null
	_look.set_shader_parameter("side", float(_side))
	if _side == 2:
		for team in 2:
			for card in party(g, team, 1):
				_hero(card, team, Vector2(0.25 if team == 0 else 0.75, 0.86), Vector2(-1.2 if team == 0 else 1.2, 0), 0.50, 0.1)
		return
	var there := party(g, _side, 3)
	var spots: Array[Vector2] = [Vector2(0.5, 0.88), Vector2(0.17, 0.78), Vector2(0.84, 0.78)]
	for i in range(there.size() - 1, -1, -1): # the nearest last
		if _side == 0:
			_hero(there[i], 0, spots[i], [Vector2(0, 1.6), Vector2(-1.3, 0.1), Vector2(1.3, 0.1)][i], 0.60 if i == 0 else 0.45, [0.0, 0.2, 0.32][i])
		else:
			_hero(there[i], 1, spots[i] - Vector2(0, 0.02), Vector2(0, 0.12), 0.66 if i == 0 else 0.50, BREAK - 0.2 + i * 0.22)
	if _side == 1:
		for card in party(g, 0, 1):
			_lost = picture(card)
		_shatter()


func _hero(card: String, team: int, at: Vector2, from: Vector2, tall: float, start: float) -> void:
	var h := Hero.new()
	h.team = team
	h.at = at
	h.from = from
	h.tall = tall
	h.start = start
	h.look.shader = preload("res://shaders/hero.gdshader")
	h.look.set_shader_parameter("seed", _heroes.size() * 2.1)
	h.rect.texture = picture(card)
	h.rect.material = h.look
	h.rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h.rect.mouse_filter = MOUSE_FILTER_IGNORE
	_crowd.add_child(h.rect)
	_heroes.append(h)


static func _over(k: float) -> float: # goes a little too far and comes back
	k = clampf(k, 0, 1) - 1
	return 1 + 2.4 * k * k * k + 1.4 * k * k


func run(t: float) -> void:
	_t = t
	var bolt := 0.0
	if _side == 1: # lightning now and then
		var beat := fmod(t + 1.9, 3.7)
		bolt = maxf(0, 1 - beat / 0.35) * (0.6 + 0.4 * sin(beat * 60))
	_look.set_shader_parameter("now", t)
	_look.set_shader_parameter("screen", size)
	_look.set_shader_parameter("bolt", bolt)
	for h in _heroes:
		_put(h, bolt)
	_behind.queue_redraw()
	_front.queue_redraw()


## From where to where those who are seen stand: beside the words in a wide match
func _stage() -> Vector2:
	return Vector2(size.x * 0.44, size.x) if ScreenFit.wide else Vector2(0, size.x)


func _put(h: Hero, bolt: float) -> void:
	var part := _stage()
	var room := part.y - part.x
	var k := (_t - h.start) / (0.55 if _side != 1 else 1.4)
	var go := _over(k) if _side != 1 else smoothstep(0, 1, k)
	var drift := 1 + 0.035 * (1 - exp(-maxf(0, _t - h.start) * 0.22)) * (1.6 if h.tall > 0.55 else 1.0) # the camera creeps nearer
	var pic := h.rect.texture.get_size()
	var tall := size.y * h.tall * drift * (1.35 if ScreenFit.wide else 1.0)
	var wide := tall * pic.x / pic.y
	var most := room * (1.16 if _heroes.size() == 1 or h.tall > 0.55 else 0.86)
	if wide > most:
		tall *= most / wide
		wide = most
	h.rect.size = Vector2(wide, tall)
	h.rect.position = Vector2(part.x + h.at.x * room + h.from.x * room * (1 - go) - wide / 2, h.at.y * size.y * (1.12 if ScreenFit.wide else 1.0) + h.from.y * size.x * (1 - go) - tall)
	h.rect.modulate.a = clampf(k * 3, 0, 1)
	var land := maxf(0, 1 - absf(_t - h.start - 0.42) / 0.14)
	h.look.set_shader_parameter("now", _t)
	h.look.set_shader_parameter("flash", land * 0.35 if _side != 1 else 0.0)
	if _side == 1: # they stand against the burning sky
		h.look.set_shader_parameter("dim", 0.62 - 0.45 * bolt if h.tall < 0.55 else 0.25 - 0.25 * bolt)
		h.look.set_shader_parameter("shade", Color(0.80, 0.62, 0.82, 1))
		h.look.set_shader_parameter("rim", Color(1.0, 0.30, 0.16, 0.9))
	else:
		h.look.set_shader_parameter("shade", Color(1.05, 0.98, 0.90, 1))
		h.look.set_shader_parameter("rim", Color(1.0, 0.86, 0.5, 0.75) if h.team == 0 or _side == 0 else Color(1.0, 0.45, 0.3, 0.75))


func _draw_behind() -> void:
	if _side == 0: # a ring of light bursts from the middle
		var c := Vector2(size.x / 2, size.y * 0.46)
		for i in 3:
			var k := clampf((_t - i * 0.16) / 0.8, 0, 1)
			if k > 0 and k < 1:
				_behind.draw_arc(c, k * size.x * 0.9, 0, TAU, 64, Color(1, 0.95, 0.75, 0.8 * (1 - k)), 16 * (1 - k) + 1, true)
		return
	if _side == 1: # the broken castle on the horizon
		var y := size.y * 0.66
		var w := size.x / 440
		var ink := Color("120a18")
		var line: Array[Vector2] = [Vector2(0, 40), Vector2(30, 28), Vector2(52, 30), Vector2(56, -60), Vector2(50, -66), Vector2(50, -84), Vector2(60, -84), Vector2(60, -74), Vector2(70, -74), Vector2(72, -92), Vector2(82, -70), Vector2(92, -58), Vector2(94, 6), Vector2(128, 2), Vector2(140, -12), Vector2(152, 4), Vector2(168, -2),
			Vector2(170, -118), Vector2(162, -126), Vector2(162, -150), Vector2(174, -150), Vector2(174, -138), Vector2(186, -138), Vector2(190, -164), Vector2(204, -120), Vector2(218, -96), Vector2(228, -100), Vector2(238, -64), Vector2(246, -8), Vector2(280, -4), Vector2(292, -20), Vector2(306, 4), Vector2(340, 0), Vector2(342, -96), Vector2(336, -102), Vector2(336, -118), Vector2(346, -118), Vector2(346, -110), Vector2(358, -104), Vector2(368, -60), Vector2(376, 14), Vector2(410, 26), Vector2(440, 22)]
		var shape := PackedVector2Array()
		for p in line:
			shape.append(Vector2(p.x * w, y + p.y * w))
		shape.append(Vector2(size.x, size.y))
		shape.append(Vector2(0, size.y))
		_behind.draw_colored_polygon(shape, ink)
		for i in 26: # smoke that leans with the wind
			var k := fposmod(_t * 0.09 + i * 0.137, 1.0)
			var x: float = [74.0, 200.0, 352.0][i % 3]
			_behind.draw_circle(Vector2((x + k * 90 + sin(i * 3.0) * 12) * w, y + (-90 - k * 330) * w), (14 + 46 * k) * w, Color(0.06, 0.04, 0.09, 0.30 * (1 - k) * minf(1, k * 6)), true, -1, true)


func _draw_front() -> void:
	match _side:
		0:
			_draw_party()
		1:
			_draw_ash()
			_draw_loss()
		_:
			var k := clampf((_t - 0.5) / 0.35, 0, 1)
			if k > 0 and k < 1: # they meet
				_star(Vector2((_stage().x + _stage().y) / 2, size.y * 0.55), 60 + 260 * k, Color(1, 0.95, 0.8, 1 - k))


func _draw_party() -> void:
	for i in 2: # two blades cross before the name
		var k := clampf((_t - 0.38 - i * 0.12) / 0.26, 0, 1)
		if k <= 0 or k >= 1:
			continue
		var s := 1.0 if i else -1.0
		var a := Vector2(size.x / 2 - s * size.x * 0.75, size.y * 0.12)
		var b := Vector2(size.x / 2 + s * size.x * 0.75, size.y * 0.80)
		var from := a.lerp(b, maxf(0, k * 1.7 - 0.7))
		var to := a.lerp(b, minf(1, k * 1.7))
		var side := (b - a).orthogonal().normalized() * 15 * sin(k * PI)
		var mid := from.lerp(to, 0.6)
		_front.draw_colored_polygon(PackedVector2Array([from, mid + side, to, mid - side]), Color(1, 0.98, 0.86, 0.95))
	if _t < 0.4:
		return
	for i in 70: # coloured paper, first thrown up, then sinking
		var r := fmod(i * 0.6180339, 1.0)
		var q := fmod(i * 0.7548776, 1.0)
		var age := _t - 0.4
		var y := size.y * 0.62 - (420 + 380 * q) * (1 - exp(-age * 2.2)) + age * (46 + 38 * r)
		y = fposmod(y + 30, size.y + 60) - 30 if age > 2 else y
		var x := size.x / 2 + (r - 0.5) * size.x * 1.25 * (1 - exp(-age * 2.4)) + sin(_t * (1.2 + q) + i) * 12
		var turn := _t * (2 + 4 * r) + i
		_front.draw_set_transform(Vector2(x, y), turn, Vector2(1, cos(_t * (3 + 5 * q) + i)))
		_front.draw_rect(Rect2(-4.5, -3, 9, 6), PARTY[i % PARTY.size()])
	_front.draw_set_transform(Vector2.ZERO)
	for i in 9: # glints
		var k := fposmod(_t * 0.55 + i * 0.377, 1.0)
		var at := Vector2(fmod(i * 0.618 + floorf(_t * 0.55 + i * 0.377) * 0.37, 1.0) * size.x, size.y * (0.24 + 0.5 * fmod(i * 0.755, 1.0)))
		_star(at, 13 * sin(k * PI), Color(1, 0.97, 0.8, sin(k * PI)))


func _star(at: Vector2, r: float, color: Color) -> void:
	if r < 0.5:
		return
	var p := PackedVector2Array()
	for i in 8:
		p.append(at + Vector2.from_angle(i * PI / 4) * (r if i % 2 == 0 else r * 0.16))
	_front.draw_colored_polygon(p, color)


func _draw_ash() -> void:
	for i in 60:
		var r := fmod(i * 0.6180339, 1.0)
		var q := fmod(i * 0.7548776, 1.0)
		var hot := i % 4 == 0
		var y := fposmod(q * size.y + _t * (30 + 40 * r) * (-1.3 if hot else 1.0), size.y + 20) - 10
		var x := fposmod(r * size.x + _t * (14 + 16 * q) + sin(_t * 1.3 + i) * 10, size.x + 20) - 10
		_front.draw_circle(Vector2(x, y), 1.2 + 1.6 * q, Color(1, 0.5, 0.2, 0.5 + 0.4 * sin(_t * 6 + i)) if hot else Color(0.75, 0.72, 0.8, 0.45), true, -1, true)


# ---- the card that breaks

## Rings and spokes round the place where it was struck, a little crooked
func _shatter() -> void:
	_hit = Vector2(0.60, 0.36) * CARD - CARD / 2
	_cracks.clear()
	var spokes := 11
	var rings: Array[float] = [0, 42, 104, 190, 420]
	var way: Array[float] = []
	for i in spokes:
		way.append((i + randf_range(-0.28, 0.28)) * TAU / spokes)
	var p: Array[PackedVector2Array] = []
	for k in rings.size():
		var row := PackedVector2Array()
		for i in spokes:
			row.append(_hit + Vector2.from_angle(way[i] + randf_range(-0.09, 0.09) * signi(k)) * rings[k] * randf_range(0.82, 1.2))
		p.append(row)
	var card := PackedVector2Array([-CARD / 2, Vector2(CARD.x, -CARD.y) / 2, CARD / 2, Vector2(-CARD.x, CARD.y) / 2])
	for i in spokes:
		var j := (i + 1) % spokes
		var spoke := PackedVector2Array()
		for k in rings.size():
			spoke.append(p[k][i])
		_cracks.append_array(Geometry2D.intersect_polyline_with_polygon(spoke, card))
		for k in range(1, rings.size() - 1):
			_cracks.append_array(Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([p[k][i], p[k][j]]), card))
		for k in rings.size() - 1:
			var cell := PackedVector2Array([p[k][i], p[k + 1][i], p[k + 1][j], p[k][j]]) if k else PackedVector2Array([_hit, p[1][i], p[1][j]])
			for part in Geometry2D.intersect_polygons(cell, card):
				_piece(part)


func _piece(shape: PackedVector2Array) -> void:
	var mid := Vector2.ZERO
	for q in shape:
		mid += q / shape.size()
	var one := Piece.new()
	one.at = mid
	for q in shape:
		one.shape.append(q - mid)
		one.uv.append(q / CARD + Vector2(0.5, 0.5))
	one.way = (mid - _hit).normalized() * randf_range(40, 190) + Vector2(randf_range(-30, 30), randf_range(-150, -20))
	one.turn = randf_range(-4, 4)
	if not Geometry2D.triangulate_polygon(one.shape).is_empty():
		_pieces.append(one)


func _draw_loss() -> void:
	if not _lost:
		return
	var come := 1 - pow(1 - clampf(_t / 0.35, 0, 1), 3)
	var quake := smoothstep(0.45, BREAK, _t) * (1 if _t < BREAK else 0)
	var mid := Vector2((_stage().x + _stage().y) / 2, size.y * 0.50) + Vector2(0, (1 - come) * -160) + Vector2(sin(_t * 83), cos(_t * 71)) * 4 * quake
	var big := minf(minf(1.2, size.x / 440 * 1.12), size.y * 0.86 / CARD.y) * (1.25 - 0.25 * come)
	if _t < BREAK:
		_front.draw_set_transform(mid, -0.05 - 0.03 * quake, Vector2.ONE * big)
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("1d1226")
		plate.shadow_size = 24
		plate.shadow_color = Color(0, 0, 0, 0.6)
		_front.draw_style_box(plate, Rect2(-CARD / 2, CARD))
	for p in _pieces:
		if _t >= BREAK:
			var age := _t - BREAK
			var at := mid + (p.at + p.way * (1 - exp(-age * 2.5)) * 0.9 + Vector2(0, 620 * age * age)) * big
			if at.y > size.y + 200:
				continue
			_front.draw_set_transform(at, -0.05 + p.turn * age, Vector2(big * cos(minf(age * absf(p.turn) * 0.7, 1.3)), big))
			_draw_piece(p, Vector2.ZERO)
		else:
			_draw_piece(p, p.at)
	if _t < BREAK:
		var far := smoothstep(0.42, 0.52, _t) * 0.35 + smoothstep(0.78, 0.86, _t) * 0.65 # cracks in two leaps
		for line in _cracks:
			var ink := PackedVector2Array()
			for i in line.size():
				if line[i].distance_to(_hit) < 380 * far:
					ink.append(line[i])
				elif i and not ink.is_empty():
					ink.append(ink[-1].lerp(line[i], clampf((380 * far - ink[-1].distance_to(_hit)) / 200, 0, 1)))
					break
			if ink.size() > 1:
				_front.draw_polyline(ink, Color(0.02, 0, 0.04, 0.9), 4.5, true)
				_front.draw_polyline(ink, Color(1, 0.9, 0.85, 0.95), 1.6, true)
	_front.draw_set_transform(Vector2.ZERO)
	for start: float in [0.42, 0.78, BREAK]: # each blow
		var k := (_t - start) / 0.2
		if k > 0 and k < 1:
			_star(mid + _hit * big, (110 if start < BREAK else 320) * (0.4 + k), Color(1, 0.86, 0.75, 1 - k))


## The picture of the hero with its card: night behind it, a gold edge
func _draw_piece(p: Piece, at: Vector2) -> void:
	var shape := PackedVector2Array()
	var pic := PackedVector2Array()
	var night := PackedColorArray()
	var ratio := _lost.get_size().x / _lost.get_size().y / (CARD.x / CARD.y)
	var fit := Vector2(minf(1, ratio), minf(1, 1 / ratio)) * 1.4 # the part of the card the hero covers
	var foot := 0.09 # where the hero's head begins
	for i in p.shape.size():
		shape.append(p.shape[i] + at)
		pic.append(Vector2((p.uv[i].x - 0.5) / fit.x + 0.5, (p.uv[i].y - foot) / fit.y))
		night.append(Color("7a6a96").lerp(Color("2a1c3c"), clampf(p.uv[i].y, 0, 1)))
	_front.draw_polygon(shape, night)
	_front.draw_polygon(shape, PackedColorArray([Color("fff4e8").lerp(Color("8a80a0"), smoothstep(0.4, BREAK, _t))]), pic, _lost)
	for i in shape.size():
		var j := (i + 1) % shape.size()
		var a := p.uv[i]
		var b := p.uv[j]
		var rim := (absf(a.x - b.x) < 0.002 and (a.x < 0.01 or a.x > 0.99)) or (absf(a.y - b.y) < 0.002 and (a.y < 0.01 or a.y > 0.99))
		if rim:
			_front.draw_line(shape[i], shape[j], Color("e6bf62"), 7, true)
		elif _t >= BREAK:
			_front.draw_line(shape[i], shape[j], Color(0.9, 0.85, 1, 0.55), 1.2, true)
