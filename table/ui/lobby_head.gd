class_name LobbyHead
extends Control
## Over the lobby: level, gold and gems; below them the account with its picture and trophies, and three signs.

signal go(where: String)

const HIGH := 158.0
const GLASS := Color(0.035, 0.08, 0.11, 0.8)
const VIOLET := Color("8b6bea")
var buttons: Dictionary[String, Button] = {}
var _me: Profile
var _face: Texture2D


func _init(me: Profile) -> void:
	_me = me
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for row: Array in [["level", "account", _paint_level], ["gold", "shop", _paint_money.bind("coin")], ["gems", "shop", _paint_money.bind("gem")],
			["plate", "account", _paint_plate], ["account", "account", _paint_sign.bind("account")], ["news", "news", _paint_sign.bind("news")], ["settings", "settings", _paint_sign.bind("gear")]]:
		var b := Style.bare(func() -> void: go.emit(row[1]))
		b.draw.connect((row[2] as Callable).bind(b))
		buttons[row[0]] = b
		add_child(b)
	resized.connect(_place)
	ready.connect(_place) # its size may have come before it was in the tree
	me.changed.connect(_fresh)
	_fresh()


func _fresh() -> void:
	_face = CardFaces.portrait(_me.face)
	for b: Button in buttons.values():
		b.queue_redraw()


func _place() -> void:
	var w := size.x
	Page.lay(buttons["level"], Rect2(10, 58, 152, 34))
	Page.lay(buttons["gold"], Rect2(170, 58, 136, 34))
	Page.lay(buttons["gems"], Rect2(314, 58, w - 324, 34))
	Page.lay(buttons["plate"], Rect2(10, 100, 256, 58))
	for i in 3:
		Page.lay(buttons[["account", "news", "settings"][i]], Rect2(w - 164 + i * 54, 104, 46, 46))


func _pill(b: Button) -> void:
	b.draw_style_box(Style.box(GLASS.lightened(0.15) if b.is_pressed() else GLASS, b.size.y / 2, Color(Style.SAND, 0.55), 1), Rect2(Vector2.ZERO, b.size))


func _paint_level(b: Button) -> void:
	_pill(b)
	var bar := Rect2(38, 10.5, 102, 13)
	b.draw_style_box(Style.box(Color("03080c"), 6.5), bar)
	var part := _me.experience / float(_me.goal())
	if part > 0:
		b.draw_style_box(Style.box(VIOLET, 6.5), Rect2(bar.position, Vector2(maxf(13, bar.size.x * part), 13)))
	Style.write(b, "%d / %d" % [_me.experience, _me.goal()], bar.get_center(), 10)
	var c := Vector2(16, 17)
	var gem := PackedVector2Array([c + Vector2(0, -17), c + Vector2(17, 0), c + Vector2(0, 17), c + Vector2(-17, 0)])
	b.draw_colored_polygon(gem, Color("6b46c1"))
	gem.append(gem[0])
	b.draw_polyline(gem, Style.SAND, 1.6, true)
	Style.write(b, str(_me.level), c, 16 if _me.level < 100 else 12)


func _paint_money(b: Button, what: String) -> void:
	_pill(b)
	Style.icon(b, what, Vector2(17, 17), 26)
	Style.write(b, Profile.number(_me.gold if what == "coin" else _me.gems), Vector2(b.size.x / 2 + 3, 17), 16, Style.CREAM)
	var c := Vector2(b.size.x - 16, 17)
	b.draw_circle(c, 11, Color("1f8a68"), true, -1, true)
	b.draw_rect(Rect2(c - Vector2(5, 1), Vector2(10, 2)), Style.CREAM)
	b.draw_rect(Rect2(c - Vector2(1, 5), Vector2(2, 10)), Style.CREAM)


func _paint_plate(b: Button) -> void:
	b.draw_style_box(Style.box(Color("0e4a3a").lightened(0.1 if b.is_pressed() else 0.0), 14, Style.SAND, 2), Rect2(24, 5, 232, 46))
	round_picture(b, _face, Vector2(28.5, 28.5), 28.5)
	Style.write(b, _me.name, Vector2(68, 20), 17, Style.CREAM, 0)
	Style.write(b, "길드 없음", Vector2(68, 39), 12, Style.SAND, 0)
	var n := Profile.number(_me.trophies)
	Style.write(b, n, Vector2(244, 28), 17, Style.SAND, 1)
	Style.icon(b, "cup", Vector2(244 - Style.wide(n, 17) - 17, 28), 24, Style.CREAM)


func _paint_sign(b: Button, what: String) -> void:
	b.draw_style_box(Style.box(GLASS.lightened(0.15) if b.is_pressed() else GLASS, 13, Color(Style.SAND, 0.55), 1), Rect2(Vector2.ZERO, b.size))
	Style.icon(b, what, b.size / 2, 26, Style.CREAM)
	if what == "news" and _me.read < Profile.news().size():
		b.draw_circle(Vector2(44, 2), 6.5, Color("0b1a1c"), true, -1, true)
		b.draw_circle(Vector2(44, 2), 4.8, Color("ff5a48"), true, -1, true)


## A face in a gold ring
static func round_picture(on: CanvasItem, t: Texture2D, c: Vector2, r: float, edge: Color = Style.GOLD) -> void:
	on.draw_circle(c, r, edge, true, -1, true)
	on.draw_circle(c, r - 3, Style.CARD, true, -1, true)
	if t:
		Style.picture(on, t, Rect2(c - Vector2.ONE * (r - 3), Vector2.ONE * (r - 3) * 2), r - 3.01, Color.WHITE, 1.3, Vector2(0.5, 0.06))
