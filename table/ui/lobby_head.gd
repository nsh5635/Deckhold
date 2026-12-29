class_name LobbyHead
extends Control
## Over the lobby: level, gold and gems; below them the account with its picture and trophies, and three signs, the first for the language.

signal go(where: String)

const HIGH := 102.0
var buttons: Dictionary[String, Button] = {}
var _me: Profile
var _purse: Purse
var _face: Texture2D


func _init(me: Profile) -> void:
	_me = me
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_purse = Purse.new(me)
	_purse.go.connect(go.emit)
	add_child(_purse)
	buttons.merge(_purse.buttons)
	for row: Array in [["plate", "account", _paint_plate], ["globe", "tongue", _paint_sign.bind("globe")], ["news", "news", _paint_sign.bind("news")], ["settings", "settings", _paint_sign.bind("gear")]]:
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
	var at := ScreenFit.column(size.x, 12)
	Page.lay(_purse, Rect2(at.x, 0, at.y, Purse.HIGH))
	Page.lay(buttons["plate"], Rect2(at.x - 4, 39, 258, 62))
	for i in 3:
		Page.lay(buttons[["globe", "news", "settings"][i]], Rect2(at.x + at.y - 152 + i * 53, 46, 48, 48))


func _paint_plate(b: Button) -> void:
	Goth.plate(b, Rect2(24, 7, 234, 50), Purse.NIGHT, Purse.DUSK, 0.12 if b.is_pressed() else 0.0)
	Goth.light(b, Vector2(31, 31), 44, 0.4 if b.is_pressed() else 0.0)
	b.draw_texture_rect(Goth.ROUND, Rect2(0, 0, 62, 62), false)
	b.draw_circle(Vector2(31, 31), 20.5, Style.CARD, true, -1, true)
	if _face:
		Style.picture(b, _face, Rect2(11, 11, 40, 40), 19.99, Color.WHITE, 1.3, Vector2(0.5, 0.06))
	Style.write(b, Words.who(_me.name), Vector2(68, 24), 17, Style.CREAM, 0)
	Style.write(b, "길드 없음", Vector2(68, 42), Style.fit("길드 없음", 11, 100), Goth.GILT, 0)
	if Deeds.any_ready(_me): # a medal waits
		_dot(b, Vector2(53, 11))
	var n := Profile.number(_me.trophies)
	Style.write(b, n, Vector2(232, 32), 17, Goth.PALE, 1)
	Style.icon(b, "cup", Vector2(232 - Style.wide(n, 17) - 17, 32), 22, Style.CREAM)


func _dot(b: Button, at: Vector2) -> void:
	b.draw_circle(at, 6.5, Color("0b1a1c"), true, -1, true)
	b.draw_circle(at, 4.8, Color("ff5a48"), true, -1, true)


func _paint_sign(b: Button, what: String) -> void:
	if b.is_pressed():
		Goth.light(b, b.size / 2, 42, 0.8)
	Goth.panel(b, Rect2(Vector2.ZERO, b.size), 18, Color("1c4a39"), Color("0a1d18"), 0)
	Style.icon(b, what, b.size / 2, 25, Style.CREAM)
	if what == "news" and _me.read < Profile.news().size():
		_dot(b, Vector2(43, 5))


## A face in a gold ring
static func round_picture(on: CanvasItem, t: Texture2D, c: Vector2, r: float, edge: Color = Style.GOLD) -> void:
	on.draw_circle(c, r, edge, true, -1, true)
	on.draw_circle(c, r - 3, Style.CARD, true, -1, true)
	if t:
		Style.picture(on, t, Rect2(c - Vector2.ONE * (r - 3), Vector2.ONE * (r - 3) * 2), r - 3.01, Color.WHITE, 1.3, Vector2(0.5, 0.06))
