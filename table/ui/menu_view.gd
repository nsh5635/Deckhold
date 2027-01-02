class_name MenuView
extends PlainPage
## A place of the bar below: what there is, and what is still to come. data/menus.json says what stands there.

const FILE := "res://data/menus.json"
var nav: NavBar
var rows: Array[Button] = []


func _init(title: String, tab: String) -> void:
	super(title)
	_low = NavBar.HIGH + 6
	nav = NavBar.new(tab)
	nav.go.connect(func(where: String) -> void: go.emit("tab " + where))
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
		var at := Vector2(b.size.x - 30, b.size.y / 2)
		if where:
			Style.icon(b, "right", at, 22, Style.SAND)
		else:
			Goth.plate(b, Rect2(b.size.x - 100, at.y - 14, 84, 28), Color("262b2e"), Color("14181a"))
			Style.write(b, "준비 중", Vector2(b.size.x - 58, at.y), Style.fit("준비 중", 12, 62), Color("b9ae93")))


## Something that is on or off
func switch(title: String, tell: String, sign_: String, is_on: Callable, turn: Callable) -> void:
	var b := _strip(title, tell, sign_, turn)
	b.pressed.connect(b.queue_redraw)
	b.draw.connect(func() -> void:
		var on: bool = is_on.call()
		var r := Rect2(b.size.x - 76, b.size.y / 2 - 15, 54, 30)
		b.draw_style_box(Style.box(Color("1f7a4c") if on else Color("23282b"), 15, Goth.GILT, 2), r)
		b.draw_circle(Vector2(r.end.x - 15 if on else r.position.x + 15, r.get_center().y), 11.5, Style.CREAM, true, -1, true))


## A few ways, one of them taken
func pick(title: String, sign_: String, names: Array[String], which: Callable, take: Callable) -> void:
	var b := _strip(title, "", sign_, func() -> void: pass)
	var at := [0.0]
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			at[0] = e.position.x)
	b.pressed.connect(func() -> void: # the name under the finger, or the next one beside them
		var i := floori((at[0] - 160) * names.size() / (b.size.x - 178))
		take.call(i if i >= 0 and i < names.size() else (which.call() + 1) % names.size())
		b.queue_redraw())
	b.draw.connect(func() -> void:
		var wide := (b.size.x - 178) / names.size()
		for i in names.size():
			var r := Rect2(160 + i * wide, 24, wide - 4, 32)
			var on: bool = which.call() == i
			Goth.plate(b, r, Color("ffe9a6") if on else Color("262b2e"), Color("c78f35") if on else Color("14181a"))
			Style.write(b, names[i], r.get_center(), Style.fit(names[i], 14, r.size.x - 22), Goth.INK if on else Color("b9ae93")))


## One of several rows of which one is taken; picture: instead of a sign
func choice(title: String, sign_: String, is_on: Callable, take: Callable, picture: Texture2D = null, tell: String = "") -> void:
	var b := _strip(title, tell, "" if picture else sign_, take)
	b.draw.connect(func() -> void:
		if picture:
			var r := Rect2(19, 26, 42, 28)
			b.draw_style_box(Style.box(Goth.GILT, 5), r.grow(2))
			Style.picture(b, picture, r, 3)
		if is_on.call():
			Style.icon(b, "yes", Vector2(b.size.x - 34, b.size.y / 2), 24, Goth.LIGHT))


## How much of something, from 0 to 10; the finger draws it along
func slide(title: String, sign_: String, which: Callable, take: Callable, done: Callable) -> void:
	var b := _strip(title, "", sign_, func() -> void: pass)
	b.mouse_filter = MOUSE_FILTER_STOP # the page does not move with it
	b.button_mask = 0 # it is drawn, not pressed
	var held := [false]
	var span := func() -> Rect2: return Rect2(170, b.size.y / 2 - 5, b.size.x - 250, 10)
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			held[0] = e.pressed
			if not e.pressed:
				done.call()
				return
		if held[0] and (e is InputEventMouseButton or e is InputEventMouseMotion):
			var r: Rect2 = span.call()
			var n := clampi(roundi((e.position.x - r.position.x) / r.size.x * 10), 0, 10)
			if n != which.call():
				take.call(n)
				b.queue_redraw())
	b.draw.connect(func() -> void:
		var r: Rect2 = span.call()
		var n: int = which.call()
		var x := r.size.x * n / 10
		b.draw_style_box(Style.box(Color("23282b"), 5, Goth.GILT, 1), r)
		if n:
			b.draw_style_box(Style.box(Goth.LIGHT, 5), Rect2(r.position, Vector2(maxf(x, 10), r.size.y)))
		b.draw_circle(r.position + Vector2(x, 5), 14, Color("8a5a1c"), true, -1, true)
		b.draw_circle(r.position + Vector2(x, 5), 11.5, Style.CREAM, true, -1, true)
		Style.write(b, str(n * 10), Vector2(b.size.x - 34, b.size.y / 2), 17, Style.CREAM if n else Color("b9ae93")))


func _strip(title: String, tell: String, sign_: String, on: Callable) -> Button:
	var b := Style.bare(on)
	b.mouse_filter = MOUSE_FILTER_PASS
	b.custom_minimum_size.y = 80
	b.draw.connect(func() -> void:
		var lit := b.is_pressed() and not b.disabled
		Goth.panel(b, Rect2(Vector2.ZERO, b.size), 24, Color("4a5a56") if lit else Color("2a3536"), Color("0f1617"), 0.1)
		if lit:
			Goth.light(b, Vector2(40, 40), 44, 0.7)
		if sign_:
			Style.icon(b, sign_, Vector2(40, 40), 28, Goth.PALE)
		var room := b.size.x - 184 if tell else 86.0 # signs and plates stand at the right
		Style.write(b, title, Vector2(72, 29 if tell else 40), Style.fit(title, 18, room), Style.CREAM, 0)
		Style.write(b, tell, Vector2(72, 53), Style.fit(tell, 14, b.size.x - 72 - 106, Style.TEXT), Color("d6cdb6"), 0, 0, Style.TEXT))
	rows.append(b)
	column.add_child(b)
	return b
