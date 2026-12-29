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
	rim(b, Rect2(0, 0, 62, 62), _me.rim)
	b.draw_circle(Vector2(31, 31), 20.5, Style.CARD, true, -1, true)
	if _face:
		Style.picture(b, _face, Rect2(11, 11, 40, 40), 19.99, Color.WHITE, 1.3, Vector2(0.5, 0.06))
	Style.write(b, Words.who(_me.name), Vector2(68, 24), 17, Style.CREAM, 0)
	var low := Ranks.name_of("title", _me.title) if _me.title else "길드 없음"
	Style.write(b, low, Vector2(68, 42), Style.fit(low, 12 if _me.title else 11, 108), Goth.GILT, 0)
	if Deeds.any_ready(_me): # a medal waits
		dot(b, Vector2(53, 11))
	var n := Profile.number(_me.trophies)
	Style.write(b, n, Vector2(232, 32), 17, Goth.PALE, 1)
	Style.icon(b, "cup", Vector2(232 - Style.wide(n, 17) - 17, 32), 22, Style.CREAM)


static func dot(b: Button, at: Vector2) -> void:
	b.draw_circle(at, 6.5, Color("0b1a1c"), true, -1, true)
	b.draw_circle(at, 4.8, Color("ff5a48"), true, -1, true)


func _paint_sign(b: Button, what: String) -> void:
	if b.is_pressed():
		Goth.light(b, b.size / 2, 42, 0.8)
	Goth.panel(b, Rect2(Vector2.ZERO, b.size), 18, Color("1c4a39"), Color("0a1d18"), 0)
	Style.icon(b, what, b.size / 2, 25, Style.CREAM)
	if what == "news" and _me.read < Profile.news().size():
		dot(b, Vector2(43, 5))


const RIMS := {"silver": [Color(0.86, 1.08, 1.75), Color("cfe4ff")], "ruby": [Color(1.25, 0.8, 0.75), Color("ff5a4a")], "star": [Color(1.05, 0.95, 2.1), Color("a98bff")]}


## The ring round the picture of the account
static func rim(on: CanvasItem, r: Rect2, key: String, dull: Color = Color.WHITE) -> void:
	var c := r.get_center()
	if not RIMS.has(key):
		on.draw_texture_rect(Goth.ROUND, r, false, dull)
		return
	var light: Color = RIMS[key][1]
	Goth.light(on, c, r.size.x * 0.78, 0.65 * dull.r, light)
	on.draw_texture_rect(Goth.ROUND, r, false, (RIMS[key][0] as Color) * dull)
	for i in 4 if key != "star" else 8: # stones in the ring
		var at := c + Vector2.from_angle(i * TAU / (4 if key != "star" else 8) - PI / 2) * r.size.x * 0.43
		var s := r.size.x * (0.075 if i % 2 == 0 or key != "star" else 0.05)
		for q: Array in [[s * 1.35, Color("1a1208")], [s, light * dull], [s * 0.5, light.lerp(Color.WHITE, 0.7) * dull]]:
			var k: float = q[0]
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -k), at + Vector2(k, 0), at + Vector2(0, k), at + Vector2(-k, 0)]), q[1])


## A face in a gold ring
static func round_picture(on: CanvasItem, t: Texture2D, c: Vector2, r: float, edge: Color = Style.GOLD) -> void:
	on.draw_circle(c, r, edge, true, -1, true)
	on.draw_circle(c, r - 3, Style.CARD, true, -1, true)
	if t:
		Style.picture(on, t, Rect2(c - Vector2.ONE * (r - 3), Vector2.ONE * (r - 3) * 2), r - 3.01, Color.WHITE, 1.3, Vector2(0.5, 0.06))
