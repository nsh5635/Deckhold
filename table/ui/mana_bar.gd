class_name ManaBar
extends Control
## The mana: a blue ball in which the next one rises, with their number, and ten strokes. A new one bursts into light
## and "+1" flies up; what the chosen card costs is white, and what it still lacks beats.

const LEFT := 54.0
const TAG := 74.0
const HIGH := 17.0
const BALL := 22.0
const DEEP := Color("0a2140")
const BLUE := Color("2f8bff")
const PALE := Color("a9e2ff")
const RISE := 0.9 ## seconds that "+1" flies
var _mana: float = -1
var _whole := -1
var _need: int
var _flow: float = 1 ## how many times faster it fills now
var _pop: float
var _flash: Array[float] = []
var _more: int ## how many percent faster the lands make it
var _more_pop: float
var _t: float
var _risen := 9.0 ## seconds since the last new one


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_flash.resize(10)
	_flash.fill(0)


## need: what the chosen card costs, 0 for nothing
func show_mana(v: float, need: int, dt: float, flow: float = 1, more: int = 0) -> void:
	_t += dt
	_risen += dt
	if more != _more:
		_more_pop = 1
		_more = more
	_more_pop *= exp(-2.5 * dt)
	var whole := floori(v + 0.0001)
	if _whole >= 0 and whole > _whole:
		for i in range(_whole, mini(whole, 10)):
			_flash[i] = 1
		_pop = 1
		_risen = 0
	_whole = whole
	for i in 10:
		_flash[i] *= exp(-2.2 * dt) if i < whole else 0.0
		if flow > 1 and i < whole: # it pours in: light runs along the strokes
			_flash[i] = maxf(_flash[i], 0.6 * maxf(0, sin(Time.get_ticks_msec() * 0.004 * flow - i * 0.7)))
	_pop *= exp(-4 * dt)
	_flow = flow
	_mana = v
	_need = need
	queue_redraw()


func _cell(i: int) -> Rect2:
	var wide := (size.x - LEFT - TAG) / 10
	return Rect2(LEFT + i * wide, size.y / 2 - HIGH / 2, wide - 2.5, HIGH)


func _draw() -> void:
	var mid := size.y / 2
	var enough := _whole >= _need
	var full := _whole >= 10
	var beat := 0.5 + 0.5 * sin(_t * 7)
	var all := _cell(0).merge(_cell(9)).grow(4)
	if _flow > 1 or full: # the whole bar glows, golden when it is three times or can hold no more
		var ink := Style.SAND if _flow > 2 or full else Style.SKY
		for g in 3:
			draw_style_box(Style.box(Color(ink, 0.1 + 0.1 * beat), HIGH / 2 + 4 + g * 3), all.grow(g * 3))
	draw_style_box(Style.box(Color("060b16"), HIGH / 2 + 3, Color(Style.SAND, 0.55 + (0.4 * beat if full else 0.0)), 2), all.grow(1))
	for i in 10:
		_draw_cell(i, enough, beat)
	_draw_ball(Vector2(BALL, mid), clampf(_mana - _whole, 0, 1) if not full else 1.0)
	if _risen < RISE and not full:
		var k := _risen / RISE
		var c := _cell(clampi(_whole - 1, 0, 9)).get_center()
		Style.write(self, "+1", c - Vector2(0, 14 + 24 * k), 22, Color(PALE, 1 - k * k), 0.5, 1)
	_draw_tag(mid)


func _draw_cell(i: int, enough: bool, beat: float) -> void:
	var r := _cell(i)
	var part := clampf(_mana - i, 0, 1)
	var lacks := not enough and i < _need and part < 1
	draw_style_box(Style.box(Color(BLUE, 0.2 + 0.2 * beat) if lacks else Color(1, 1, 1, 0.07), 5, Color(PALE, 0.5 + 0.5 * beat) if lacks else Color.TRANSPARENT, 1), r)
	if part <= 0.02:
		return
	var spent := enough and i < _whole and i >= _whole - _need # these go when the card is laid
	var light := _flash[i]
	if light > 0.03:
		for g in 4:
			draw_style_box(Style.box(Color(Style.SKY, 0.26 * light), 8 + g * 2), r.grow(3 + g * 3))
	var bar := Rect2(r.position, Vector2(r.size.x * part, r.size.y))
	var whole := part >= 1
	var color := Color("e4f5ff") if spent else BLUE if whole else Color("4aa4ff")
	draw_style_box(Style.box(color.lerp(Color.WHITE, light), minf(5, bar.size.x / 2)), bar.grow(light * 1.5))
	draw_style_box(Style.box(Color(1, 1, 1, 0.5 if spent else 0.34), 3), Rect2(bar.position + Vector2(2, 2), Vector2(maxf(0, bar.size.x - 4), 4)))
	if not whole: # its edge is a light that moves
		var edge := Vector2(bar.end.x, bar.get_center().y)
		Goth.light(self, edge, 15 + 4 * beat, 0.9, PALE)
		draw_line(edge - Vector2(0, HIGH / 2 - 1), edge + Vector2(0, HIGH / 2 - 1), Color.WHITE, 2.5)


## The number, and the next one rising behind it like water
func _draw_ball(c: Vector2, part: float) -> void:
	var r := BALL * (1 + 0.22 * _pop)
	Goth.light(self, c, r * (1.9 + _pop), 0.35 + 0.65 * _pop, Style.SKY)
	draw_circle(c, r, Style.SAND, true, -1, true)
	draw_circle(c, r - 2.5, DEEP, true, -1, true)
	var inner := r - 3.5
	var level := c.y + inner * (1 - 2 * part)
	var water := PackedVector2Array()
	for i in 25: # the upper line in small waves, the rest along the ball
		var x := lerpf(-inner, inner, i / 24.0)
		var arc := sqrt(maxf(0, inner * inner - x * x))
		water.append(c + Vector2(x, clampf(level - c.y + sin(x * 0.35 + _t * 5) * 1.4, -arc, arc)))
	for i in 25:
		var x := lerpf(inner, -inner, i / 24.0)
		water.append(c + Vector2(x, sqrt(maxf(0, inner * inner - x * x)) + 0.01))
	if part > 0.03 and not Geometry2D.triangulate_polygon(water).is_empty():
		draw_colored_polygon(water, BLUE.lerp(Color.WHITE, 0.55 * _pop))
	draw_arc(c, inner - 3, PI * 1.1, PI * 1.55, 12, Color(1, 1, 1, 0.55), 2.5, true)
	Style.write(self, str(maxi(0, _whole)), c, 28 + roundi(_pop * 8), Color.WHITE, 0.5, 1.6)


## What the lands add, at the right end: it lights up when a land is won or lost
func _draw_tag(mid: float) -> void:
	var color := (Style.MINT if _more else Color(1, 1, 1, 0.45)).lerp(Color.WHITE, _more_pop)
	var px := 15 + roundi(_more_pop * 3)
	var text := "+%d%%" % _more
	Style.write(self, text, Vector2(size.x, mid), px, color, 1)
	Style.icon(self, "land", Vector2(size.x - Style.wide(text, px) - 13, mid), 19, color)
