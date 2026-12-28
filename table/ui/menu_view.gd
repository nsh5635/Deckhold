class_name MenuView
extends PlainPage
## A place of the bar below: what there is, and what is still to come. data/menus.json says what stands there.

const FILE := "res://data/menus.json"
var nav: NavBar
var rows: Array[Button] = []


func _init(title: String, tab: String) -> void:
	super(title)
	home = "lobby"
	_low = NavBar.HIGH
	nav = NavBar.new(tab)
	nav.go.connect(go.emit)
	add_child(nav)


static func open_file(key: String, page: Dictionary) -> MenuView:
	var v := MenuView.new(page["title"], page["tab"])
	v.name = key
	for row: Dictionary in page["rows"]:
		v.row(row["name"], row["tell"], row.get("sign", page.get("sign", "star")), row.get("go", ""))
	return v


func _place() -> void:
	super()
	lay(nav, Rect2(0, size.y - NavBar.HIGH, size.x, NavBar.HIGH))


## where: a page it leads to; none for what does not exist yet
func row(title: String, tell: String, sign_: String, where: String = "") -> void:
	var b := _strip(title, tell, sign_, func() -> void:
		if where:
			go.emit(where))
	b.disabled = where == ""
	b.draw.connect(func() -> void:
		var at := Vector2(b.size.x - 26, b.size.y / 2)
		if where:
			Style.icon(b, "right", at, 22, Style.SAND)
		else:
			b.draw_style_box(Style.box(Color(1, 1, 1, 0.1), 11), Rect2(b.size.x - 74, at.y - 12, 60, 24))
			Style.write(b, "준비 중", Vector2(b.size.x - 44, at.y), 12, Style.SOFT))


## Something that is on or off
func switch(title: String, tell: String, sign_: String, is_on: Callable, turn: Callable) -> void:
	var b := _strip(title, tell, sign_, turn)
	b.pressed.connect(b.queue_redraw)
	b.draw.connect(func() -> void:
		var on: bool = is_on.call()
		var r := Rect2(b.size.x - 70, b.size.y / 2 - 15, 54, 30)
		b.draw_style_box(Style.box(Color("1f8a68") if on else Color(1, 1, 1, 0.16), 15), r)
		b.draw_circle(Vector2(r.end.x - 15 if on else r.position.x + 15, r.get_center().y), 11.5, Style.CREAM, true, -1, true))


func _strip(title: String, tell: String, sign_: String, on: Callable) -> Button:
	var b := Style.bare(on)
	b.mouse_filter = MOUSE_FILTER_PASS
	b.custom_minimum_size.y = 74
	b.draw.connect(func() -> void:
		b.draw_style_box(Style.box(Color(1, 1, 1, 0.16 if b.is_pressed() else 0.07), 14, Color(Style.SAND, 0.28), 1), Rect2(Vector2.ZERO, b.size))
		Style.icon(b, sign_, Vector2(34, 37), 28, Style.SAND)
		Style.write(b, title, Vector2(66, 26), 18, Style.CREAM, 0)
		Style.write(b, tell, Vector2(66, 50), 14, Style.SOFT, 0, 0, Style.TEXT))
	rows.append(b)
	column.add_child(b)
	return b
