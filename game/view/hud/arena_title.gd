extends Node2D
## Arena name at the start of a match and the "tap to go on" line after it.

const Layout = preload("../layout.gd")
const C = preload("../view_colors.gd")
const PixelFont = preload("pixel_font.gd")

const SHOW_FRAMES := 130
const FADE_FRAMES := 25

var _text := ""
var _left := 0
var _hint := ""


func show_title(text: String) -> void:
	_text = text
	_left = SHOW_FRAMES
	queue_redraw()


func show_hint(text: String) -> void:
	_hint = text
	_left = 0
	queue_redraw()


func hint() -> String:
	return _hint


func _process(_delta: float) -> void:
	if _left > 0:
		_left -= 1
		queue_redraw()


func _draw() -> void:
	var mid := Layout.ARENA_Y + Layout.arena_h() / 2.0
	if _left > 0:
		_line(_text, mid - 26, 52, 2, minf(1.0, float(_left) / FADE_FRAMES))
	if _hint != "":
		_line(_hint, mid + 58, 30, 1, 1.0)


func _line(text: String, y: float, h: float, zoom: int, alpha: float) -> void:
	draw_rect(Rect2(0, y, Layout.SCREEN_W, h), Color(C.OUTLINE, 0.82 * alpha))
	draw_set_transform(Vector2(0, y + h / 2.0 + 5 * zoom), 0.0, Vector2.ONE * zoom)
	draw_string(PixelFont.get_font(), Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_CENTER,
			Layout.SCREEN_W / float(zoom), PixelFont.SIZE, Color(C.HUD_TEXT, alpha))
	draw_set_transform(Vector2.ZERO)
