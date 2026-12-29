class_name WordedFace
extends Texture2D
## A painted card in another language: the Korean picture, and over it the strips that hold words, from
## art/cards/<language>. So each language costs a few strips and not every card again.

## Per kind: the size of the whole picture, and the strips in it as [y, height]; they lie one below the other in their file.
## tools/cards/make_cards.py cuts them the same way
const CUT := {"full": [Vector2(750, 1050), [[34, 110], [586, 378]]], "mid": [Vector2(375, 525), [[17, 55], [293, 189]]],
	"face": [Vector2(384, 536), [[384, 146]]]}
var under: Texture2D
var strips: Texture2D
var kind: String


func _init(picture: Texture2D, words: Texture2D, what: String) -> void:
	under = picture
	strips = words
	kind = what


func _get_width() -> int:
	return under.get_width()


func _get_height() -> int:
	return under.get_height()


func _has_alpha() -> bool:
	return true


func _draw(to: RID, at: Vector2, tint: Color, turned: bool) -> void:
	_draw_rect(to, Rect2(at, get_size()), false, tint, turned)


func _draw_rect(to: RID, r: Rect2, _tile: bool, tint: Color, _turned: bool) -> void:
	var whole: Vector2 = CUT[kind][0]
	var k := r.size / whole
	var from := 0.0 ## in the file of the strips
	var y := 0.0 ## down to here it is painted
	var clear := tint.a < 0.99 # then the Korean words would shine through: leave them out
	if not clear:
		RenderingServer.canvas_item_add_texture_rect(to, r, under.get_rid(), false, tint)
	for s: Array in CUT[kind][1] + [[whole.y, 0]]:
		if clear and s[0] > y:
			RenderingServer.canvas_item_add_texture_rect_region(to, Rect2(r.position + Vector2(0, y) * k, Vector2(whole.x, s[0] - y) * k), under.get_rid(), Rect2(0, y, whole.x, s[0] - y), tint)
		if s[1]:
			RenderingServer.canvas_item_add_texture_rect_region(to, Rect2(r.position + Vector2(0, s[0]) * k, Vector2(whole.x, s[1]) * k), strips.get_rid(), Rect2(0, from, whole.x, s[1]), tint)
		from += s[1]
		y = s[0] + s[1]
