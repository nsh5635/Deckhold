extends Node2D
## Draws the deck as a fan that turns (FanPlayInput holds its state). A resting
## card is covered, clears from the bottom up and shows the seconds left. A
## pulled card follows the finger and shrinks over the field. Card faces come
## from card_face.gd.

const C = preload("../view_colors.gd")
const Layout = preload("../layout.gd")
const CardFace = preload("card_face.gd")
const PixelFont = preload("pixel_font.gd")

const TICKS_PER_SECOND := 20.0
const RISE_FRAMES := 12
const NOTE_FRAMES := 80
const PEEK_AT := Vector2(220, 420)
const PEEK_FRAMES := 7.0

var sim
var deck
var input # FanPlayInput
var team := 0
var _seen_plays := 0
var _rise := 0
var _peek := 0
var _note := ""
var _note_left := 0


func setup(p_sim, p_deck, p_input, _provider, p_team: int = 0) -> void:
	sim = p_sim
	deck = p_deck
	input = p_input
	team = p_team
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_seen_plays = deck.plays
	input.rejected.connect(say)


## Shows a short line above the hand.
func say(text: String) -> void:
	_note = text
	_note_left = NOTE_FRAMES


func refresh() -> void:
	_rise = maxi(0, _rise - 1)
	_note_left = maxi(0, _note_left - 1)
	_peek = mini(_peek + 1, int(PEEK_FRAMES)) if input.peek_slot >= 0 else 0
	if deck.plays != _seen_plays:
		_seen_plays = deck.plays
		_rise = RISE_FRAMES
	queue_redraw()


func _draw() -> void:
	if deck == null:
		return
	for c in input.dial.layout():
		if c.i == input.drag_slot:
			continue
		var front: bool = c.i == input.selected and absf(c.k) < 0.3
		var at: Vector2 = c.at
		if _rise > 0 and c.i == deck.last_slot: # played card comes up from below
			at.y += 150.0 * pow(float(_rise) / RISE_FRAMES, 2)
		_card(c.i, at, c.ang,
				(1.0 if front else 0.94), front, c.k > 0.3)
		var dark := minf(0.34, absf(c.k) * 0.13)
		if dark > 0.04:
			CardFace.shade(self, dark)
	draw_set_transform(Vector2.ZERO)
	if input.drag_slot >= 0:
		var p: Vector2 = input.drag_pos
		var over: bool = p.y < Layout.hand_y()
		_card(input.drag_slot, p + Vector2(0, -92 if over else -30), 0.0,
				0.5 if over else 0.95, true, false)
	draw_set_transform(Vector2.ZERO)
	if _note_left > 0:
		var r := Rect2(90, Layout.hand_y() - 34, 260, 26)
		draw_rect(r, C.OUTLINE)
		draw_string(PixelFont.get_font(), r.position + Vector2(0, 18), _note,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, PixelFont.SIZE, C.HUD_TEXT)

	if input.peek_slot >= 0: # held card: its full version over a dimmed battle
		var part := _peek / PEEK_FRAMES
		draw_rect(Rect2(0, 0, Layout.SCREEN_W, Layout.hand_y()), Color(0.02, 0.02, 0.05, 0.45 * part))
		CardFace.paint_full(self, deck.card_in(input.peek_slot), PEEK_AT, lerpf(0.8, 1.0, part))


func _card(slot: int, at: Vector2, ang: float, zoom: float, front: bool, cost_right: bool) -> void:
	var card: String = deck.card_in(slot)
	var cost: int = sim.config["cards"].get(card, {}).get("cost", 0)
	draw_set_transform(at, ang, Vector2.ONE * zoom)
	CardFace.paint(self, {"card": card, "ready": input.is_ready(slot),
			"ok": sim.mana_of(team) >= cost, "front": front, "cost_right": cost_right})
	var left: int = deck.rest_left(slot, sim.tick)
	if left > 0:
		CardFace.rest(self, deck.rest_part(slot, sim.tick), ceili(left / TICKS_PER_SECOND))
