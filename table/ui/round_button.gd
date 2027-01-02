class_name RoundButton
extends Button
## A sign on green glass in a round gold setting, and a word below it. It wakes in soft light when it is touched.

const WIDE := 62.0
var _sign: String
var _word: String
var _wide: float
var art: Texture2D: ## a painted picture instead of the sign
	set(t):
		art = t
		queue_redraw()
var calls := false: ## it glows by itself: here the way goes on
	set(on):
		calls = on
		queue_redraw()
var _at := -9.0 ## when it was touched last, in seconds


func _init(sign_: String, word: String, on: Callable, wide: float = WIDE) -> void:
	_sign = sign_
	_word = word
	_wide = wide
	size = Vector2(wide + 8, wide + (30.0 if word else 8.0))
	Style.strip(self)
	button_down.connect(func() -> void: _at = Time.get_ticks_msec() / 1000.0)
	pressed.connect(on)


## Its glass round this point
func put(at: Vector2) -> void:
	position = at - Vector2(size.x / 2, _wide / 2 + 4)


func _process(_dt: float) -> void:
	if calls or Time.get_ticks_msec() / 1000.0 - _at < Goth.STAY + Goth.FADE + 0.1:
		queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x / 2, _wide / 2 + 4)
	var lit := Goth.wake(Time.get_ticks_msec() / 1000.0 - _at)
	if calls:
		lit = maxf(lit, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 300.0))
	Goth.light(self, c, _wide * 0.95, lit)
	if art: # it stands out of its ring
		Goth.light(self, c, _wide * 0.8, 0.45)
	draw_texture_rect(Goth.ROUND, Rect2(c - Vector2.ONE * _wide / 2, Vector2.ONE * _wide), false, Color.WHITE.lerp(Color(1.25, 1.25, 1.1), lit))
	if art:
		Goth.ware(self, art, Rect2(c - Vector2.ONE * _wide * 0.46, Vector2.ONE * _wide * 0.92))
	else:
		_draw_sign(c)
	if _word:
		Style.write(self, _word, Vector2(c.x, _wide + 15), Style.fit(_word, 15 if art else 14, _wide + 20), Color("ffe9b0") if art else Color.WHITE, 0.5, 1)


func _draw_sign(c: Vector2) -> void:
	Style.icon(self, _sign, c + Vector2(0, 1), _wide * 0.44, Color(0, 0, 0, 0.5))
	Style.icon(self, _sign, c, _wide * 0.44, Style.CREAM)
