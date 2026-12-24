class_name AutoButton
extends Button
## Lets the computer play for the player: a gold coin with the word on it, and two arrows that chase each other
## round the rim while it is on.

const WIDE := 76.0

var lit: bool:
	set(v):
		lit = v
		queue_redraw()


func _init(on: Callable) -> void:
	custom_minimum_size = Vector2(WIDE, WIDE)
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
	var r := WIDE / 2 - 4
	var now := Time.get_ticks_msec() * 0.001
	draw_circle(c + Vector2(0, 3), r + 1, Color(0, 0, 0, 0.5), true, -1, true)
	if lit:
		draw_circle(c, r + 4 + sin(now * 5) * 1.5, Color("6dffc4", 0.45), true, -1, true)
	draw_circle(c, r, Color("3a1f0c"), true, -1, true)
	draw_circle(c, r - 1.5, Color("fff0b4"), true, -1, true)
	draw_circle(c, r - 3, Color("0f6e4e") if lit else Color("4a2a5e"), true, -1, true) # the track of the arrows
	var turn := now * 2.6 if lit else -0.35
	for half: float in [0, PI]:
		var a := half + turn
		draw_arc(c, r - 8, a, a + PI * 0.68, 24, Color("d6ffee") if lit else Color("ffd873"), 5, true)
		var tip := c + Vector2.from_angle(a + PI * 0.68) * (r - 8)
		var on := Vector2.from_angle(a + PI * 1.18)
		draw_colored_polygon(PackedVector2Array([tip + on * 11, tip + on.orthogonal() * 8, tip - on.orthogonal() * 8]), Color("d6ffee") if lit else Color("ffd873"))
	draw_circle(c, r - 14, (Color("17a673") if lit else Color("ffcf4a")).lightened(0.2 if is_pressed() else 0.0), true, -1, true)
	draw_circle(c - Vector2(0, 5), r - 21, Color(1, 1, 1, 0.16), true, -1, true)
	var w := Style.BOLD.get_string_size("자동", HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	var at := Vector2(c.x - w / 2, c.y + 8.5)
	draw_string_outline(Style.BOLD, at, "자동", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, 7, Color("063a28") if lit else Color("fff4cc"))
	draw_string(Style.BOLD, at, "자동", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE if lit else Color("3a1608"))
