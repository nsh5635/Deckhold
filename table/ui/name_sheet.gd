class_name NameSheet
extends Overlay
## Where a player writes the own name. It lies high on the page, so that the keys of a phone do not cover it.

var line := LineEdit.new()
var _on: GoldButton
var _me: Profile


func _init(me: Profile) -> void:
	super(236)
	_title = "이름 바꾸기"
	_me = me
	line.max_length = Profile.NAME
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.context_menu_enabled = false
	line.select_all_on_focus = true
	line.add_theme_font_override("font", Style.BOLD)
	line.add_theme_font_size_override("font_size", 22)
	line.add_theme_color_override("font_color", Style.CREAM)
	for state: String in ["normal", "focus"]:
		line.add_theme_stylebox_override(state, Style.box(Color("0c1213"), 12, Goth.GILT, 2))
	line.text_submitted.connect(func(_t: String) -> void: _take())
	add_child(line)
	_on = GoldButton.new("이 이름으로", "", _take)
	add_child(_on)


func open() -> void:
	line.text = Words.who(_me.name)
	show()
	line.grab_focus()


func _place() -> void:
	super()
	frame.position.y = ScreenFit.top + 60
	_close.put(Vector2(frame.end.x - 26, frame.position.y + 24))
	Page.lay(line, Rect2(frame.position + Vector2(34, 74), Vector2(frame.size.x - 68, 52)))
	Page.lay(_on, Rect2(frame.get_center().x - 110, frame.position.y + 156, 220, 56))


func _take() -> void:
	if _me.rename(line.text):
		Sound.play("tap")
		hide()
