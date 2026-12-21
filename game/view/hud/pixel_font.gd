extends RefCounted
## Galmuri11 Bold configured for crisp 1-bit text. Always size 12 (never 11).

const FONT_PATH := "res://game/ui/fonts/Galmuri11-Bold.ttf"
const SIZE := 12

static var _font: FontFile


static func get_font() -> FontFile:
	if _font == null:
		_font = load(FONT_PATH) as FontFile
		if _font != null:
			_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			_font.hinting = TextServer.HINTING_NONE
			_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			_font.generate_mipmaps = false
	return _font


static func label(text: String, color: Color, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	var f := get_font()
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", SIZE)
	l.add_theme_color_override("font_color", color)
	return l
