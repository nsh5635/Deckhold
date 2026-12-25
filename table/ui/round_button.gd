class_name RoundButton
extends Button
## A sign on a small round plate with a gold edge, and a word below it.

const WIDE := 56.0
const GREEN := Color("0e4a3a")
var _sign: String
var _word: String
var _plate: Color
var _edge: Color


func _init(sign_: String, word: String, on: Callable, plate: Color = GREEN, edge: Color = Style.SAND) -> void:
	_sign = sign_
	_word = word
	_plate = plate
	_edge = edge
	size = Vector2(WIDE + 8, WIDE + (28.0 if word else 8.0))
	Style.strip(self)
	pressed.connect(on)


## Its plate round this point
func put(at: Vector2) -> void:
	position = at - Vector2(size.x / 2, WIDE / 2 + 4)


func _draw() -> void:
	var c := Vector2(size.x / 2, WIDE / 2 + 4)
	if _edge.a > 0:
		draw_circle(c + Vector2(0, 3), WIDE / 2 + 1, Color(0, 0, 0, 0.35), true, -1, true)
	draw_circle(c, WIDE / 2, _plate.lightened(0.2) if is_pressed() else _plate, true, -1, true)
	draw_circle(c, WIDE / 2 - 1, _edge, false, 2, true)
	Style.icon(self, _sign, c, 25, Style.CREAM)
	if _word:
		Style.write(self, _word, Vector2(c.x, WIDE + 18), 14, Color.WHITE, 0.5, 1)
