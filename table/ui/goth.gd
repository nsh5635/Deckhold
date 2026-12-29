class_name Goth
extends RefCounted
## The look of every page: carved frames of old gold over dark stone, stained glass, and light that wakes round what is
## touched. The pictures are in art/goth, made by tools/goth_art.py; their ends keep their shape at every size.

const SERIF := preload("res://fonts/songmyung.ttf")
const FRAME := preload("res://art/goth/frame.webp")
const PLATE := preload("res://art/goth/plate.webp")
const BUTTON := preload("res://art/goth/button.webp")
const ROUND := preload("res://art/goth/round.webp")
const GLASS := preload("res://art/goth/glass.webp")
const GLOW := preload("res://art/goth/light.webp")
const LIGHT := Color("ffd774") ## round what is touched
const GILT := Color("e3b75c")
const PALE := Color("ffe3a0")
const INK := Color("2b1704") ## words on gold
const WAKE := 0.22 ## seconds until the light is full, how long it stays, and how long it fades
const STAY := 0.75
const FADE := 0.7
static var _art: Dictionary[String, Texture2D] = {}
static var _fills: Dictionary[String, Texture2D] = {}


## One of art/goth, kept once it was seen; they are small
static func art(what: String) -> Texture2D:
	if not _art.has(what):
		_art[what] = load("res://art/goth/%s.webp" % what)
	return _art[what]


## The same, or null when it was not painted yet
static func maybe(what: String) -> Texture2D:
	return art(what) if ResourceLoader.exists("res://art/goth/%s.webp" % what) else null


## How bright the light is so many seconds after a touch
static func wake(since: float) -> float:
	return smoothstep(0, 1, since / WAKE) * (1 - smoothstep(0, 1, (since - STAY) / FADE)) if since >= 0 else 0.0


# ---- frames

## Four corners as they are, the sides between them drawn out; edge: how wide a corner is on the screen
static func _nine(on: CanvasItem, t: Texture2D, r: Rect2, edge: float) -> void:
	var s := t.get_size()
	var cut := s.x / 2 - 3
	var from := [0.0, cut, s.x - cut, s.x]
	var x := [r.position.x, r.position.x + edge, r.end.x - edge, r.end.x]
	var y := [r.position.y, r.position.y + edge, r.end.y - edge, r.end.y]
	for i in 3:
		for j in 3:
			if i != 1 or j != 1:
				on.draw_texture_rect_region(t, Rect2(x[i], y[j], x[i + 1] - x[i], y[j + 1] - y[j]), Rect2(from[i], from[j], from[i + 1] - from[i], from[j + 1] - from[j]))


## Two ends as they are, the middle drawn out
static func _three(on: CanvasItem, t: Texture2D, r: Rect2, edge: float, tint: Color = Color.WHITE) -> void:
	var s := t.get_size()
	var cut := s.x / 2 - 3
	on.draw_texture_rect_region(t, Rect2(r.position, Vector2(edge, r.size.y)), Rect2(0, 0, cut, s.y), tint)
	on.draw_texture_rect_region(t, Rect2(r.position.x + edge, r.position.y, r.size.x - edge * 2, r.size.y), Rect2(cut, 0, s.x - cut * 2, s.y), tint)
	on.draw_texture_rect_region(t, Rect2(r.end.x - edge, r.position.y, edge, r.size.y), Rect2(s.x - cut, 0, cut, s.y), tint)


static func _shadow(on: CanvasItem, r: Rect2, soft: int, dark: float) -> void:
	var b := Style.box(Color(0, 0, 0, dark), 4)
	b.shadow_color = Color(0, 0, 0, dark)
	b.shadow_size = soft
	on.draw_style_box(b, r)


## Light in the middle, dark towards the edges
static func _round_fill(inside: Color, outside: Color) -> Texture2D:
	var key := inside.to_html() + outside.to_html()
	if not _fills.has(key):
		var g := GradientTexture2D.new()
		g.width = 64
		g.height = 64
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.38)
		g.fill_to = Vector2(0.5, 1.12)
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([inside, outside])
		_fills[key] = g
	return _fills[key]


## A panel of stone behind stained glass in a gold frame with a rosette in each corner
static func panel(on: CanvasItem, r: Rect2, edge: float, inside: Color, outside: Color, glass: float = 0.2) -> void:
	var inner := r.grow(-edge * 0.17)
	_shadow(on, inner.grow(-2), 9, 0.4)
	on.draw_texture_rect(_round_fill(inside, outside), inner, false)
	if glass > 0:
		var k := maxf(inner.size.x / GLASS.get_width(), inner.size.y / GLASS.get_height())
		var part := inner.size / k
		on.draw_texture_rect_region(GLASS, inner, Rect2((GLASS.get_size() - part) * Vector2(0.5, 0.4), part), Color(1, 1, 1, glass))
	_nine(on, FRAME, r, edge)


## A long plate with pointed ends for numbers and names
static func plate(on: CanvasItem, r: Rect2, above: Color, below: Color, lit: float = 0) -> void:
	var edge := r.size.y * 0.75
	var inner := Rect2(r.position.x + edge * 0.38, r.position.y + r.size.y * 0.12, r.size.x - edge * 0.76, r.size.y * 0.76)
	_shadow(on, inner, 5, 0.3)
	Style.fade(on, inner, above.lightened(lit), below.lightened(lit))
	_three(on, PLATE, r, edge)


## Beaten gold with pointed ends: what is meant to be pressed
static func gold(on: CanvasItem, r: Rect2, pressed: bool, dull: bool = false) -> void:
	var edge := r.size.y * 0.76
	var x := r.position.x + edge * 0.44
	var wide := r.size.x - edge * 0.88
	var top := r.position.y + r.size.y * 0.1
	var high := r.size.y * 0.8
	var tint := Color(0.5, 0.5, 0.52) if dull else Color(0.86, 0.84, 0.8) if pressed else Color.WHITE
	_shadow(on, Rect2(x, top + 2, wide, high), 5, 0.35)
	Style.fade(on, Rect2(x, top, wide, high * 0.5), Color("ffe9a6") * tint, Color("dca643") * tint)
	Style.fade(on, Rect2(x, top + high * 0.5, wide, high * 0.5), Color("ae7724") * tint, Color("d9a440") * tint)
	_three(on, BUTTON, r, edge, tint)


## The name of a part of a page, between two gold lines
static func heading(on: CanvasItem, text: String, mid: Vector2, wide: float, px: int = 24) -> void:
	px = Style.fit(text, px, wide, SERIF)
	serif(on, text, mid, px, PALE)
	var half := Style.wide(text, px, SERIF) / 2 + 20
	for side: float in [-1.0, 1.0]:
		var near := mid + Vector2(side * half, 0)
		var far := mid + Vector2(side * maxf(half + 30, wide / 2), 0)
		on.draw_polyline_colors(PackedVector2Array([near, far]), PackedColorArray([GILT, Color(GILT, 0)]), 2)
		var gem := PackedVector2Array([near + Vector2(0, -6), near + Vector2(6, 0), near + Vector2(0, 6), near + Vector2(-6, 0)])
		on.draw_colored_polygon(gem, INK)
		for i in 4:
			gem[i] = near + (gem[i] - near) * 0.76
		on.draw_polygon(gem, PackedColorArray([PALE, GILT, Color("a8701f"), GILT]))


## Carved letters with a soft shadow
static func serif(on: CanvasItem, text: String, at: Vector2, px: int, color: Color = PALE, side: float = 0.5) -> void:
	text = Words.of(text)
	var p := at + Vector2(-Style.wide(text, px, SERIF) * side, px * 0.36)
	on.draw_string_outline(SERIF, p + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.5 * color.a))
	on.draw_string_outline(SERIF, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 1, color) # this font has only one, thin weight
	on.draw_string(SERIF, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## Light round a middle point
static func light(on: CanvasItem, c: Vector2, r: float, strong: float, color: Color = LIGHT) -> void:
	if strong > 0.01:
		on.draw_texture_rect(GLOW, Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2), false, Color(color, strong))


## The painted sign of a people
static func sign_(on: CanvasItem, tribe: String, c: Vector2, high: float, tint: Color = Color.WHITE) -> void:
	on.draw_texture_rect(art("sign_" + tribe), Rect2(c - Vector2.ONE * high / 2, Vector2.ONE * high), false, tint)


## A picture as large as fits into r
static func ware(on: CanvasItem, t: Texture2D, r: Rect2) -> void:
	var s := t.get_size()
	var k := minf(r.size.x / s.x, r.size.y / s.y)
	on.draw_texture_rect(t, Rect2(r.get_center() - s * k / 2, s * k), false)


## The stars of a card that has grown: gold ones for what it has, dark places for the rest when all are asked for
static func stars(on: CanvasItem, mid: Vector2, n: int, r: float, all: int = 0) -> void:
	var many := maxi(n, all)
	for i in many:
		var c := mid + Vector2((i - (many - 1) / 2.0) * r * 2.1, 0)
		_star(on, c, r + maxf(1.2, r * 0.22), Color("2a1704"))
		_star(on, c, r, Color("ffcf4a") if i < n else Color("4a4238"))
		if i < n:
			_star(on, c - Vector2(0, r * 0.12), r * 0.55, Color("fff0b0"))


static func _star(on: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(c + Vector2.from_angle(-PI / 2 + i * PI / 5) * (r if i % 2 == 0 else r * 0.5))
	on.draw_colored_polygon(points, color)


## The violet stone of a person's level, as in the purse; it also stands for experience
static func gem_of_level(on: CanvasItem, c: Vector2, r: float, strong: float = 1) -> void:
	for q: Array in [[1.0, INK], [0.92, GILT], [0.76, Purse.VIOLET]]:
		var s: float = r * q[0]
		on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)]), Color(q[1], strong))
