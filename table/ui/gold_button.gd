class_name GoldButton
extends Button
## The one button of a page that leads on.

var note := "" ## a small line under the word
var _word: String
var _sign: String


func _init(word: String, sign_: String, on: Callable) -> void:
	_word = word
	_sign = sign_
	Style.strip(self)
	pressed.connect(on)


func say(word: String) -> void:
	_word = word
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if is_pressed():
		Goth.light(self, r.get_center(), size.x * 0.62, 0.55)
	Goth.gold(self, r, is_pressed())
	var px := Style.fit(_word, roundi(minf(28, size.y * 0.4)), size.x * (0.46 if _sign else 0.72))
	var mid := r.get_center()
	if note:
		Style.write(self, note, mid + Vector2(0, 16), Style.fit(note, 12, size.x - 64), Goth.INK)
		mid.y -= 8
	var room := px * 1.5 if _sign else 0.0
	var wide := Style.wide(_word, px) + room
	if _sign:
		Style.icon(self, _sign, mid + Vector2(-wide / 2 + px * 0.55, 0), px * 1.15, Goth.INK)
	for q: Array in [[1.0, Color("ffefb8", 0.7)], [0.0, Goth.INK]]: # cut into the gold
		Style.write(self, _word, mid + Vector2(-wide / 2 + room, q[0]), px, q[1], 0)
