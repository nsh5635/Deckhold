class_name CardView
extends Control
## One card of the fan: its face, and over it how long it still rests or that the mana is short.

const SIZE := Vector2(84, 118)
var _face: Texture2D
var _part: float
var _left: int
var _poor: bool


func _init(face: Texture2D) -> void:
	_face = face
	size = SIZE
	pivot_offset = SIZE * Vector2(0.5, 0.4)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_state(part: float, left: int, poor: bool) -> void:
	if is_equal_approx(part, _part) and left == _left and poor == _poor:
		return
	_part = part
	_left = left
	_poor = poor
	queue_redraw()


func _draw() -> void:
	draw_style_box(Style.box(Color(0, 0, 0, 0.3), 8), Rect2(Vector2(0, 3), SIZE))
	draw_texture_rect(_face, Rect2(Vector2.ZERO, SIZE), false)
	var night := Color("140b18")
	if _left > 0:
		draw_style_box(Style.box(Color(night, 0.44), 7), Rect2(Vector2.ZERO, SIZE))
		_pie(_part, Color(night, 0.62))
		var w := Style.BOLD.get_string_size(str(_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		var at := Vector2((SIZE.x - w) / 2, 58)
		draw_string_outline(Style.BOLD, at, str(_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 5, Color(0, 0, 0, 0.5))
		draw_string(Style.BOLD, at, str(_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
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
