class_name CardCell
extends Button
## A card that lies on a page: its whole face, or only its picture in a thin gold frame.

const FACE := Vector2(94, 131.6)
var _face: Texture2D ## null: only the picture
var _picture: Texture2D
var _name: String
var _small: bool


## small: only the picture; in a wide cell the name stands beside it
func _init(card: CardDef, faces: CardFaces, on: Callable, small: bool = false) -> void:
	Style.strip(self)
	mouse_filter = MOUSE_FILTER_PASS # so that a finger can also move the page there
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(44, 44) if small else FACE
	pressed.connect(on.bind(card.id))
	_picture = picture_of(card)
	_small = small
	_name = card.name
	if not small:
		_face = faces.face(card.id) if faces.has(card.id) else null


static func picture_of(card: CardDef) -> Texture2D:
	return CardFaces.portrait(card.id) if card.is_unit() else CardFaces.picture(card.id)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var tint := Color(0.8, 0.8, 0.8) if is_pressed() else Color.WHITE
	if _face:
		draw_texture_rect(_face, r, false, tint)
		return
	if _small and size.x > size.y * 1.8:
		draw_style_box(Style.box(Color(1, 1, 1, 0.08), 9), r)
		frame(self, _picture, Rect2(0, 0, size.y, size.y), 9, tint)
		var small := 14
		while small > 9 and Style.wide(_name, small) > size.x - size.y - 12:
			small -= 1
		Style.write(self, _name, Vector2(size.y + 7, size.y / 2), small, Style.INK, 0)
		return
	frame(self, _picture, r, 10, tint)
	if not _small:
		Style.fade(self, Rect2(2, size.y - 50, size.x - 4, 40), Color(Style.CARD, 0), Color(Style.CARD, 0.94))
		draw_rect(Rect2(2, size.y - 12, size.x - 4, 5), Color(Style.CARD, 0.94))
		var px := 14
		while px > 9 and Style.wide(_name, px) > size.x - 10:
			px -= 1
		Style.write(self, _name, Vector2(size.x / 2, size.y - 18), px)


static func frame(on: CanvasItem, t: Texture2D, r: Rect2, corner: float, tint: Color = Color.WHITE) -> void:
	on.draw_style_box(Style.box(Style.CARD, corner), r)
	if t:
		Style.picture(on, t, r.grow(-1), corner - 1, tint, 1.05, Vector2(0.5, 0.1))
	on.draw_style_box(Style.box(Color.TRANSPARENT, corner, Style.SAND, 2), r)
