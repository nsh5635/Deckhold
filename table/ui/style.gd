class_name Style
extends RefCounted
## Colours, letters, boxes and pictures of everything that is written on the screen: dark glass over the table,
## thin lines, large numbers. No frames and no coloured plates; colour only says whose or what for.

const INK := Color("ffffff")
const SOFT := Color(1, 1, 1, 0.68)
const FAINT := Color(1, 1, 1, 0.14)
const COAL := Color("0d1017") ## the glass
const DEEP := Color("11131c") ## behind whole pages
const CARD := Color("171b25")
const MINT := Color("74e8c2") ## ours
const CORAL := Color("ff8d74") ## theirs, or harm
const SKY := Color("7cc4ff") ## mana, and what is chosen
const SAND := Color("ffd998")
const CREAM := Color("fff3d6") ## titles, and the lines round what leads on
const BROWN := Color("43230a")
const GOLD := Color("f2c558")
const TEAM: Array[Color] = [MINT, CORAL]
const BOLD := preload("res://fonts/deckhold_bold.otf")
const TEXT := preload("res://fonts/deckhold_text.otf")
const OLD := preload("res://fonts/almendra_bold.ttf") ## only for the name of the game
static var _icons: Dictionary[String, Texture2D] = {}


static func box(color: Color, corner: float, edge: Color = Color.TRANSPARENT, line: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(roundi(corner))
	b.border_color = edge
	b.set_border_width_all(line)
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	return b


## Dark glass, through which the table still shows
static func glass(corner: float) -> StyleBoxFlat:
	return box(Color(COAL, 0.74), corner)


static func label(text: String, px: int, color: Color = INK, font: Font = BOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wide(text: String, px: int, font: Font = BOLD) -> float:
	return font.get_string_size(Words.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## How large the words may be, px at most, so that they are no wider than room
static func fit(text: String, px: int, room: float, font: Font = BOLD) -> int:
	while px > 7 and wide(text, px, font) > room:
		px -= 1
	return px


## Words round the middle of their height; side: 0 from the left, 0.5 round the point, 1 up to it.
## shade: how dark the soft shadow is that lifts them off the table
static func write(on: CanvasItem, text: String, at: Vector2, px: int, color: Color = INK, side: float = 0.5, shade: float = 0, font: Font = BOLD) -> void:
	text = Words.of(text)
	at += Vector2(-wide(text, px, font) * side, px * 0.36)
	if shade > 0:
		on.draw_string_outline(font, at + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(COAL, shade * 0.35 * color.a))
		on.draw_string_outline(font, at + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(COAL, shade * 0.6 * color.a))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## Great letters round a middle point, with air between them, a firm edge and a foot below
static func title(on: CanvasItem, text: String, mid: Vector2, px: int, air: float, edge: Color, thick: int, foot: float = 0, color: Color = CREAM) -> void:
	var all := -air
	for l in text:
		all += wide(l, px) + air
	for pass_ in 3: # every edge lies below every letter
		var at := mid + Vector2(-all / 2, px * 0.36)
		for l in text:
			if pass_ == 2:
				on.draw_string(BOLD, at, l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
			elif pass_ == 1 or foot > 0:
				on.draw_string_outline(BOLD, at + Vector2(0, foot * (1 - pass_)), l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, thick, edge if pass_ else edge.darkened(0.35))
			at.x += wide(l, px) + air


## The name of the game round a middle point: old book letters of gold with a foot below, in a soft dark glow
static func logo(on: CanvasItem, mid: Vector2, px: int) -> void:
	const NAME := "DECKHOLD"
	var air := px * 0.04
	var all := -air
	for l in NAME:
		all += wide(l, px, OLD) + air
	var k := px / 50.0
	for q: Array in [[22 * k, 1.0, Color("080e1a", 0.16)], [13 * k, 1.0, Color("080e1a", 0.3)], [5 * k, 2.0, Color("1a1206", 0.7)], [0, 3.4, Color("3c2508")], [0, 2.0, Color("6b3f0e")], [0, 0.0, Color("ffe6a8")]]:
		var at := mid + Vector2(-all / 2, px * 0.34 + q[1] * k)
		for l in NAME:
			if q[0]:
				on.draw_string_outline(OLD, at, l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(q[0]), q[2])
			else:
				on.draw_string(OLD, at, l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, q[2])
			at.x += wide(l, px, OLD) + air


## A picture that fills r whatever its shape; at: which part is kept. Gives back where the whole picture would lie
static func cover(on: CanvasItem, t: Texture2D, r: Rect2, at: Vector2 = Vector2(0.5, 0.5), tint: Color = Color.WHITE) -> Rect2:
	var s := t.get_size()
	var k := maxf(r.size.x / s.x, r.size.y / s.y)
	var from := (s - r.size / k) * at
	on.draw_texture_rect_region(t, r, Rect2(from, r.size / k), tint)
	return Rect2(r.position - from * k, s * k)


## One of art/icons, `high` wide and high, round the middle c
static func icon(on: CanvasItem, what: String, c: Vector2, high: float, color: Color = INK) -> void:
	if not _icons.has(what):
		_icons[what] = load("res://art/icons/%s.svg" % what)
	on.draw_texture_rect(_icons[what], Rect2(c - Vector2.ONE * high / 2, Vector2.ONE * high), false, color)


## A picture with round corners that fills r; zoom > 1 comes nearer; at: which part is kept when it does not fit
static func picture(on: CanvasItem, t: Texture2D, r: Rect2, corner: float, tint: Color = Color.WHITE, zoom: float = 1, at: Vector2 = Vector2(0.5, 0.5)) -> void:
	if minf(r.size.x, r.size.y) <= corner: # not laid out yet
		return
	var s := t.get_size()
	var k := maxf(r.size.x / s.x, r.size.y / s.y) * zoom
	var part := r.size / (s * k)
	var from := (Vector2.ONE - part) * at
	var points := round_box(r, corner)
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(from + (p - r.position) / r.size * part)
	on.draw_polygon(points, PackedColorArray([tint]), uvs, t)


static func round_box(r: Rect2, corner: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 4:
		var c := Vector2(r.end.x - corner if i in [1, 2] else r.position.x + corner, r.end.y - corner if i > 1 else r.position.y + corner)
		for j in 9:
			out.append(c + Vector2.from_angle(PI + (i + j / 8.0) * PI / 2) * corner)
	return out


## Darkens the lower part of a round box: the rest a card still needs, running down
static func low(on: CanvasItem, r: Rect2, corner: float, part: float, color: Color) -> void:
	var b := box(color, corner)
	var high := r.size.y * clampf(part, 0, 1)
	var top := roundi(clampf(corner - (r.size.y - high), 0, corner))
	b.corner_radius_top_left = top
	b.corner_radius_top_right = top
	on.draw_style_box(b, Rect2(r.position.x, r.end.y - high, r.size.x, high))


## From one colour above to another below
static func fade(on: CanvasItem, r: Rect2, above: Color, below: Color) -> void:
	on.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([above, above, below, below]))


## main: the one that is meant first, white; the others are glass
static func button(text: String, on: Callable, main: bool = false, high: int = 54) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = high
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", box(INK if main else Color(1, 1, 1, 0.12), 14))
	b.add_theme_stylebox_override("hover", box(INK if main else Color(1, 1, 1, 0.16), 14))
	b.add_theme_stylebox_override("pressed", box(Color(1, 1, 1, 0.8) if main else Color(1, 1, 1, 0.26), 14))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, DEEP if main else INK)
	b.pressed.connect(on)
	return b


## A button without any look of its own: whoever holds it paints it
static func bare(on: Callable) -> Button:
	var b := Button.new()
	strip(b)
	b.pressed.connect(on)
	return b


static func strip(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	for state: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.button_down.connect(b.queue_redraw)
	b.button_up.connect(b.queue_redraw)
