class_name HowStrip
extends Control
## The game in three small moving pictures instead of words: lay a land, send a card onto it, break the castle.

const LOOP := 3.6 ## seconds one picture takes
const HIGH := 172.0
const TITLES: Array[String] = ["땅 깔기", "카드 놓기", "성 부수기"]
const HERO := "swordsman"

var _land := CardFaces.picture("land_forest")
var _far := CardFaces.picture("land_wheat")
var _face: Texture2D = load("res://units/%s/card.jpg" % HERO) if ResourceLoader.exists("res://units/%s/card.jpg" % HERO) else null
var _hero := LastScene.picture(HERO)


func _init() -> void:
	custom_minimum_size.y = HIGH
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var wide := (size.x - 12) / 3
	var now := Time.get_ticks_msec() * 0.001
	for i in 3:
		var box := Rect2(i * (wide + 6), 0, wide, HIGH)
		draw_style_box(Style.box(Color("150b1c"), 10, Color("b88a3c"), 1), box)
		var c := Vector2(box.position.x + wide / 2, 84)
		var t := fposmod(now - i * 0.5, LOOP) / LOOP
		match i:
			0:
				_lay(c, t)
			1:
				_send(c, t)
			2:
				_break(c, t)
		var low := HIGH - 17
		draw_circle(Vector2(box.position.x + 17, low), 9.5, Color("ffcf4a"), true, -1, true)
		_text(str(i + 1), Vector2(box.position.x + 17, low), 13, Color("3a1608"), 0)
		_text(TITLES[i], Vector2(box.position.x + 14 + wide / 2, low), 14, Color("fff3d2"), 4)
		if i < 2: # on to the next
			var x := box.end.x + 3
			draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 70), Vector2(x + 7, 80), Vector2(x - 5, 90)]), Color("ffcf4a"))


func _text(text: String, mid: Vector2, px: int, color: Color, rim: int) -> void:
	var w := Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := mid + Vector2(-w / 2, px * 0.36)
	if rim:
		draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, rim, Color(0, 0, 0, 0.6))
	draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## A land seen from above and in front: a leaning board with the picture on it
func _tile(c: Vector2, k: float, picture: Texture2D, light: Color) -> void:
	var a := PackedVector2Array([c + Vector2(-30, -13) * k, c + Vector2(30, -13) * k, c + Vector2(40, 17) * k, c + Vector2(-40, 17) * k])
	if picture:
		var foot := PackedVector2Array([a[3], a[2], a[2] + Vector2(0, 6) * k, a[3] + Vector2(0, 6) * k])
		draw_colored_polygon(foot, Color("6a4a2c"))
		draw_polygon(a, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]), picture)
	else:
		draw_colored_polygon(a, Color(light, 0.18))
	a.append(a[0])
	draw_polyline(a, light, 2, true)


func _card(mid: Vector2, high: float, picture: Texture2D, turn: float, lit: Color) -> void:
	var s := Vector2(high * 0.7, high)
	draw_set_transform(mid, turn)
	draw_style_box(Style.box(lit, 5), Rect2(-s / 2, s).grow(2))
	draw_style_box(Style.box(Color("ecdfbd"), 4), Rect2(-s / 2, s))
	if picture:
		var p := picture.get_size()
		draw_texture_rect_region(picture, Rect2(-s / 2 + Vector2(3, 3), s - Vector2(6, 12)), Rect2(p.x * 0.14, 0, p.x * 0.72, p.y))
	draw_set_transform(Vector2.ZERO)


## The finger that shows how; `press`: it holds something
static func finger(on: CanvasItem, tip: Vector2, press: bool, k: float = 1.0) -> void:
	if press:
		on.draw_circle(tip, 11 * k, Color(1, 1, 1, 0.35), true, -1, true)
	for pass_ in 2:
		var grow := 2.2 if pass_ == 0 else 0.0
		var ink := Color("3a1f14") if pass_ == 0 else Color("fff1dc")
		var bones: Array[Array] = [[Vector2(0, 2), Vector2(3, 20), 5.2], [Vector2(9, 15), Vector2(10, 24), 4.6], [Vector2(16, 17), Vector2(16, 25), 4.4], [Vector2(22, 20), Vector2(21, 27), 4.0], [Vector2(-7, 20), Vector2(0, 30), 4.4], [Vector2(9, 27), Vector2(12, 33), 11.5]]
		for b: Array in bones:
			var r: float = (b[2] + grow) * k
			var a := tip + (b[0] as Vector2) * k
			var c := tip + (b[1] as Vector2) * k
			on.draw_line(a, c, ink, r * 2, true)
			on.draw_circle(a, r, ink, true, -1, true)
			on.draw_circle(c, r, ink, true, -1, true)


func _lay(c: Vector2, t: float) -> void:
	var to := c + Vector2(0, -14)
	var from := c + Vector2(0, 32)
	var go := smoothstep(0.14, 0.44, t)
	var down := smoothstep(0.48, 0.56, t)
	_tile(to + Vector2(0, -34), 0.72, _far, Color("ff9a6a"))
	if down <= 0:
		_tile(to, 1, null, Color("7fffcf", 0.5 + 0.4 * sin(t * 40)))
		var at := from.lerp(to, go)
		_card(at, 52, _land, 0, Color("7fffcf"))
		finger(self, at + Vector2(6, 8), t > 0.1, 0.8)
	else:
		_tile(to, 1 + 0.18 * sin(minf(1, (t - 0.48) / 0.16) * PI), _land, Color("7fffcf"))
		if t < 0.7:
			finger(self, to + Vector2(6, 8 + (t - 0.5) * 160), false, 0.8)
		var ring := (t - 0.5) / 0.25
		if ring < 1:
			draw_arc(to, 20 + 40 * ring, 0, TAU, 32, Color(1, 1, 0.85, 1 - ring), 3, true)
		if t > 0.66: # the way is open
			for k in 3:
				var y := to.y - 12 - fposmod(t * 6 + k / 3.0, 1.0) * 22
				draw_circle(Vector2(c.x, y), 2.2, Color("fff0a0"), true, -1, true)


func _send(c: Vector2, t: float) -> void:
	var to := c + Vector2(0, -8)
	var go := smoothstep(0.14, 0.44, t)
	_tile(to, 1.12, _land, Color("7fffcf"))
	if t < 0.5:
		var at := (c + Vector2(0, 32)).lerp(to + Vector2(0, -6), go)
		_card(at, 58, _face, 0, Color("ffd873"))
		finger(self, at + Vector2(6, 10), t > 0.1, 0.8)
		return
	var up := minf(1, (t - 0.5) / 0.12)
	if _hero: # he stands up out of the card
		var p := _hero.get_size()
		var high := 70 * (up + 0.18 * sin(up * PI))
		draw_circle(to + Vector2(0, 6), 17, Color(0, 0, 0, 0.3), true, -1, true)
		draw_texture_rect(_hero, Rect2(to.x - high * p.x / p.y / 2, to.y + 10 - high, high * p.x / p.y, high), false)
	var ring := (t - 0.5) / 0.22
	if ring < 1:
		draw_arc(to, 16 + 40 * ring, 0, TAU, 32, Color(1, 0.9, 0.5, 1 - ring), 3, true)
	elif fposmod(t * 9, 1) < 0.5: # and strikes
		draw_arc(to + Vector2(8, -28), 27, -1.2, 0.7, 14, Color(1, 1, 0.9, 0.9), 4, true)


func _break(c: Vector2, t: float) -> void:
	var foot := c + Vector2(0, 34)
	var hurt := smoothstep(0.1, 0.55, t)
	var fall := smoothstep(0.58, 0.74, t)
	var shake := Vector2(sin(t * 260) * 2.4, 0) * (1.0 if t > 0.1 and t < 0.7 else 0.0)
	var wall := Color("c8463a").lerp(Color("5a3038"), fall)
	draw_circle(foot, 40, Color("3a2434"), true, -1, true)
	draw_rect(Rect2(foot.x - 42, foot.y, 84, 42), Color("150b1c"))
	for tower: Vector3 in [Vector3(-24, 44, 9), Vector3(24, 40, 9), Vector3(0, 64, 13)]:
		var high := tower.y * (1 - 0.72 * fall)
		var x := foot.x + tower.x + tower.x * 0.3 * fall
		var r := Rect2(x - tower.z, foot.y - high, tower.z * 2, high)
		r.position += shake
		draw_rect(r, wall.lightened(0.05 if tower.x else 0.14))
		for k in 3:
			draw_rect(Rect2(r.position.x + k * tower.z * 0.75, r.position.y - 5, tower.z * 0.5, 6), wall.lightened(0.1))
		if fall < 0.5:
			draw_colored_polygon(PackedVector2Array([r.position + Vector2(-3, -5), r.position + Vector2(tower.z, -24), r.position + Vector2(tower.z * 2 + 3, -5)]), Color("7a1f2c"))
	draw_circle(foot + shake + Vector2(0, -8), 7, Color("2a1420"), true, -1, true)
	draw_rect(Rect2(foot + shake + Vector2(-7, -8), Vector2(14, 8)), Color("2a1420"))
	var bar := Rect2(c.x - 34, 14, 68, 9) # its health
	draw_style_box(Style.box(Color("2a1020"), 4, Color("f0cd76"), 1), bar)
	if hurt < 1:
		draw_style_box(Style.box(Color("ff6a4a"), 3), Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * (1 - hurt), 5)))
	if t > 0.1 and t < 0.6: # blows
		var k := fposmod(t * 9, 1.0)
		var at := foot + Vector2(sin(floorf(t * 9) * 2.4) * 20, -24 - 10 * cos(floorf(t * 9) * 1.7))
		_star(at, 17 * (0.5 + k), Color(1, 0.9, 0.55, 1 - k))
	if fall > 0 and t < 0.9:
		for i in 8:
			var a := i * 2.4
			var k := (t - 0.58) / 0.3
			draw_circle(foot + Vector2(cos(a) * 44 * k, -10 - absf(sin(a)) * 34 * k), 10 * (1 - k * 0.5), Color("ffb35a", 0.7 * (1 - k)) if i % 2 else Color("8a7480", 0.7 * (1 - k)), true, -1, true)
	if t > 0.72:
		var k := minf(1, (t - 0.72) / 0.08)
		_text("승리!", c + Vector2(0, -26), roundi(lerpf(44, 27, k)), Color("ffd54a"), 8)


func _star(at: Vector2, r: float, color: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(at + Vector2.from_angle(i * TAU / 10) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(p, color)
