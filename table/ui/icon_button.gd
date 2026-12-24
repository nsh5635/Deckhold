class_name IconButton
extends Button
## A round button with a gold ring and a drawn sign: pause, eye, table, auto.

var sign_: String:
	set(v):
		sign_ = v
		queue_redraw()
var lit: bool:
	set(v):
		lit = v
		queue_redraw()
var _word: String


func _init(what: String, on: Callable, size_: float = 46, word: String = "") -> void:
	sign_ = what
	_word = word
	custom_minimum_size = Vector2(size_, size_)
	size = custom_minimum_size
	focus_mode = FOCUS_NONE
	flat = true
	for state: String in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(on)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _process(_dt: float) -> void:
	if lit:
		queue_redraw()


func _draw() -> void:
	var c := size / 2
	var r := size.x / 2 - 2
	var now := Time.get_ticks_msec() * 0.001
	draw_circle(c + Vector2(0, 2.5), r, Color(0, 0, 0, 0.4), true, -1, true)
	if lit: # lights that run round it
		draw_circle(c, r + 3 + sin(now * 5), Color("7fffcf", 0.35), true, -1, true)
	draw_circle(c, r, Color("6b4a1c"), true, -1, true)
	draw_circle(c, r - 0.8, Color("f0cd76"), true, -1, true)
	draw_circle(c + Vector2(0, 0.8), r - 2.6, Color("5a3a14"), true, -1, true)
	draw_circle(c, r - 3.4, (Color("1c8a68") if lit else Color("3c2347")).lightened(0.15 if is_pressed() else 0.0), true, -1, true)
	draw_circle(c - Vector2(0, r * 0.28), r * 0.56, Color(1, 1, 1, 0.06), true, -1, true)
	var ink := Color("fff3d2")
	if _word:
		c.y -= 5
		var w := Style.BOLD.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(Style.BOLD, Vector2(size.x / 2 - w / 2, size.y - 10), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
	var k := size.x / 46
	match sign_:
		"pause":
			for s: float in [-1, 1]:
				draw_style_box(Style.box(ink, 2), Rect2(c + Vector2(s * 5.5 - 2.6, -8) * k, Vector2(5.2, 16) * k))
		"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -8) * k, c + Vector2(9, 0) * k, c + Vector2(-5, 8) * k]), ink)
		"eye", "table":
			if sign_ == "eye":
				var lid := PackedVector2Array()
				for i in 25:
					var a := TAU * i / 24
					lid.append(c + Vector2(cos(a) * 12, sin(a) * 6.8 * (1 - 0.25 * absf(cos(a)))) * k)
				draw_polyline(lid, ink, 2.2 * k, true)
				draw_circle(c, 4 * k, ink, true, -1, true)
			else: # five lands
				for p: Vector2 in [Vector2(-9, -9), Vector2(1, -9), Vector2(-4, -3), Vector2(-9, 3), Vector2(1, 3)]:
					draw_style_box(Style.box(ink, 1), Rect2(c + p * k, Vector2(8, 4.6) * k))
		"auto": # two swords that turn round each other while it is on
			var turn := now * 2.4 if lit else 0.0
			for s: float in [-1, 1]:
				var way := Vector2.from_angle(-PI / 2 + s * 0.8 + turn)
				var side := way.orthogonal()
				draw_line(c - way * 9 * k, c + way * 11 * k, ink, 2.6 * k, true)
				draw_line(c - way * 4 * k - side * 4 * k, c - way * 4 * k + side * 4 * k, Color("ffd873"), 2.4 * k, true)
