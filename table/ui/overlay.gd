class_name Overlay
extends ColorRect
## A gold frame over the dimmed page, for something short: odds, or a choice among cards. A tap beside it closes it.

const EDGE := 44.0
var frame := Rect2() ## where the frame lies
var _title: String
var _high: float
var _close := RoundButton.new("no", "", hide, 44)


func _init(high: float) -> void:
	_high = high
	color = Color(0, 0, 0, 0.74)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	add_child(_close)
	resized.connect(_place)


func _place() -> void:
	var at := ScreenFit.column(minf(size.x, 500), 10)
	var high := minf(_high, size.y - 120)
	frame = Rect2((size.x - at.y) / 2, (size.y - high) / 2, at.y, high)
	_close.put(Vector2(frame.end.x - 26, frame.position.y + 24))
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed and not frame.has_point(e.position):
		hide()


func _draw() -> void:
	Goth.panel(self, frame, EDGE, Color("33413f"), Color("0c1213"), 0.12)
	Goth.serif(self, _title, frame.position + Vector2(frame.size.x / 2, 42), Style.fit(_title, 25, frame.size.x - 130, Goth.SERIF))
