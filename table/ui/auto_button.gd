class_name AutoButton
extends Button
## Lets the computer play for the player: dark and "by hand" while it is off, shining gold with turning arrows while it is on.

const SIZE := Vector2(132, 50)

var lit: bool:
	set(v):
		lit = v
		queue_redraw()


func _init(on: Callable) -> void:
	custom_minimum_size = SIZE
	size = SIZE
	Style.strip(self)
	pressed.connect(on)


func _process(_dt: float) -> void:
	if lit:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, SIZE)
	var word := "자동 켜짐" if lit else "자동 꺼짐"
	if lit:
		Goth.light(self, r.get_center(), SIZE.x * 0.75, 0.45 + 0.25 * sin(Time.get_ticks_msec() * 0.005))
	var back := Style.box(Color("f5c451") if lit else Color(Style.COAL, 0.86), SIZE.y / 2, Color("fff3c4") if lit else Color(1, 1, 1, 0.35), 3 if lit else 2)
	if is_pressed():
		back.bg_color = back.bg_color.lightened(0.2)
	draw_style_box(back, r)
	var ink := Goth.INK if lit else Color("c9ccd2")
	draw_set_transform(Vector2(27, SIZE.y / 2), Time.get_ticks_msec() * 0.004 if lit else 0.0)
	Style.icon(self, "auto" if lit else "hand", Vector2.ZERO, 24, ink)
	draw_set_transform(Vector2.ZERO)
	Style.write(self, word, Vector2(45, SIZE.y / 2), Style.fit(word, 19, SIZE.x - 57), ink, 0)
