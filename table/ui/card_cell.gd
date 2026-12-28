class_name CardCell
extends Button
## A card that lies on a page. Its picture comes in the background when the page opens, and goes when it closes.

const FACE := Vector2(94, 131.6)
var _faces: CardFaces
var _card: CardDef
var _face: Texture2D


func _init(card: CardDef, faces: CardFaces, on: Callable, wide: float = FACE.x) -> void:
	Style.strip(self)
	mouse_filter = MOUSE_FILTER_PASS # so that a finger can also move the page there
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = FACE * wide / FACE.x
	pressed.connect(on.bind(card.id))
	_faces = faces
	_card = card


static func picture_of(card: CardDef) -> Texture2D:
	return CardFaces.portrait(card.id) if card.is_unit() else CardFaces.picture(card.id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_face = null
		set_process(is_visible_in_tree())
		if is_visible_in_tree():
			_faces.ask(_card.id, "face")


func _process(_dt: float) -> void:
	_face = _faces.got(_card.id, "face")
	if _face:
		set_process(false)
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _face:
		draw_texture_rect(_face, r, false, Color(0.8, 0.8, 0.8) if is_pressed() else Color.WHITE)
	else:
		draw_style_box(Style.box(Color(1, 1, 1, 0.08), 7), r)


static func frame(on: CanvasItem, t: Texture2D, r: Rect2, corner: float, tint: Color = Color.WHITE) -> void:
	on.draw_style_box(Style.box(Style.CARD, corner), r)
	if t:
		Style.picture(on, t, r.grow(-1), corner - 1, tint, 1.05, Vector2(0.5, 0.1))
	on.draw_style_box(Style.box(Color.TRANSPARENT, corner, Style.SAND, 2), r)
