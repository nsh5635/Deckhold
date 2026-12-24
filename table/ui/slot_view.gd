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
var _split: bool ## the name takes two lines


func _init(c: CardDef, small: String) -> void:
	card = c
	_small = small
	_color = Style.LAND[c.land] if c.land else Color("8a3b1e") if c.spell and not c.aura else Shapes.TRIBE_DARK[c.tribe]
	_picture = CardFaces.picture(c.id)
	_split = c.name.contains(" ") and c.name.length() > 5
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
	var all := Rect2(Vector2.ZERO, size)
	if _on:
		draw_style_box(Style.box(Color("7fffcf", 0.45), 11), all.grow(4))
	draw_style_box(Style.box(Color(0, 0, 0, 0.45), 8), Rect2(Vector2(0, 3), size))
	draw_style_box(Style.box(Color("3a2a26"), 8, Color("7fffcf") if _on else Color("d9b765"), 1), all) # the same card as in the wheel, only small
	draw_style_box(Style.box(Color("ecdfbd"), 5), all.grow(-3))
	var window := Rect2(5, 5, size.x - 10, size.y - 32)
	draw_style_box(Style.box(_color, 4), window)
	if _picture:
		var s := _picture.get_size()
		var part := s.x * window.size.y / window.size.x
		var from := Rect2(0, (s.y - part) / 2, s.x, part) if part <= s.y else Rect2((s.x - s.y * s.x / part) / 2, 0, s.y * s.x / part, s.y)
		draw_texture_rect_region(_picture, window, from)
	draw_style_box(Style.box(Color.TRANSPARENT, 3, Color("5b4433"), 1), window)
	draw_style_box(Style.box(Color("f8efd6"), 3, Color("a98a4c"), 1), Rect2(4, size.y - 29, size.x - 8, 15 if not _split else 25))
	_name()
	if not _split:
		_line("땅" if card.land else "부여" if card.aura else "마법", 9, size.y - 5, _color.darkened(0.15))
	if _small:
		draw_circle(Vector2(8, 8), 9.5, Color("e8c469"), true, -1, true)
		draw_circle(Vector2(8, 8), 8, Color("2f5f9e"), true, -1, true)
		var w := Style.BOLD.get_string_size(_small, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(Style.BOLD, Vector2(8 - w / 2, 12.6), _small, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	if _part > 0:
		draw_style_box(Style.box(Color("140b18", 0.35), 7), all)
		var tall := size.y * _part
		draw_style_box(Style.box(Color("140b18", 0.6), 7), Rect2(0, size.y - tall, size.x, tall))
	elif _poor:
		draw_style_box(Style.box(Color("140b18", 0.5), 7), all)


## One line, or two when the name has two words
func _name() -> void:
	if not _split:
		_line(card.name, 12, size.y - 17.5, Color("2b1d2c"))
		return
	var cut := card.name.rfind(" ")
	_line(card.name.left(cut), 11, size.y - 18.5, Color("2b1d2c"))
	_line(card.name.substr(cut + 1), 11, size.y - 7.5, Color("2b1d2c"))


func _line(text: String, px: int, y: float, color: Color) -> void:
	while px > 8 and Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 11:
		px -= 1
	draw_string(Style.BOLD, Vector2((size.x - Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
