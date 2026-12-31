class_name BigWord
extends Control
## A word over the whole table for a moment, with a line under it: something has been switched.

const LONG := 1.6
var _word: String
var _tell: String
var _on: bool
var _t := LONG


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


## on: in gold, else in quiet grey
func say(word: String, tell: String, on: bool) -> void:
	_word = word
	_tell = tell
	_on = on
	_t = 0
	visible = true


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	visible = _t < LONG
	queue_redraw()


func _draw() -> void:
	var a := smoothstep(0, 0.12, _t) * (1 - smoothstep(LONG - 0.4, LONG, _t))
	var mid := Vector2(size.x / 2, size.y * 0.36)
	modulate.a = a
	Style.fade(self, Rect2(0, mid.y - 80, size.x, 60), Color(0, 0, 0, 0), Color(0, 0, 0, 0.75))
	Style.fade(self, Rect2(0, mid.y - 20, size.x, 50), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.75))
	Style.fade(self, Rect2(0, mid.y + 30, size.x, 60), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0))
	if _on:
		Goth.light(self, mid, 200, 0.5)
	var px := roundi(52 * (1 + 0.35 * (1 - smoothstep(0, 0.18, _t))))
	Goth.serif(self, _word, mid - Vector2(0, 8), Style.fit(_word, px, size.x - 50, Goth.SERIF), Goth.LIGHT if _on else Color("c9ccd2"))
	Style.write(self, _tell, mid + Vector2(0, 38), Style.fit(_tell, 17, size.x - 40, Style.TEXT), Style.CREAM, 0.5, 0, Style.TEXT)
