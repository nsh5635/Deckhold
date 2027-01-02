class_name CardView
extends Control
## One card of the fan: its face, and over it how long it still rests or that the mana is short.

const SIZE := Vector2(110, 154)
const SPENT := -1 ## instead of seconds: it does not come back in this match
const CORNER := 12.0
const SHINE := 0.7 ## seconds of light when the mana is there
var _face: Texture2D
var lit: bool: ## the one in the middle
	set(v):
		if v != lit:
			lit = v
			queue_redraw()
var facts: Array = [] ## what it costs and, of a unit, its attack and health; told in words on the one in the middle
var _part: float
var _left: int
var _lack: float ## mana that is still missing
var _cost: float
var _rich_at := -9999 ## when there was enough at last, in thousandths of a second
var _gift: int
var _bonus: bool
var _stars: int ## of its level
var _up: float ## how far it glows, because it is recommended
var _word: String
var _beat: float


func _init(face: Texture2D, bonus: bool, stars: int = 0) -> void:
	_stars = stars
	_face = face
	_bonus = bonus
	size = SIZE
	pivot_offset = SIZE * Vector2(0.5, 0.4)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Recommended: light round it and a few words above
func call_(dt: float, on: bool, word: String) -> void:
	if not on and not _up:
		return
	_up = move_toward(_up, 1.0 if on else 0.0, dt * 5)
	_word = word if on else _word
	_beat += dt
	queue_redraw()


func _draw_call(all: Rect2) -> void:
	var beat := 0.5 + 0.5 * sin(_beat * 6)
	Goth.light(self, all.get_center(), SIZE.y * (0.95 + 0.1 * beat), (0.7 + 0.3 * beat) * _up)
	for i in 3:
		draw_style_box(Style.box(Color(Goth.LIGHT, (0.55 - 0.15 * i) * _up), CORNER + 2 + i * 3), all.grow(3 + i * (2.5 + 1.5 * beat)))


func _draw_word() -> void:
	var px := Style.fit(_word, 15, 190)
	var wide := Style.wide(_word, px) + 22
	var b := Rect2(SIZE.x / 2 - wide / 2, -31, wide, 25)
	draw_style_box(Style.box(Color("ffe9a6", _up), 11), b)
	draw_colored_polygon(PackedVector2Array([Vector2(SIZE.x / 2 - 7, b.end.y - 1), Vector2(SIZE.x / 2 + 7, b.end.y - 1), Vector2(SIZE.x / 2, b.end.y + 7)]), Color("ffe9a6", _up))
	Style.write(self, _word, b.get_center(), px, Color(Goth.INK, _up))


## lack: how much mana is still missing of cost
func show_state(part: float, left: int, lack: float, cost: float, gift: int) -> void:
	lack = snappedf(maxf(0, lack), 0.02)
	if _lack > 0 and not lack and not left:
		_rich_at = Time.get_ticks_msec()
	var shines := lit and Time.get_ticks_msec() - _rich_at < SHINE * 1000 + 100
	if is_equal_approx(part, _part) and left == _left and is_equal_approx(lack, _lack) and gift == _gift and not shines:
		return
	_part = part
	_left = left
	_lack = lack
	_cost = cost
	_gift = gift
	queue_redraw()


func _draw() -> void:
	var all := Rect2(Vector2.ZERO, SIZE)
	if _up > 0:
		_draw_call(all)
	draw_style_box(Style.box(Color(0, 0, 0, 0.16), CORNER + 4), Rect2(Vector2(-4, 1), SIZE + Vector2(8, 9)))
	draw_style_box(Style.box(Color(0, 0, 0, 0.22), CORNER + 2), Rect2(Vector2(-2, 1), SIZE + Vector2(4, 5)))
	if _bonus or _gift: # an edge of light: this match only, or drawn from the middle land
		draw_style_box(Style.box(Color(Style.SAND, 0.3), CORNER + 5), all.grow(5))
		draw_style_box(Style.box(Style.SAND, CORNER + 2), all.grow(2))
	elif lit:
		draw_style_box(Style.box(Style.SKY, CORNER + 1.6), all.grow(1.6))
	draw_texture_rect(_face, all, false)
	Goth.stars(self, Vector2(SIZE.x / 2, SIZE.y - 5), _stars, 6.5)
	if lit and facts:
		_draw_tags()
	if _bonus:
		draw_style_box(Style.box(Style.SAND, 8), Rect2(56, 7, 47, 17))
		Style.write(self, "보너스", Vector2(79.5, 15.5), Style.fit("보너스", 12, 42), Style.DEEP)
	if _gift:
		draw_style_box(Style.box(Style.SAND, 11), Rect2(30, -7, 34, 23))
		Style.write(self, "-%d" % _gift, Vector2(47, 4.5), 17, Style.DEEP)
	if _left == SPENT:
		draw_style_box(Style.box(Color(Style.COAL, 0.72), CORNER), all)
		Style.write(self, "소환함", Vector2(SIZE.x / 2, 66), Style.fit("소환함", 20, SIZE.x - 16), Style.SAND, 0.5, 1)
	elif _left > 0:
		draw_style_box(Style.box(Color(Style.COAL, 0.5), CORNER), all)
		Style.low(self, all, CORNER, _part, Color(Style.COAL, 0.45))
		Style.write(self, str(_left), Vector2(SIZE.x / 2, 62), 34, Style.INK, 0.5, 1)
	elif _lack > 0: # it fills with mana from below
		var full := clampf(1 - _lack / maxf(1, _cost), 0, 1)
		draw_style_box(Style.box(Color(Style.COAL, 0.5), CORNER), all)
		Style.low(self, all, CORNER, full, Color(ManaBar.BLUE, 0.36))
		if lit:
			draw_rect(Rect2(3, SIZE.y * (1 - full), SIZE.x - 6, 2), Color(ManaBar.PALE, 0.9))
			var text := Words.of("마나 %d 더") % ceili(_lack)
			var px := Style.fit(text, 19, SIZE.x - 18)
			var wide := Style.wide(text, px) + 16
			draw_style_box(Style.box(Color("0a2140", 0.94), 13, Style.SKY, 2), Rect2(SIZE.x / 2 - wide / 2, 50, wide, 29))
			Style.write(self, text, Vector2(SIZE.x / 2, 65), px, Color.WHITE)
	var since := (Time.get_ticks_msec() - _rich_at) / 1000.0 / SHINE
	if lit and since < 1 and not _lack and not _left:
		for i in 3:
			draw_style_box(Style.box(Color.TRANSPARENT, CORNER + 3 + i * 5 * since, Color(ManaBar.PALE, (1 - since) * (0.9 - 0.25 * i)), 4), all.grow(3 + i * 7 * since))
	if _up > 0 and _word:
		_draw_word()



func _draw_tags() -> void:
	_tag("mana", "마나", facts[0], -47 if _wide("마나", facts[0]) < 90 else -60, 1, Color("1d4f9e"), Color("081a3c"))
	if facts.size() < 3:
		return
	var left := _wide("공격", facts[1])
	var right := _wide("체력", facts[2])
	var out := maxf(17, (left + right + 8 - SIZE.x) / 2) # they never touch
	_tag("attack", "공격", facts[1], -out, SIZE.y - 27, Color("4a4038"), Color("17110d"))
	_tag("health", "체력", facts[2], SIZE.x + out - right, SIZE.y - 27, Color("8a1f26"), Color("300508"))


static func _wide(word: String, n: int) -> float:
	return 41 + Style.wide(word, 11, Goth.SERIF) + Style.wide(str(n), 17, Goth.SERIF)


## An emblem, a word and its number on a small plate edged with gold
func _tag(what: String, word: String, n: int, x: float, y: float, above: Color, below: Color) -> void:
	var r := Rect2(x, y, _wide(word, n), 25)
	var c := r.get_center().y
	Goth.plate(self, r, above, below)
	Goth.ware(self, Goth.art("tag_" + what), Rect2(x - 4, c - 15, 30, 30))
	Goth.serif(self, word, Vector2(x + 24, c), 11, Goth.PALE, 0)
	Goth.serif(self, str(n), Vector2(r.end.x - 8, c), 17, Color("ffe9b0"), 1)
