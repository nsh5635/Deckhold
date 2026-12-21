extends Node2D
## Pixel HP bar: 1-px dark frame, `thick`-px fill in team colour.
## Hidden while full unless `always_visible`.

const C = preload("view_colors.gd")

var width := 20
var color := Color.WHITE
var always_visible := false
var thick := 2
var _ratio := 1.0


func setup(p_width: int, p_color: Color, p_always: bool, p_thick: int = 2) -> void:
	width = p_width
	thick = p_thick
	color = p_color
	always_visible = p_always
	set_ratio(1.0)


func set_ratio(r: float) -> void:
	r = clampf(r, 0.0, 1.0)
	visible = always_visible or r < 1.0
	if r != _ratio:
		_ratio = r
		queue_redraw()


func _draw() -> void:
	var x0 := -(width / 2) - 1
	draw_rect(Rect2(x0, 0, width + 2, thick + 2), C.OUTLINE)
	draw_rect(Rect2(x0 + 1, 1, width, thick), C.HP_EMPTY)
	var fill := int(ceil(_ratio * width)) if _ratio > 0.0 else 0
	if fill > 0:
		draw_rect(Rect2(x0 + 1, 1, fill, thick), color)
