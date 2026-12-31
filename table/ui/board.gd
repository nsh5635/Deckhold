class_name Board
extends Control
## Everything that belongs to the match itself. It is upright like the pages, or wide: on a screen that stands upright
## it is turned by a quarter then, so that the phone is held sideways even where the screen does not turn by itself.

var turned := false
var _picture := TextureRect.new()


func _init(lens: Lens) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_picture.texture = lens.get_texture()
	_picture.set_anchors_preset(PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.visible = false
	add_child(_picture)


## screen: how many points it has
func stand(screen: Vector2, turned_: bool) -> void:
	turned = turned_
	_picture.visible = turned
	rotation = PI / 2 if turned else 0.0
	position = Vector2(screen.x, 0) if turned else Vector2.ZERO # what is left on the board is up on the phone
	size = Vector2(screen.y, screen.x) if turned else screen
