class_name Purse
extends Control
## Level, gold, gems and fairy dust on four plates, at the top of the lobby and of the shop.

signal go(where: String)

const HIGH := 36.0
const VIOLET := Color("7a55cc")
const NIGHT := Color("0d1a18")
const DUSK := Color("16292a")
var buttons: Dictionary[String, Button] = {}
var _me: Profile


func _init(me: Profile) -> void:
	_me = me
	mouse_filter = MOUSE_FILTER_IGNORE
	for row: Array in [["level", "ranks", _paint_level], ["gold", "shop", _paint_money.bind("coin")], ["gems", "shop", _paint_money.bind("gem")], ["dust", "army", _paint_dust]]:
		var b := Style.bare(func() -> void: go.emit(row[1]))
		b.draw.connect((row[2] as Callable).bind(b))
		buttons[row[0]] = b
		add_child(b)
	resized.connect(_place)
	ready.connect(_place) # its size may have come before it was in the tree
	me.changed.connect(_fresh)


func _fresh() -> void:
	for b: Button in buttons.values():
		b.queue_redraw()


func _place() -> void:
	var k := size.x / 416
	var x := 0.0
	for row: Array in [["level", 92.0], ["gold", 112.0], ["gems", 98.0], ["dust", 96.0]]:
		Page.lay(buttons[row[0]], Rect2(x * k, 0, row[1] * k, HIGH))
		x += row[1] + 6


func _paint_level(b: Button) -> void:
	Goth.plate(b, Rect2(Vector2.ZERO, b.size), NIGHT, DUSK, 0.12 if b.is_pressed() else 0.0)
	var part := _me.experience / float(_me.goal())
	var bar := Rect2(36, 25, b.size.x - 54, 3)
	b.draw_rect(bar, Color(0, 0, 0, 0.6))
	b.draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, 3)), Color("a884ff"))
	Style.write(b, "%d / %d" % [_me.experience, _me.goal()], Vector2(bar.get_center().x, 16), 12, Style.CREAM)
	var c := Vector2(19, 18)
	for q: Array in [[17.0, Goth.INK], [15.6, Goth.GILT], [13.0, VIOLET]]:
		var r: float = q[0]
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), q[1])
	Style.write(b, str(_me.level), c, 15 if _me.level < 100 else 11, Style.INK, 0.5, 0.6)
	if Ranks.any_ready(_me): # a prize waits
		LobbyHead.dot(b, Vector2(33, 5))


func _paint_money(b: Button, what: String) -> void:
	Goth.plate(b, Rect2(Vector2.ZERO, b.size), NIGHT, DUSK, 0.12 if b.is_pressed() else 0.0)
	Style.icon(b, what, Vector2(20, 18), 22)
	var text := Profile.number(_me.purse("gold" if what == "coin" else "gems"))
	var px := 16
	while px > 9 and Style.wide(text, px) > b.size.x - 62:
		px -= 1
	Style.write(b, text, Vector2(b.size.x / 2 + 1, 18), px, Style.CREAM)
	var c := Vector2(b.size.x - 19, 18)
	b.draw_circle(c, 10, Goth.GILT, true, -1, true)
	b.draw_circle(c, 8.6, Color("1f7a4c"), true, -1, true)
	b.draw_rect(Rect2(c - Vector2(4.5, 1), Vector2(9, 2)), Style.CREAM)
	b.draw_rect(Rect2(c - Vector2(1, 4.5), Vector2(2, 9)), Style.CREAM)


## What doubles become: its name stands over the number, for nobody knows the heap
func _paint_dust(b: Button) -> void:
	Goth.plate(b, Rect2(Vector2.ZERO, b.size), NIGHT, DUSK, 0.12 if b.is_pressed() else 0.0)
	DustBox.heap(b, Vector2(20, 19), 10)
	var x := (34 + b.size.x - 7) / 2
	Style.write(b, "페어리 가루", Vector2(x, 11), Style.fit("페어리 가루", 10, b.size.x - 44), DustBox.TINT)
	var text := Profile.number(_me.dust)
	Style.write(b, text, Vector2(x, 24), Style.fit(text, 15, b.size.x - 44), Style.CREAM)
