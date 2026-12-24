class_name Banner
extends Control
## A ribbon that unrolls across the table and tells of something great.

const HIGH := 58.0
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
	size = Vector2(wide, HIGH + 20)
	position = Vector2(0, 104)
	modulate.a = 1 - smoothstep(2.4, 2.8, _age)
	queue_redraw()


func _draw() -> void:
	var out_ := 1 - pow(1 - clampf(_age / 0.35, 0, 1), 3)
	var half := (size.x / 2 - 34) * out_
	var c := Vector2(size.x / 2, HIGH / 2)
	var color := Color("a03a1c") if _team else Color("1c7a5e")
	var gold := Color("f0cd76")
	for s: float in [-1, 1]: # the tails, folded behind
		var x := c.x + s * half
		draw_colored_polygon(PackedVector2Array([Vector2(x - s * 16, 12), Vector2(x + s * 28, 12), Vector2(x + s * 16, HIGH / 2 + 11), Vector2(x + s * 28, HIGH + 10), Vector2(x - s * 16, HIGH + 10)]), color.darkened(0.42))
		draw_colored_polygon(PackedVector2Array([Vector2(x - s * 16, HIGH), Vector2(x, HIGH), Vector2(x - s * 16, HIGH + 10)]), color.darkened(0.65))
	draw_polygon(PackedVector2Array([Vector2(c.x - half, 0), Vector2(c.x + half, 0), Vector2(c.x + half, HIGH), Vector2(c.x - half, HIGH)]),
		PackedColorArray([color.lightened(0.10), color.lightened(0.10), color.darkened(0.15), color.darkened(0.15)]))
	for y: float in [4, HIGH - 4]:
		draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), gold, 1.6, true)
	if out_ < 0.75:
		return
	_write(_big, 23, 28, Color("fff6dd"))
	_write(_small, 13, 47, Color("f6e6c0"))
	var shine := fposmod(_age * 0.9, 1.4) - 0.2 # light runs over the cloth once
	var x := c.x - half + shine * half * 2
	if shine > 0 and shine < 1:
		draw_polygon(PackedVector2Array([Vector2(x - 24, 0), Vector2(x + 8, 0), Vector2(x - 8, HIGH), Vector2(x - 40, HIGH)]),
			PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)]))


func _write(text: String, px: int, y: float, color: Color) -> void:
	var w := Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > size.x - 84 and px > 10:
		px -= 1
		w = Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2((size.x - w) / 2, y)
	draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.35))
	draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
