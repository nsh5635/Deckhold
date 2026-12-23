extends RefCounted
## One card face, drawn around the origin of the canvas' current transform.
## The only file that knows the card art (game/art/cards, made in the card
## design folder; positions from its cards.json, 124x173 per card). Position,
## tilt and shade belong to fan_hand_view.gd.

const C = preload("../view_colors.gd")
const PixelFont = preload("pixel_font.gd")
const DIR := "res://game/art/cards/"
const SIZE := Vector2(124, 173)
const CORNER := 9
const COST_AT := Vector2(40.9, -65.4) # from the card centre; x flips to the left
const COST_SIZE := 39.5
## card id -> face file. Attack and health badges wait for final numbers.
const FACES := {
	"swordsman": "W1", "wall_archer": "W2", "mace_knight": "W3", "watch_post": "W7",
	"goblin_knifer": "R1", "goblin_warrior": "R2", "bone_ogre": "R3", "firestorm": "R6",
}
const NO_MANA := Color(0.5, 0.5, 0.56)
const NOT_READY := Color(0.68, 0.68, 0.72)

static var _boxes := {}
static var _textures := {} # keeps them alive: draw calls do not


## data: card, cost (mana), ok (affordable), ready (the unit exists in the
## game), front (middle card), cost_right (corner that stays visible).
static func paint(on: CanvasItem, data: Dictionary) -> void:
	var r := Rect2(-SIZE * 0.5, SIZE)
	var tint: Color = NOT_READY if not data.ready else Color.WHITE if data.ok else NO_MANA
	if data.front:
		on.draw_style_box(_box(C.CARD_SELECT, CORNER + 3), r.grow(3))
	on.draw_texture_rect(_tex("face/%s.png" % FACES[data.card]), r, false, tint)
	if not data.ready:
		var band := Rect2(-SIZE.x * 0.5 + 6, 24, SIZE.x - 12, 24)
		on.draw_rect(band, Color(0.05, 0.04, 0.09, 0.9))
		on.draw_string(PixelFont.get_font(), band.position + Vector2(0, 17), "준비 중",
				HORIZONTAL_ALIGNMENT_CENTER, band.size.x, PixelFont.SIZE, C.HUD_TEXT)
		return # its cost is not decided yet
	var at := Vector2(COST_AT.x if data.cost_right else -COST_AT.x, COST_AT.y)
	on.draw_texture_rect(_tex("cost/%d.png" % data.cost),
			Rect2(at - Vector2.ONE * COST_SIZE * 0.5, Vector2.ONE * COST_SIZE), false, tint)


## Rounded dark cover used to shade cards at the sides of the fan.
static func shade(on: CanvasItem, amount: float) -> void:
	on.draw_style_box(_box(Color(0.04, 0.02, 0.08, snappedf(amount, 0.02)), CORNER), Rect2(-SIZE * 0.5, SIZE))


## Cover of a resting card: `part` of the face from the top, plus seconds.
static func rest(on: CanvasItem, part: float, seconds: int) -> void:
	var r := Rect2(-SIZE * 0.5, SIZE).grow(-3)
	r.size.y *= part
	on.draw_rect(r, Color(0.02, 0.01, 0.05, 0.74))
	on.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), C.TEAM_LIGHT)
	on.draw_circle(Vector2(0, -8), 25, Color(0.02, 0.01, 0.05, 0.85), true, -1, true)
	on.draw_arc(Vector2(0, -8), 25, -PI / 2, -PI / 2 + TAU * part, 40, C.TEAM_LIGHT, 3.0, true)
	on.draw_string(PixelFont.get_font(), Vector2(-30, 5), str(seconds), HORIZONTAL_ALIGNMENT_CENTER,
			60, PixelFont.SIZE * 3, C.HUD_TEXT)


static func _tex(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(DIR + path)
	return _textures[path]


static func _box(color: Color, radius: int) -> StyleBoxFlat:
	var key := [color, radius]
	if not _boxes.has(key):
		var b := StyleBoxFlat.new()
		b.bg_color = color
		b.set_corner_radius_all(radius)
		_boxes[key] = b
	return _boxes[key]
