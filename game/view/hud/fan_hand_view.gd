extends Node2D
## Draws the hand as a fan that turns (FanPlayInput holds its state): the 4
## hand cards plus the next card, darker and marked. A pulled card follows
## the finger and shrinks over the field. Card faces come from card_face.gd.

const C = preload("../view_colors.gd")
const Layout = preload("../layout.gd")
const CardFace = preload("card_face.gd")
const PixelFont = preload("pixel_font.gd")
const Dither = preload("../art/dither.gd")

const MILLI := 1000
const RISE_FRAMES := 12
const NOTE_FRAMES := 80

var sim
var deck
var input # FanPlayInput
var provider
var team := 0
var _art := {}
var _seen_plays := 0
var _rise := 0
var _note := ""
var _note_left := 0


func setup(p_sim, p_deck, p_input, p_provider, p_team: int = 0) -> void:
	sim = p_sim
	deck = p_deck
	input = p_input
	provider = p_provider
	team = p_team
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_seen_plays = deck.plays
	input.rejected.connect(func(text):
		_note = text
		_note_left = NOTE_FRAMES)


func refresh() -> void:
	_rise = maxi(0, _rise - 1)
	_note_left = maxi(0, _note_left - 1)
	if deck.plays != _seen_plays:
		_seen_plays = deck.plays
		_rise = RISE_FRAMES
	queue_redraw()


func _draw() -> void:
	if deck == null:
		return
	var hand: int = deck.hand.size()
	for c in input.dial.layout():
		if c.i == input.drag_slot:
			continue
		var next: bool = c.i == hand
		var front: bool = c.i == input.selected and absf(c.k) < 0.3
		var at: Vector2 = c.at
		if _rise > 0 and c.i == deck.last_slot: # refilled slot comes up from below
			at.y += 150.0 * pow(float(_rise) / RISE_FRAMES, 2)
		_card(deck.next_card() if next else deck.card_in(c.i), at, c.ang,
				(1.0 if front else 0.94), front, c.k > 0.3)
		var dark := minf(0.34, absf(c.k) * 0.13) + (0.3 if next else 0.0)
		if dark > 0.04:
			CardFace.shade(self, dark)
		if next:
			draw_string(PixelFont.get_font(), Vector2(-62, -50), "다음",
					HORIZONTAL_ALIGNMENT_CENTER, 124, PixelFont.SIZE, C.HUD_TEXT)
	draw_set_transform(Vector2.ZERO)
	if input.drag_slot >= 0:
		var p: Vector2 = input.drag_pos
		var over: bool = p.y < Layout.hand_y()
		_card(deck.card_in(input.drag_slot), p + Vector2(0, -92 if over else -30), 0.0,
				0.5 if over else 0.95, true, false)
	draw_set_transform(Vector2.ZERO)
	if _note_left > 0:
		var r := Rect2(90, Layout.hand_y() - 34, 260, 26)
		draw_rect(r, C.OUTLINE)
		draw_string(PixelFont.get_font(), r.position + Vector2(0, 18), _note,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, PixelFont.SIZE, C.HUD_TEXT)


func _card(card: String, at: Vector2, ang: float, zoom: float, front: bool, cost_right: bool) -> void:
	if not _art.has(card):
		var p: Dictionary = provider.portrait(card, team)
		_art[card] = {"tex": p["tex"], "dim": Dither.dimmed(p["tex"]), "src": p["src"]}
	var cost: int = sim.config["cards"].get(card, {}).get("cost", 0)
	draw_set_transform(at, ang, Vector2.ONE * zoom)
	CardFace.paint(self, {"card": card, "art": _art[card], "cost": cost / MILLI,
			"ok": sim.mana_of(team) >= cost, "front": front, "cost_right": cost_right})
