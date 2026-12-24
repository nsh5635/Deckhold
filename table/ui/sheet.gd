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
	var look := Style.box(Color(Style.NIGHT, 0.96), 18, Color(Style.GOLD, 0.5), 1)
	look.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", look)
	middle.add_child(panel)
	column.add_theme_constant_override("separation", 11)
	panel.add_child(column)


func put(c: Control) -> Control:
	column.add_child(c)
	return c
