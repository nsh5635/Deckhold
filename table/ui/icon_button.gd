class_name IconButton
extends Button
## A sign that can be touched, with nothing round it: pause, eye, table. A small word under it says what it does.

const ROOM := 64.0 ## how wide the word may be

var sign_: String:
	set(v):
		sign_ = v
		queue_redraw()


var word: String:
	set(v):
		word = v
		queue_redraw()
var lean := 0.5 ## where the word stands: 0 begins at the left edge, 1 ends at the right one


func _init(what: String, on: Callable, size_: float = 48) -> void:
	sign_ = what
	custom_minimum_size = Vector2(size_, size_)
	size = custom_minimum_size
	Style.strip(self)
	pressed.connect(on)


func _draw() -> void:
	if is_pressed():
		draw_circle(size / 2, size.x / 2 - 3, Style.FAINT, true, -1, true)
	Style.icon(self, sign_, size / 2 - Vector2(0, 5 if word else 0), 25, Color(1, 1, 1, 0.9))
	if word:
		Style.write(self, word, Vector2(4 + (size.x - 8) * lean, size.y - 5), Style.fit(word, 12, ROOM), Style.CREAM, lean, 0.8)
