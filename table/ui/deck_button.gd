class_name DeckButton
extends Button
## A deck to choose: the picture of its leader and its name.

var chosen: bool:
	set(v):
		chosen = v
		queue_redraw()
var _name: String
var _face: Texture2D


func _init(name_: String, leader: String, on: Callable) -> void:
	_name = name_
	var file := "%s/%s/card.jpg" % [UnitLibrary.FOLDER, leader]
	_face = load(file) if ResourceLoader.exists(file) else null
	custom_minimum_size = Vector2(66, 108)
	size_flags_horizontal = SIZE_EXPAND_FILL
	focus_mode = FOCUS_NONE
	flat = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(on)


func _draw() -> void:
	var r := Rect2(Vector2(1, 1), size - Vector2(2, 4))
	if chosen:
		draw_style_box(Style.box(Color("7fffcf", 0.4), 12), r.grow(3))
	draw_style_box(Style.frame(Color("3a2a26"), 9, 3 if chosen else 1), r)
	var window := Rect2(r.position + Vector2(4, 4), Vector2(r.size.x - 8, r.size.y - 30))
	if _face:
		var s := _face.get_size()
		var high := s.x * window.size.y / window.size.x
		draw_texture_rect_region(_face, window, Rect2(0, 0, s.x, minf(high, s.y)) if high <= s.y else Rect2((s.x - s.y * s.x / high) / 2, 0, s.y * s.x / high, s.y), Color.WHITE if chosen else Color(0.62, 0.58, 0.66))
	draw_style_box(Style.box(Color("f8efd6") if chosen else Color("b9a98a"), 5), Rect2(r.position.x + 4, r.end.y - 24, r.size.x - 8, 20))
	var px := 14
	var w := Style.BOLD.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(Style.BOLD, Vector2((size.x - w) / 2, r.end.y - 9), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("2b1d2c"))
