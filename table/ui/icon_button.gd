class_name IconButton
extends Button
## A sign that can be touched, with nothing round it: pause, eye, table.

var sign_: String:
	set(v):
		sign_ = v
		queue_redraw()


func _init(what: String, on: Callable, size_: float = 48) -> void:
	sign_ = what
	custom_minimum_size = Vector2(size_, size_)
	size = custom_minimum_size
	Style.strip(self)
	pressed.connect(on)


func _draw() -> void:
	if is_pressed():
		draw_circle(size / 2, size.x / 2 - 3, Style.FAINT, true, -1, true)
	Style.icon(self, sign_, size / 2, 25, Color(1, 1, 1, 0.9))
