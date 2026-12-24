class_name Style
extends RefCounted
## Colours, letters and boxes of everything that is written on the screen.

const INK := Color("f3e9d2")
const SOFT := Color("dccfb2")
const NIGHT := Color("2b1a30")
const GOLD := Color("c9a35a")
const JADE := Color("1f5f4b")
const RUST := Color("7d3518")
const WARN := Color("ff9b7a")
const LAND := {"wheat": Color("8f7434"), "forest": Color("33604a"), "canyon": Color("8e4732"), "ice": Color("4d7f94"), "swamp": Color("5b4a78"),
	"desert": Color("a8762c"), "graveyard": Color("4a5a56"), "lava": Color("943522"), "crystal": Color("7a4c9a"), "storm": Color("45587a")}
const BOLD := preload("res://fonts/deckhold_bold.otf")
const TEXT := preload("res://fonts/deckhold_text.otf")


static func box(color: Color, corner: int, edge: Color = Color.TRANSPARENT, line: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(corner)
	b.border_color = edge
	b.set_border_width_all(line)
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	return b


## A dark plate in a gold frame
static func frame(color: Color, corner: int, line: int = 2) -> StyleBoxFlat:
	var b := box(color, corner, Color("d9b25a"), line)
	b.shadow_color = Color(0, 0, 0, 0.45)
	b.shadow_size = 3
	b.shadow_offset = Vector2(0, 2)
	return b


static func label(text: String, px: int, color: Color = INK, font: Font = BOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Words that run over several lines
static func words(text: String, px: int = 14) -> Label:
	var l := label(text, px, SOFT, TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", 3)
	return l


static func button(text: String, on: Callable, px: int = 15, high: int = 48, color: Color = NIGHT) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = high
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", px)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, INK)
	paint(b, color)
	b.pressed.connect(on)
	return b


## Thicker below, like a tile that can be pushed
static func _raised(color: Color, foot: int) -> StyleBoxFlat:
	var b := box(color, 11, Color("b88a3c"), 2)
	b.border_width_bottom = foot
	b.shadow_color = Color(0, 0, 0, 0.35)
	b.shadow_size = 2
	b.shadow_offset = Vector2(0, 2)
	return b


static func paint(b: Button, color: Color, ink: Color = INK) -> void:
	b.add_theme_stylebox_override("normal", _raised(color, 4))
	b.add_theme_stylebox_override("hover", _raised(color.lightened(0.05), 4))
	b.add_theme_stylebox_override("pressed", _raised(color.lightened(0.15), 2))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, ink)
