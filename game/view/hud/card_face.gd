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
## card id -> face file (small card) and full card file.
const FACES := {
	"swordsman": "W1", "wall_archer": "W2", "mace_knight": "W3", "pikeman": "W4", "watch_post": "W7",
	"goblin_knifer": "R1", "goblin_warrior": "R2", "bone_ogre": "R3", "firestorm": "R6",
}
## Mana, attack, health as printed on the full cards (a tenth of the sim's
## numbers). Spells and buildings have no attack and health.
const NUMBERS := {
	"swordsman": [3, 8, 60], "wall_archer": [3, 6, 30], "mace_knight": [5, 10, 105], "pikeman": [2, 6, 34], "watch_post": [4],
	"goblin_knifer": [2, 4, 16], "goblin_warrior": [2, 6, 36], "bone_ogre": [6, 24, 116], "firestorm": [2],
}
const BADGE_AT := Vector2(41.8, 38.9) # health; attack is mirrored in x
const BADGE_SIZE := 36.6
const FULL_SIZE := Vector2(330, 462)
const NO_MANA := Color(0.5, 0.5, 0.56)
const NOT_READY := Color(0.68, 0.68, 0.72)

static var _boxes := {}
static var _textures := {} # keeps them alive: draw calls do not


## data: card, ok (affordable), ready (the unit exists in the
## game), front (middle card), cost_right (corner that stays visible).
static func paint(on: CanvasItem, data: Dictionary) -> void:
	var r := Rect2(-SIZE * 0.5, SIZE)
	var tint: Color = NOT_READY if not data.ready else Color.WHITE if data.ok else NO_MANA
	if data.front:
		on.draw_style_box(_box(C.CARD_SELECT, CORNER + 3), r.grow(3))
	on.draw_texture_rect(_tex("face/%s.png" % FACES[data.card]), r, false, tint)
	if not data.ready:
		var band := Rect2(-SIZE.x * 0.5 + 6, -14, SIZE.x - 12, 24)
		on.draw_rect(band, Color(0.05, 0.04, 0.09, 0.9))
		on.draw_string(PixelFont.get_font(), band.position + Vector2(0, 17), "준비 중",
				HORIZONTAL_ALIGNMENT_CENTER, band.size.x, PixelFont.SIZE, C.HUD_TEXT)
	var numbers: Array = NUMBERS[data.card]
	var at := Vector2(COST_AT.x if data.cost_right else -COST_AT.x, COST_AT.y)
	on.draw_texture_rect(_tex("cost/%d.png" % numbers[0]),
			Rect2(at - Vector2.ONE * COST_SIZE * 0.5, Vector2.ONE * COST_SIZE), false, tint)
	if numbers.size() > 1:
		_badge(on, "atk", numbers[1], BADGE_AT * Vector2(-1, 1), tint)
		_badge(on, "hp", numbers[2], BADGE_AT, tint)


static func _badge(on: CanvasItem, kind: String, value: int, at: Vector2, tint: Color) -> void:
	on.draw_texture_rect(_tex("badge/%s.png" % kind),
			Rect2(at - Vector2.ONE * BADGE_SIZE * 0.5, Vector2.ONE * BADGE_SIZE), false, tint)
	var text := str(value)
	var size := BADGE_SIZE * (0.82 if text.length() < 3 else 0.67) # digit images are square
	var step := size * 0.3
	for i in text.length():
		var x := at.x + (i - (text.length() - 1) * 0.5) * step
		on.draw_texture_rect(_tex("digit/%s.png" % text[i]),
				Rect2(x - size * 0.5, at.y - size * 0.5, size, size), false, tint)


## The full card (kind, effect, story line) around `at`.
static func paint_full(on: CanvasItem, card: String, at: Vector2, zoom: float) -> void:
	var size := FULL_SIZE * zoom
	on.draw_texture_rect(_tex("full/%s.webp" % FACES[card]), Rect2(at - size * 0.5, size), false)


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
