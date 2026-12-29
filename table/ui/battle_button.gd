class_name BattleButton
extends Button
## The way to the match: a pointed shield of red glass in a gold setting, two swords behind it, the word cut in light.

var note := "" ## the deck, on a small line under the word


func _init(on: Callable) -> void:
	Style.strip(self)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pressed.connect(on)


func _process(_dt: float) -> void:
	queue_redraw()


## A long plate whose ends run to a point like a gothic window laid on its side
static func _shape(r: Rect2, tip: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var y := r.get_center().y
	var h := r.size.y / 2
	for side: float in [1, -1]:
		var x := r.end.x if side > 0 else r.position.x
		for i in 13:
			var k := i / 6.0 - 1 # -1 above, 1 below, seen from this side
			out.append(Vector2(x - side * tip * pow(absf(k), 1.6), y + side * k * h))
	return out


func _draw() -> void:
	var press := is_pressed()
	var r := Rect2(Vector2.ZERO, size).grow(-3 if press else 0)
	var c := r.get_center()
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0024)
	Goth.light(self, c, r.size.x * 0.62, 0.8 if press else 0.22 + 0.14 * beat, Color("ff9a4a"))
	for side: float in [-1, 1]: # the points of two swords look out behind it
		for q: Array in [[5.0, Goth.INK], [3.0, Color("d9dfe6")], [1.0, Color("ffffff")]]:
			for up: float in [-1, 1]:
				draw_line(c + Vector2(side * r.size.x * 0.32, up * 4), c + Vector2(side * (r.size.x * 0.5 - 6), up * (r.size.y * 0.5 + 1)), q[1], q[0], true)
	for q: Array in [[0.0, Color("241202")], [1.5, Color("ffe7a4")], [3.5, Color("b27a26")], [6.0, Color("3a1406")]]:
		draw_colored_polygon(_shape(r.grow(-q[0]), 27), q[1])
	var glass := _shape(r.grow(-7.5), 25)
	var colors := PackedColorArray()
	for p in glass:
		colors.append(Color("d8402a").lerp(Color("4d0b0c"), clampf((p.y - r.position.y) / r.size.y, 0, 1)))
	draw_polygon(glass, colors)
	draw_polyline(_shape(Rect2(r.position + Vector2(18, 10), Vector2(r.size.x - 36, r.size.y - 20)), 20), Color(1, 0.8, 0.5, 0.22), 1, true)
	var sheen := _shape(Rect2(r.position + Vector2(16, 9), Vector2(r.size.x - 32, r.size.y * 0.3)), 14)
	draw_colored_polygon(sheen, Color(1, 1, 1, 0.10))
	for side: float in [-1, 1]:
		var g := Vector2(c.x + side * (r.size.x / 2 - 23), c.y)
		for q: Array in [[8.0, Color("241202")], [7.0, Goth.GILT], [4.8, Color("ff7a3c")], [2.0, Color("ffe2b0")]]:
			var s: float = q[0]
			draw_colored_polygon(PackedVector2Array([g + Vector2(0, -s), g + Vector2(s, 0), g + Vector2(0, s), g + Vector2(-s, 0)]), q[1])
	var word := Words.of("전투")
	var px := Style.fit(word, 27, r.size.x - 88, Goth.SERIF)
	Goth.serif(self, word, c - Vector2(0, 8), px, Color("fff1c8"))
	Style.write(self, note, c + Vector2(0, 17), Style.fit(note, 12, r.size.x - 88, Style.TEXT), Color("ffd9b0"), 0.5, 0.6, Style.TEXT)
