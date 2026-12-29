class_name CardView
extends Control
## One card of the fan: its face, and over it how long it still rests or that the mana is short.

const SIZE := Vector2(110, 154)
const SPENT := -1 ## instead of seconds: it does not come back in this match
const CORNER := 12.0
var _face: Texture2D
var lit: bool: ## the one in the middle
	set(v):
		if v != lit:
			lit = v
			queue_redraw()
var _part: float
var _left: int
var _poor: bool
var _gift: int
var _bonus: bool
var _stars: int ## of its level


func _init(face: Texture2D, bonus: bool, stars: int = 0) -> void:
	_stars = stars
	_face = face
	_bonus = bonus
	size = SIZE
	pivot_offset = SIZE * Vector2(0.5, 0.4)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_state(part: float, left: int, poor: bool, gift: int) -> void:
	if is_equal_approx(part, _part) and left == _left and poor == _poor and gift == _gift:
		return
	_part = part
	_left = left
	_poor = poor
	_gift = gift
	queue_redraw()


func _draw() -> void:
	var all := Rect2(Vector2.ZERO, SIZE)
	draw_style_box(Style.box(Color(0, 0, 0, 0.16), CORNER + 4), Rect2(Vector2(-4, 1), SIZE + Vector2(8, 9)))
	draw_style_box(Style.box(Color(0, 0, 0, 0.22), CORNER + 2), Rect2(Vector2(-2, 1), SIZE + Vector2(4, 5)))
	if _bonus or _gift: # an edge of light: this match only, or drawn from the middle land
		draw_style_box(Style.box(Color(Style.SAND, 0.3), CORNER + 5), all.grow(5))
		draw_style_box(Style.box(Style.SAND, CORNER + 2), all.grow(2))
	elif lit:
		draw_style_box(Style.box(Style.SKY, CORNER + 1.6), all.grow(1.6))
	draw_texture_rect(_face, all, false)
	Goth.stars(self, Vector2(SIZE.x / 2, SIZE.y - 5), _stars, 6.5)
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
	elif _poor:
		draw_style_box(Style.box(Color(Style.COAL, 0.5), CORNER), all)

