extends RefCounted
## One card face, drawn around the origin of the canvas' current transform.
## Placeholder design: this is the only file to replace when the final card
## art is chosen. Position, tilt and shade belong to fan_hand_view.gd.

const C = preload("../view_colors.gd")
const PixelFont = preload("pixel_font.gd")
const SIZE := Vector2(124, 173)
const NAMES := {"swordsman": "검사", "goblin_warrior": "고블린"}

static var _boxes := {}


## data: card, art {"tex", "dim", "src"}, cost, ok (affordable), front
## (middle card), cost_right (corner that stays visible in the fan).
static func paint(on: CanvasItem, data: Dictionary) -> void:
	var ok: bool = data.ok
	var r := Rect2(-SIZE * 0.5, SIZE)
	on.draw_style_box(_box(C.OUTLINE, 9), r)
	on.draw_style_box(_box(C.CARD_SELECT if data.front else C.CARD_EDGE if ok else C.CARD_EDGE_DIM, 8), r.grow(-1.5))
	on.draw_style_box(_box(C.CARD_BG if ok else C.CARD_BG_DIM, 6), r.grow(-4.5))
	var art: Dictionary = data.art
	on.draw_texture_rect_region(art.tex if ok else art.dim, Rect2(-48, r.position.y + 12, 96, 120), art.src)
	var font := PixelFont.get_font()
	on.draw_string(font, Vector2(r.position.x, r.position.y + 151), NAMES.get(data.card, data.card),
			HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, PixelFont.SIZE, C.HUD_TEXT if ok else C.CARD_TEXT_DIM)
	var at := Vector2(r.end.x - 18 if data.cost_right else r.position.x + 18, r.position.y + 18)
	on.draw_circle(at, 13, C.OUTLINE, true, -1, true)
	on.draw_circle(at, 11, C.MANA if ok else C.MANA_DARK, true, -1, true)
	on.draw_string(font, at + Vector2(-13, 5), str(data.cost), HORIZONTAL_ALIGNMENT_CENTER, 26,
			PixelFont.SIZE, C.HUD_TEXT if ok else C.HUD_DIM)


## Rounded dark cover used to shade cards at the sides of the fan.
static func shade(on: CanvasItem, amount: float) -> void:
	on.draw_style_box(_box(Color(0.04, 0.02, 0.08, snappedf(amount, 0.02)), 9), Rect2(-SIZE * 0.5, SIZE))


## Cover of a resting card: `part` of the face from the top, plus seconds.
static func rest(on: CanvasItem, part: float, seconds: int) -> void:
	var r := Rect2(-SIZE * 0.5, SIZE).grow(-4.5)
	r.size.y *= part
	on.draw_rect(r, Color(0.02, 0.01, 0.05, 0.78))
	on.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), C.TEAM_LIGHT)
	on.draw_circle(Vector2(0, -8), 25, Color(0.02, 0.01, 0.05, 0.85), true, -1, true)
	on.draw_arc(Vector2(0, -8), 25, -PI / 2, -PI / 2 + TAU * part, 40, C.TEAM_LIGHT, 3.0, true)
	on.draw_string(PixelFont.get_font(), Vector2(-30, 5), str(seconds), HORIZONTAL_ALIGNMENT_CENTER,
			60, PixelFont.SIZE * 3, C.HUD_TEXT)


static func _box(color: Color, radius: int) -> StyleBoxFlat:
	var key := [color, radius]
	if not _boxes.has(key):
		var b := StyleBoxFlat.new()
		b.bg_color = color
		b.set_corner_radius_all(radius)
		_boxes[key] = b
	return _boxes[key]
