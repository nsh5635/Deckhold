class_name Sheet
extends ColorRect
## A page of dark glass over the table with a few buttons in the middle: the pause.

var column := VBoxContainer.new()


func _init() -> void:
	color = Color(Style.COAL, 0.86)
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
	column.custom_minimum_size.x = 300
	column.add_theme_constant_override("separation", 12)
	middle.add_child(column)


func put(c: Control) -> Control:
	column.add_child(c)
	return c
