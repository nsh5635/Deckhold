class_name WayBar
extends Control
## The two ways out of every page, always at the same place at the top: back at the left, the lobby at the right.

const HIGH := 46.0
const WIDE := 100.0 ## of each button
var back: GoldButton
var lobby: GoldButton


func _init(on_back: Callable, on_lobby: Callable) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	back = GoldButton.new("뒤로", "left", on_back)
	lobby = GoldButton.new("로비", "home", on_lobby)
	for b: GoldButton in [back, lobby]:
		add_child(b)


## Across a screen as wide as this
func fit(wide: float) -> void:
	var at := ScreenFit.column(wide, 8)
	Page.lay(self, Rect2(at.x, ScreenFit.top - 11, at.y, HIGH))
	Page.lay(back, Rect2(0, 0, WIDE, HIGH))
	Page.lay(lobby, Rect2(at.y - WIDE, 0, WIDE, HIGH))
