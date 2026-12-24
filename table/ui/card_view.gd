class_name CardView
extends Control
## One card of the fan: its face, and over it how long it still rests or that the mana is short.

const SIZE := Vector2(110, 154)
var _face: Texture2D
var _part: float
var _left: int
var _poor: bool
var _gift: int
var _bonus: bool


func _init(face: Texture2D, bonus: bool) -> void:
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
	if _bonus and not _gift: # a golden edge
		draw_style_box(Style.box(Color("ffc83c", 0.35), 11), Rect2(Vector2(-5, -5), SIZE + Vector2(10, 10)))
		draw_style_box(Style.box(Color("ffd25a"), 9), Rect2(Vector2(-2, -2), SIZE + Vector2(4, 4)))
	if _gift: # drawn from the middle land
		draw_style_box(Style.box(Color("ffd35a", 0.4), 12), Rect2(Vector2(-6, -6), SIZE + Vector2(12, 12)))
		draw_style_box(Style.box(Color("ffe9a0", 0.9), 9), Rect2(Vector2(-2, -2), SIZE + Vector2(4, 4)))
	draw_style_box(Style.box(Color(0, 0, 0, 0.3), 8), Rect2(Vector2(0, 3), SIZE))
	draw_texture_rect(_face, Rect2(Vector2.ZERO, SIZE), false)
	if _bonus:
		draw_style_box(Style.box(Color("b8860b"), 6, Color("fff0b0"), 1), Rect2(30, 92, 50, 17))
		draw_string(Style.BOLD, Vector2(55 - Style.BOLD.get_string_size("보너스", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2, 105), "보너스", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	if _gift:
		draw_style_box(Style.box(Color("c2410c"), 8, Color("ffe08a"), 1), Rect2(30, -5, 30, 23))
		draw_string(Style.BOLD, Vector2(36, 12.5), "-%d" % _gift, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
	var night := Color("140b18")
	if _left > 0:
		draw_style_box(Style.box(Color(night, 0.44), 7), Rect2(Vector2.ZERO, SIZE))
		_pie(_part, Color(night, 0.62))
		var w := Style.BOLD.get_string_size(str(_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		var at := Vector2((SIZE.x - w) / 2, 78)
		draw_string_outline(Style.BOLD, at, str(_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 6, Color(0, 0, 0, 0.5))
		draw_string(Style.BOLD, at, str(_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 36)
	elif _poor:
		draw_style_box(Style.box(Color(night, 0.46), 7), Rect2(Vector2.ZERO, SIZE))


## The rest that is left, as a clock hand sweeping over the card
func _pie(part: float, color: Color) -> void:
	var c := SIZE / 2
	var points := PackedVector2Array([c])
	var turn := part * TAU
	var stops: Array[float] = [0.0]
	for corner: Vector2 in [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		stops.append(fposmod(atan2(corner.x * c.x, -corner.y * c.y), TAU))
	for s in stops:
		if s < turn:
			points.append(_edge(s))
	points.append(_edge(turn))
	if points.size() >= 3 and turn > 0.01:
		draw_colored_polygon(points, color)


func _edge(a: float) -> Vector2:
	var way := Vector2(sin(a), -cos(a))
	var k := minf(SIZE.x / 2 / maxf(absf(way.x), 0.0001), SIZE.y / 2 / maxf(absf(way.y), 0.0001))
	return SIZE / 2 + way * k * 0.985
