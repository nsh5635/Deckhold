class_name TurnButton
extends Button
## Turns the match upright or wide while it goes on. It shines, so that everybody finds it.

const SIZE := Vector2(144, 50)
var wide: bool: ## how the match lies now; the button offers the other one
	set(v):
		wide = v
		queue_redraw()


func _init(on: Callable) -> void:
	custom_minimum_size = SIZE
	size = SIZE
	Style.strip(self)
	pressed.connect(on)


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var r := Rect2(Vector2.ZERO, SIZE)
	Goth.light(self, r.get_center(), SIZE.x * 0.7, 0.3 + 0.2 * sin(t * 3), Color("6fe0ff"))
	var back := Style.box(Color("155f8c"), SIZE.y / 2, Goth.GILT, 3)
	if is_pressed():
		back.bg_color = back.bg_color.lightened(0.25)
	draw_style_box(back, r)
	_phone(Vector2(29, SIZE.y / 2), t)
	var word := "세로 화면" if wide else "가로 화면"
	Style.write(self, word, Vector2(54, SIZE.y / 2), Style.fit(word, 20, SIZE.x - 68), Style.CREAM, 0, 0.8)


## A phone that lies down or stands up, again and again
func _phone(c: Vector2, t: float) -> void:
	var k := smoothstep(0.35, 0.75, fmod(t, 2.4) / 2.4)
	draw_set_transform(c, -PI / 2 * (1 - k if wide else k))
	draw_style_box(Style.box(Color("0b2234"), 5, Style.CREAM, 2.5), Rect2(-8.5, -15, 17, 30))
	draw_line(Vector2(-3, 10.5), Vector2(3, 10.5), Style.CREAM, 2)
	draw_set_transform(Vector2.ZERO)
