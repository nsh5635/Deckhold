class_name SlotView
extends Control
## A land, a spell or an enchantment, in the row above the fan: its picture, its name and what it costs.

var card: CardDef
var _small: String
var _color: Color
var _part: float
var _poor: bool
var _on: bool
var _picture: Texture2D


func _init(c: CardDef, small: String) -> void:
	card = c
	_small = small
	_color = Style.LAND[c.land] if c.land else Color("8a3b1e") if c.spell and not c.aura else Shapes.TRIBE_DARK[c.tribe]
	_picture = CardFaces.picture(c.id)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_state(part: float, poor: bool, on: bool) -> void:
	if is_equal_approx(part, _part) and poor == _poor and on == _on:
		return
	_part = part
	_poor = poor
	_on = on
	queue_redraw()


func _draw() -> void:
	var edge := Color("7fffcf") if _on else Color("d9b765")
	if _on:
		draw_style_box(Style.box(Color(edge, 0.35), 11), Rect2(Vector2(-3, -3), size + Vector2(6, 6)))
	draw_style_box(Style.box(_color, 9), Rect2(Vector2.ZERO, size))
	var inner := Rect2(2, 2, size.x - 4, size.y - 4)
	if _picture:
		var s := _picture.get_size()
		var high := s.x * inner.size.y / inner.size.x
		var from := Rect2(0, (s.y - high) / 2, s.x, high) if high <= s.y else Rect2((s.x - s.y * s.x / high) / 2, 0, s.y * s.x / high, s.y)
		draw_texture_rect_region(_picture, inner, from)
	draw_polygon(PackedVector2Array([Vector2(2, size.y - 32), Vector2(size.x - 2, size.y - 32), Vector2(size.x - 2, size.y - 2), Vector2(2, size.y - 2)]),
		PackedColorArray([Color("140b18", 0), Color("140b18", 0), Color("140b18", 0.92), Color("140b18", 0.92)]))
	draw_style_box(Style.box(Color.TRANSPARENT, 9, edge, 2), Rect2(Vector2.ZERO, size))
	_name()
	if _small:
		var w := Style.BOLD.get_string_size(_small, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 9
		draw_style_box(Style.box(Color("1d4f9e"), 7, Color("ecc566"), 1), Rect2(-2, -4, maxf(w, 17), 17))
		draw_string(Style.BOLD, Vector2(-2 + (maxf(w, 17) - w + 9) / 2, 9), _small, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	if _part > 0:
		var tall := (size.y - 4) * _part
		draw_style_box(Style.box(Color(Color("140b18"), 0.72), 6), Rect2(2, size.y - 2 - tall, size.x - 4, tall))
	elif _poor:
		draw_style_box(Style.box(Color(Color("140b18"), 0.45), 8), Rect2(Vector2.ONE, size - Vector2(2, 2)))


## One line, or two when the name has two words
func _name() -> void:
	var lines := [card.name]
	if Style.BOLD.get_string_size(card.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > size.x - 6 and card.name.contains(" "):
		var cut := card.name.rfind(" ")
		lines = [card.name.left(cut), card.name.substr(cut + 1)]
	for i in lines.size():
		_line(lines[i], 12, size.y - 7 - (lines.size() - 1 - i) * 13)


func _line(text: String, px: int, y: float) -> void:
	while px > 9 and Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 6:
		px -= 1
	var at := Vector2((size.x - Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) / 2, y)
	draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color("140b18", 0.8))
	draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
