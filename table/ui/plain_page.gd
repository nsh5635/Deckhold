class_name PlainPage
extends Page
## A quiet page in the dark of the hall: its name, the way back, and a column that can be moved with the finger.

const EDGE := 20.0
const HEAD := 46.0 ## how high the name and the way back are
const CARDS := 400.0 ## a column as wide as this holds as many cards side by side as its grid says; a wider one more
var home := "lobby" ## where the way back leads when no other page came before
var column := VBoxContainer.new()
var _title: String ## "" for a page that brings its own head
var _scroll := ScrollContainer.new()
var _low := 0.0 ## kept free below the column
var ways: WayBar
var _back: Button
var _high := HEAD ## how much is kept free above the column
var _grids: Array[Array] = [] ## each a grid, how many side by side, and whether its cells keep their shape


func _init(title: String) -> void:
	super()
	_title = title
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	_scroll.add_child(column)
	if title:
		ways = WayBar.new(go.emit.bind("back"), go.emit.bind("lobby"))
		_back = ways.back
		add_child(ways)


func open() -> void:
	super()
	_scroll.scroll_vertical = 0


## Left edge and width of the column
func _room() -> Vector2:
	return ScreenFit.column(size.x, EDGE)


func _place() -> void:
	var at := _room()
	var top := ScreenFit.top + _high
	lay(_scroll, Rect2(at.x, top, at.y, size.y - top - _low))
	if ways:
		ways.fit(size.x)
	_fit_grids()


func _fit_grids() -> void:
	var wide := _room().y
	_grids = _grids.filter(func(q: Array) -> bool: return is_instance_valid(q[0]))
	for q in _grids:
		var g: GridContainer = q[0]
		var n := maxi(q[1], roundi(q[1] * wide / CARDS))
		while not q[2] and n > q[1] and g.get_child_count() % n: # tiles leave no hole at the end
			n -= 1
		g.columns = n
		var cell := floorf((wide - g.get_theme_constant("h_separation") * (g.columns - 1)) / g.columns)
		for c: Control in g.get_children():
			var s := c.custom_minimum_size
			c.custom_minimum_size = Vector2(cell, cell * s.y / s.x if q[2] else s.y)


func _draw() -> void:
	Style.cover(self, art("scene/hall"), Rect2(Vector2.ZERO, size), Vector2(0.5, 0.35), Color(0.34, 0.36, 0.38))
	Style.fade(self, Rect2(0, 0, size.x, ScreenFit.top + _high), Color("070a0c", 0.95), Color("070a0c", 0.5))
	Style.fade(self, Rect2(0, ScreenFit.top + _high, size.x, size.y), Color("070a0c", 0.5), Color("070a0c", 0.7))
	if _title:
		Goth.heading(self, _title, Vector2(size.x / 2, ScreenFit.top + 12), ScreenFit.column(size.x, 8).y - WayBar.WIDE * 2 - 100, 26)


func head(sign_: String, text: String, color: Color = Style.SAND) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = 34
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		if Crest.INK.has(sign_):
			Goth.sign_(c, sign_, Vector2(13, 18), 30)
		else:
			Style.icon(c, sign_, Vector2(12, 20), 21, color)
		Goth.serif(c, text, Vector2(34, 19), 19, Goth.PALE, 0))
	column.add_child(c)


## Cells side by side as wide as the column allows; keep: they grow higher too,
## else they are tiles that fill every row
func grid(columns: int, gap: int = 8, keep: bool = true) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(g)
	_grids.append([g, columns, keep])
	return g
