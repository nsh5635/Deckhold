class_name SlotView
extends Control
## A land, a spell or an enchantment, in the row above the fan: its picture, what it costs, its name below.

const RIM: Array[Color] = [Color.WHITE, Color("5fb0ff"), Color("b860ff"), Color("ffc63a")]
var card: CardDef
var _small: String
var _part: float
var _poor: bool
var _on: bool
var _gone: bool ## used up: only its place is left
var _stars: int ## of its level
var _picture: Texture2D
var _lines: PackedStringArray
var _up: float ## how far it has come forward to be seen
var _word: String
var _t: float


func _init(c: CardDef, small: String, stars: int = 0) -> void:
	_stars = stars
	card = c
	_small = small
	_picture = CardFaces.picture(c.id)
	var called := Words.of(c.name)
	if c.land: # "보랏빛 늪" is known by its last word, a French or Spanish one by its first
		_lines = [called.get_slice(" ", 0 if Words.now in ["fr", "es"] else called.get_slice_count(" ") - 1)]
	else:
		_lines = Words.two(called) if called.length() > 5 else PackedStringArray([called])
	if called.length() > 5 and Words.now in Words.UNSPACED:
		var cut := Words.cut(called)
		_lines = [called.substr(cut)] if c.land else [called.left(cut), called.substr(cut)]
	mouse_filter = MOUSE_FILTER_IGNORE


func show_state(part: float, poor: bool, on: bool, gone := false) -> void:
	if gone == _gone and is_equal_approx(part, _part) and poor == _poor and on == _on:
		return
	_part = part
	_poor = poor
	_on = on
	_gone = gone
	queue_redraw()


## It would do much now: it comes forward and glows. word: why, "" for nothing. Gives back how far it has come, 0 to 1
func call_(dt: float, on: bool, word: String) -> float:
	if on and not _up:
		_t = 0
		_word = word
	if on and word:
		_word = word
	_up = move_toward(_up, 1.0 if on else 0.0, dt * 5)
	if _up > 0 or on:
		_t += dt
		queue_redraw()
	return smoothstep(0, 1, _up)


func _draw() -> void:
	if _up > 0:
		_draw_call()
	var r := Rect2(0, 0, size.x, minf(size.x, 48))
	if _gone:
		draw_style_box(Style.box(Color(0, 0, 0, 0.28), 11, Color(1, 1, 1, 0.10), 1), r)
		return
	var ready := _part <= 0 and not _poor
	if _on:
		draw_style_box(Style.box(Style.SKY, 13), r.grow(2.5))
	if _picture:
		Style.picture(self, _picture, r, 11, Color.WHITE if ready else Color(0.5, 0.5, 0.56))
	var grade := Packs.grade_of(card.id)
	if grade: # a rim in the colour of its grade
		draw_style_box(Style.box(Color.TRANSPARENT, 11, Color(RIM[grade], 1.0 if ready else 0.55), 2 + (1 if grade == Packs.LEGEND else 0)), r)
	if _part > 0: # what is left of its rest runs down
		Style.low(self, r, 11, _part, Color(Style.COAL, 0.62))
	Goth.stars(self, Vector2(size.x / 2, r.end.y - 4), _stars, 3.6)
	if _small:
		var text := Words.of("마나 %s") % _small # the bare number was taken for how often it can be used
		var px := Style.fit(text, 12, size.x - 10)
		var tag := Rect2(0, 0, Style.wide(text, px) + 10, 17)
		draw_style_box(Style.box(Color("1f4f9e") if ready else Color("26344c"), 7, Color("8fc2ff", 0.9 if ready else 0.4), 1), tag)
		Style.write(self, text, tag.get_center(), px, Color.WHITE if ready else Style.SOFT)
	for i in _lines.size():
		var px := 12
		while px > 8 and Style.wide(_lines[i], px, Style.TEXT) > size.x + 3:
			px -= 1
		Style.write(self, _lines[i], Vector2(size.x / 2, r.end.y + 11 + i * 12), px, Color(1, 1, 1, 0.86 if ready else 0.5), 0.5, 0, Style.TEXT)


## Light behind it, a gold edge that beats, and a short word above
func _draw_call() -> void:
	var r := Rect2(0, 0, size.x, minf(size.x, 48))
	var beat := 0.5 + 0.5 * sin(_t * 7)
	var k := smoothstep(0, 1, _up)
	Goth.light(self, r.get_center(), r.size.x * (1.35 + 0.2 * beat), (0.75 + 0.25 * beat) * k)
	for i in 3:
		draw_style_box(Style.box(Color(Goth.LIGHT, (0.55 - 0.15 * i) * k), 13 + i * 3), r.grow(3 + i * (2.5 + 1.5 * beat)))
	draw_style_box(Style.box(Color("fff6c8", k), 13), r.grow(2.5))
	if not _word:
		return
	var px := 13
	var wide := Style.wide(_word, px) + 18
	var left := clampf(r.get_center().x - wide / 2, 8 - position.x, maxf(8 - position.x, get_parent_area_size().x - position.x - wide - 8))
	var b := Rect2(left, -30 - 2 * beat, wide, 22)
	draw_style_box(Style.box(Color("ffe9a6", k), 10), b)
	draw_colored_polygon(PackedVector2Array([Vector2(r.get_center().x - 6, b.end.y - 1), Vector2(r.get_center().x + 6, b.end.y - 1), Vector2(r.get_center().x, b.end.y + 6)]), Color("ffe9a6", k))
	Style.write(self, _word, b.get_center(), px, Color(Goth.INK, k))
