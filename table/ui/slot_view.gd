class_name SlotView
extends Control
## A land or an enchantment, in the row above the fan.

var card: CardDef
var _small: String
var _color: Color
var _part: float
var _poor: bool
var _on: bool


func _init(c: CardDef, small: String) -> void:
	card = c
	_small = small
	_color = Style.LAND[c.land] if c.land else Shapes.TRIBE_DARK[c.tribe]
	mouse_filter = MOUSE_FILTER_IGNORE


func show_state(part: float, poor: bool, on: bool) -> void:
	if is_equal_approx(part, _part) and poor == _poor and on == _on:
		return
	_part = part
	_poor = poor
	_on = on
	queue_redraw()


func _draw() -> void:
	var edge := Color("7fffcf") if _on else Color("eadcb8")
	draw_style_box(Style.box(_color, 9, edge, 2), Rect2(Vector2.ZERO, size))
	_line(_small, 11, 17, Style.TEXT, 0.9)
	_line(card.name, 13, 34, Style.BOLD, 1)
	if _part > 0:
		var high := (size.y - 4) * _part
		draw_style_box(Style.box(Color(Color("140b18"), 0.72), 6), Rect2(2, size.y - 2 - high, size.x - 4, high))
	elif _poor:
		draw_style_box(Style.box(Color(Color("140b18"), 0.4), 8), Rect2(Vector2.ONE, size - Vector2(2, 2)))


func _line(text: String, px: int, y: float, font: Font, strong: float) -> void:
	while px > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 7:
		px -= 1
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2((size.x - w) / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, strong))
