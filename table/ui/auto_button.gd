class_name AutoButton
extends Button
## Lets the computer play for the player: dark glass while it is off, mint with turning arrows while it is on.

const SIZE := Vector2(100, 46)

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
	var ink := Style.DEEP if lit else Style.INK
	var back := Style.box(Style.MINT if lit else Color(Style.COAL, 0.78), SIZE.y / 2)
	if is_pressed():
		back.bg_color = back.bg_color.lightened(0.2)
	draw_style_box(back, Rect2(Vector2.ZERO, SIZE))
	draw_set_transform(Vector2(29, SIZE.y / 2), Time.get_ticks_msec() * 0.003 if lit else 0.0)
	Style.icon(self, "auto", Vector2.ZERO, 23, ink)
	draw_set_transform(Vector2.ZERO)
	Style.write(self, "자동", Vector2(47, SIZE.y / 2), Style.fit("자동", 19, 44), ink, 0)
