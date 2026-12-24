class_name Sheet
extends ColorRect
## A dark curtain with one panel in the middle: before a match, in a pause, at the end.

var column := VBoxContainer.new()


func _init() -> void:
	color = Color("1f1026", 0.65)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var middle := CenterContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(middle)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 408
	var look := Style.frame(Color("2b1a30", 0.97), 18, 3)
	look.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", look)
	middle.add_child(panel)
	panel.draw.connect(_trim.bind(panel))
	column.add_theme_constant_override("separation", 11)
	panel.add_child(column)


## A thin second line inside the frame, a jewel at each corner
func _trim(p: Control) -> void:
	var r := Rect2(Vector2.ZERO, p.size)
	p.draw_style_box(Style.box(Color.TRANSPARENT, 12, Color("d9b25a", 0.35), 1), r.grow(-7))
	for at: Vector2 in [Vector2(9, 9), Vector2(r.size.x - 9, 9), Vector2(9, r.size.y - 9), r.size - Vector2(9, 9)]:
		for q: Array in [[9.0, Color("8a6424")], [7.0, Color("f0cd76")], [4.5, Color("2fae8c")]]:
			var k: float = q[0]
			p.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -k), at + Vector2(k, 0), at + Vector2(0, k), at + Vector2(-k, 0)]), q[1])


func put(c: Control) -> Control:
	column.add_child(c)
	return c
