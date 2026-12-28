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
		var look := Style.box(Color(1, 1, 1, 0.07), 14, Color(Style.SAND, 0.28), 1)
		look.content_margin_top = 14
		look.content_margin_bottom = 14
		plate.add_theme_stylebox_override("panel", look)
		var lines := VBoxContainer.new()
		lines.mouse_filter = MOUSE_FILTER_IGNORE
		plate.add_child(lines)
		var text := Style.label(n["text"], 15, Style.SOFT, Style.TEXT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for l: Label in [Style.label(n["date"], 13, Style.SAND), Style.label(n["title"], 18, Style.CREAM), text]:
			lines.add_child(l)
		column.add_child(plate)


func open() -> void:
	super()
	_me.read = Profile.news().size()
	_me.keep()
