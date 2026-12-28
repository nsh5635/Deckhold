class_name NewsView
extends MenuView
## What is new, the latest first. Whoever opens it has seen it all.

var _me: Profile


func _init(me: Profile) -> void:
	super("뉴스와 공지", "battle")
	_me = me
	for n: Dictionary in Profile.news():
		var plate := PanelContainer.new()
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		var look := StyleBoxEmpty.new() # the frame is painted
		for side in 4:
			look.set_content_margin(side, 20)
		plate.draw.connect(func() -> void: Goth.panel(plate, Rect2(Vector2.ZERO, plate.size), 26, Color("2a3536"), Color("0f1617"), 0.1))
		plate.add_theme_stylebox_override("panel", look)
		var lines := VBoxContainer.new()
		lines.mouse_filter = MOUSE_FILTER_IGNORE
		plate.add_child(lines)
		var text := Style.label(n["text"], 15, Style.SOFT, Style.TEXT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for l: Label in [Style.label(n["date"], 13, Style.SAND), Style.label(n["title"], 19, Goth.PALE, Goth.SERIF), text]:
			lines.add_child(l)
		column.add_child(plate)


func open() -> void:
	super()
	_me.read = Profile.news().size()
	_me.keep()
