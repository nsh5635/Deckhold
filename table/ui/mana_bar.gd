class_name ManaBar
extends Control

var _mana: float = -1


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func show_mana(v: float) -> void:
	if absf(v - _mana) > 0.01:
		_mana = v
		queue_redraw()


func _draw() -> void:
	draw_string(Style.BOLD, Vector2(0, 16), "마나 %d" % floori(_mana), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Style.INK)
	var wide := (size.x - 60) / 10
	for i in 10:
		var r := Rect2(60 + i * wide, 5, wide - 4, 11)
		draw_style_box(Style.box(Color("0d0711"), 4), r)
		var part := clampf(_mana - i, 0, 1)
		if part > 0.02:
			draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * part, 9)), Color("6cb4ee") if part == 1 else Color("3f6f99"))
