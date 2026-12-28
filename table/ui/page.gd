class_name Page
extends Control
## One whole page before the match. It hides the table and leads to another page by its name.

signal go(where: String)
signal asked(card: String) ## someone wants to read this card

var _art: Dictionary[String, Texture2D] = {}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	resized.connect(_place)
	resized.connect(queue_redraw)


## Comes up softly
func open() -> void:
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


## One of art/ui, or of another folder of art as in "scene/hall". Whole pictures are large: a page holds them only while it is seen
func art(what: String) -> Texture2D:
	if not _art.has(what):
		_art[what] = load("res://art/%s.jpg" % (what if "/" in what else "ui/" + what))
	return _art[what]


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_art.clear()


## Puts everything where it belongs on a screen of this size
func _place() -> void:
	pass


static func lay(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
