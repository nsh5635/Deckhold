class_name PlainPage
extends Page
## A quiet page behind the hall: its name, the way back, and a column that can be moved with the finger.

const EDGE := 20
const TOP := 104.0
var home := "back" ## where the arrow leads
var column := VBoxContainer.new()
var _title: String
var _scroll := ScrollContainer.new()
var _low := 0.0 ## kept free below the column


func _init(title: String) -> void:
	super()
	_title = title
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	_scroll.add_child(column)
	var back := RoundButton.new("left", "", func() -> void: go.emit(home), Color(1, 1, 1, 0.08), Color(0, 0, 0, 0))
	back.put(Vector2(46, 62))
	add_child(back)


func open() -> void:
	super()
	_scroll.scroll_vertical = 0


func _place() -> void:
	lay(_scroll, Rect2(EDGE, TOP, size.x - EDGE * 2, size.y - TOP - _low))


func _draw() -> void:
	Style.cover(self, art("hall_wheat"), Rect2(Vector2.ZERO, size), Vector2(0.5, 0.35), Color(0.2, 0.24, 0.26))
	draw_rect(Rect2(Vector2.ZERO, size), Color(Style.DEEP, 0.72))
	Style.title(self, _title, Vector2(size.x / 2, 62), 25, 1, Color(0, 0, 0, 0.5), 6)


func head(sign_: String, text: String, color: Color = Style.SAND) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = 34
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		Style.icon(c, sign_, Vector2(11, 20), 21, color)
		Style.write(c, text, Vector2(30, 20), 17, Style.INK, 0))
	column.add_child(c)


func grid(columns: int, gap: int = 8) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(g)
	return g
