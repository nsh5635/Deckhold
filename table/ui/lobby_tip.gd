class_name LobbyTip
extends Control
## Now and then a piece of advice appears in the lobby and goes again. The words and the times: data/tips.json.

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tips.json"))
const PX := 15
var at := 0 ## which one comes next
var _t := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	at = randi() % (data["tips"] as Array).size()
	visibility_changed.connect(func() -> void: _t = 0)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	if _t > data["first"] + data["stays"] + data["rest"]:
		_t = data["first"]
		at = (at + 1) % (data["tips"] as Array).size()
	queue_redraw()


## 0 while nothing is said
func shown() -> float:
	var t: float = _t - data["first"]
	return smoothstep(0, 0.4, t) * (1 - smoothstep(data["stays"] - 0.4, data["stays"], t))


func _draw() -> void:
	var k := shown()
	if k <= 0:
		return
	var rows := Coach._fold(Words.of(data["tips"][at]), PX, size.x - 76)
	var wide := 0.0
	for r in rows:
		wide = maxf(wide, Style.wide(r, PX))
	var box := Rect2(size.x / 2 - (wide + 68) / 2, size.y - 14 - 20 * rows.size(), wide + 68, 14 + 20 * rows.size())
	draw_style_box(Style.box(Color(Style.COAL, 0.86 * k), 12, Color(Goth.GILT, 0.8 * k), 1), box)
	Style.write(self, "TIP", Vector2(box.position.x + 28, box.get_center().y), 14, Color(Style.SAND, k), 0.5)
	for i in rows.size():
		Style.write(self, rows[i], Vector2(box.position.x + 54, box.position.y + 17 + 20 * i), PX, Color(1, 1, 1, k), 0)
