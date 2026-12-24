class_name Banner
extends Control
## Tells of a great event: large words over a soft dark band, for a moment.

const HIGH := 74.0
var _team: int
var _big: String
var _small: String
var _age: float = 9


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func say(team: int, big: String, small: String) -> void:
	_team = team
	_big = big
	_small = small
	_age = 0


func hush() -> void:
	_age = 9


func run(dt: float, wide: float) -> void:
	_age += dt
	visible = _age < 2.8
	size = Vector2(wide, HIGH)
	modulate.a = smoothstep(0, 0.18, _age) * (1 - smoothstep(2.4, 2.8, _age))
	queue_redraw()


func _draw() -> void:
	var come := pow(1 - clampf(_age / 0.3, 0, 1), 3)
	var none := Color(Style.COAL, 0)
	var dark := Color(Style.COAL, 0.8)
	Style.fade(self, Rect2(0, 0, size.x, 20), none, dark)
	draw_rect(Rect2(0, 20, size.x, HIGH - 40), dark)
	Style.fade(self, Rect2(0, HIGH - 20, size.x, 20), dark, none)
	_line(_big, 23, HIGH / 2 - (11 if _small else 0) + come * 10, Style.TEAM[_team].lightened(0.25))
	_line(_small, 14, HIGH / 2 + 15 + come * 18, Color(1, 1, 1, 0.82))


func _line(text: String, px: int, y: float, color: Color) -> void:
	while Style.wide(text, px) > size.x - 32 and px > 10:
		px -= 1
	Style.write(self, text, Vector2(size.x / 2, y), px, color)
