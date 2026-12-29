class_name PriceButton
extends Button
## What something costs, on beaten gold. Dull for what cannot be bought yet.

var _pay: String ## gold, gems, or "" for what is not sold
var _price: int


func _init(pay: String, price: int, on: Callable) -> void:
	_pay = pay
	_price = price
	Style.strip(self)
	mouse_filter = MOUSE_FILTER_PASS
	pressed.connect(on)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if is_pressed() and _pay:
		Goth.light(self, r.get_center(), size.x * 0.6, 0.6)
	Goth.gold(self, r, is_pressed(), _pay == "")
	var px := roundi(size.y * 0.41)
	if not _pay:
		Style.write(self, "준비 중", r.get_center(), Style.fit("준비 중", roundi(px * 0.95), size.x - 34), Color("e2dac5"))
		return
	var text := Profile.number(_price)
	var wide := Style.wide(text, px) + px * 1.35
	var x := r.get_center().x - wide / 2
	Style.icon(self, "coin" if _pay == "gold" else "gem", Vector2(x + px * 0.55, r.get_center().y), px * 1.2)
	Style.write(self, text, Vector2(x + px * 1.35, r.get_center().y), px, Goth.INK, 0)
