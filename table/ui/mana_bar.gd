class_name ManaBar
extends Control
## The mana as a large number and ten thin strokes. A new one flashes; what the chosen card costs is white.

const LEFT := 42.0
const TAG := 80.0
const HIGH := 10.0
var _mana: float = -1
var _whole := -1
var _need: int
var _flow: float = 1 ## how many times faster it fills now
var _pop: float
var _flash: Array[float] = []
var _more: int ## how many percent faster the lands make it
var _more_pop: float


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_flash.resize(10)
	_flash.fill(0)


## need: what the chosen card costs, 0 for nothing
func show_mana(v: float, need: int, dt: float, flow: float = 1, more: int = 0) -> void:
	if more != _more:
		_more_pop = 1
		_more = more
	_more_pop *= exp(-2.5 * dt)
	var whole := floori(v + 0.0001)
	if _whole >= 0 and whole > _whole:
		for i in range(_whole, mini(whole, 10)):
			_flash[i] = 1
		_pop = 1
	_whole = whole
	for i in 10:
		_flash[i] *= exp(-2.6 * dt) if i < whole else 0.0
		if flow > 1 and i < whole: # it pours in: light runs along the strokes
			_flash[i] = maxf(_flash[i], 0.6 * maxf(0, sin(Time.get_ticks_msec() * 0.004 * flow - i * 0.7)))
	_pop *= exp(-5 * dt)
	_flow = flow
	_mana = v
	_need = need
	queue_redraw()


func _draw() -> void:
	var mid := size.y / 2
	var enough := _whole >= _need
	Style.write(self, str(maxi(0, _whole)), Vector2(17, mid), 31 + roundi(_pop * 5), Style.SKY.lerp(Color.WHITE, 1 - _pop))
	var wide := (size.x - LEFT - TAG) / 10
	if _flow > 1: # the whole bar glows, golden when it is three times
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		var ink := Style.SAND if _flow > 2 else Style.SKY
		var all := Rect2(LEFT - 6, mid - HIGH / 2 - 6, wide * 10 + 9, HIGH + 12)
		for g in 3:
			draw_style_box(Style.box(Color(ink, (0.1 + 0.1 * beat)), HIGH + g * 3), all.grow(g * 3))
		draw_style_box(Style.box(Color.TRANSPARENT, HIGH, Color(ink, 0.55 + 0.45 * beat), 2), all)
	for i in 10:
		var r := Rect2(LEFT + i * wide, mid - HIGH / 2, wide - 3, HIGH)
		var full := clampf(_mana - i, 0, 1)
		draw_style_box(Style.box(Style.FAINT if enough or i >= _need else Color(Style.CORAL, 0.38), HIGH / 2), r)
		if full < 0.12:
			continue
		var spent := enough and i < _whole and i >= _whole - _need # these go when the card is laid
		var color := (Color("d5ecff") if spent else Style.SKY) if full >= 1 else Color(Style.SKY, 0.5)
		var light := _flash[i]
		if light > 0.03:
			for g in 3:
				draw_style_box(Style.box(Color(Style.SKY, 0.2 * light), HIGH), r.grow(2 + g * 2.5))
		var bar := r
		bar.size.x *= full
		draw_style_box(Style.box(color.lerp(Color.WHITE, light), HIGH / 2), bar.grow(light * 1.2))
	_draw_tag(mid)


## What the lands add, at the right end: it lights up when a land is won or lost
func _draw_tag(mid: float) -> void:
	var color := (Style.MINT if _more else Color(1, 1, 1, 0.45)).lerp(Color.WHITE, _more_pop)
	var px := 15 + roundi(_more_pop * 3)
	var text := "+%d%%" % _more
	Style.write(self, text, Vector2(size.x, mid), px, color, 1)
	Style.icon(self, "land", Vector2(size.x - Style.wide(text, px) - 13, mid), 19, color)
