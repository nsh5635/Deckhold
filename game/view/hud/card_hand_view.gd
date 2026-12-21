extends Node2D
## Draws the hand: 4 card slots (pixel frames, portrait, cost, name) and a
## smaller "next" slot. Reads the DeckCycle, the input's selected slot and
## the sim's mana; never changes any of them. Unaffordable cards are drawn
## with darker palette colours (no alpha). A played slot is refilled by the
## next card sliding in from the "next" slot.

const C = preload("../view_colors.gd")
const HandLayout = preload("hand_layout.gd")
const PixelFont = preload("pixel_font.gd")
const Dither = preload("../art/dither.gd")

const NAMES := {"swordsman": "검사", "goblin_warrior": "고블린"}
const SLIDE_FRAMES := 9
# Card art = the unit's idle frame, 32x40 crop from provider.portrait().
const MILLI := 1000

var sim
var deck # DeckCycle
var input # anything with `selected` (int, -1 = none)
var provider
var team := 0
var _art: Dictionary = {} # "card" -> {"tex", "dim"}
var _seen_plays := 0
var _slide: Array[int] = [0, 0, 0, 0]
var _next_pop := 0
var _key := ""


func setup(p_sim, p_deck, p_input, p_provider, p_team: int = 0) -> void:
	sim = p_sim
	deck = p_deck
	input = p_input
	provider = p_provider
	team = p_team
	_seen_plays = deck.plays


func refresh() -> void:
	if deck.plays != _seen_plays:
		_seen_plays = deck.plays
		if deck.last_slot >= 0:
			_slide[deck.last_slot] = SLIDE_FRAMES
		_next_pop = 4
	var key := "%d|%d|%d|%s|%d" % [deck.plays, input.selected, sim.mana_of(team) / MILLI,
			_slide, _next_pop]
	for i in _slide.size():
		_slide[i] = maxi(0, _slide[i] - 1)
	_next_pop = maxi(0, _next_pop - 1)
	if key != _key:
		_key = key
		queue_redraw()


func cost_of(card: String) -> int:
	return sim.config["cards"].get(card, {}).get("cost", 0)


func affordable(card: String) -> bool:
	return sim.mana_of(team) >= cost_of(card)


func _draw() -> void:
	if deck == null:
		return
	_draw_next()
	for i in HandLayout.SLOTS:
		var r := HandLayout.card_rect(i)
		if _slide[i] > 0: # slide in sideways from the "next" column (stays above the mana bar)
			var from := Vector2(HandLayout.next_rect().position.x, r.position.y)
			var t := 1.0 - float(_slide[i]) / SLIDE_FRAMES
			r.position = (from.lerp(r.position, t)).round()
		elif i == input.selected:
			r.position.y -= HandLayout.LIFT
		_draw_card(r, deck.card_in(i), i == input.selected)


func _draw_card(r: Rect2, card: String, selected: bool) -> void:
	var ok := affordable(card)
	var edge: Color = C.CARD_SELECT if selected else (C.CARD_EDGE if ok else C.CARD_EDGE_DIM)
	draw_rect(r, C.OUTLINE)
	draw_rect(r.grow(-1), edge)
	draw_rect(r.grow(-3), C.CARD_BG if ok else C.CARD_BG_DIM)
	if selected:
		draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 2), C.GOLD_DARK)
	var art := _art_for(card)
	var dst := Rect2(floorf(r.position.x + (r.size.x - 64) / 2), r.position.y + 10, 64, 80)
	draw_texture_rect_region(art["tex"] if ok else art["dim"], dst, art["src"])
	var font := PixelFont.get_font()
	var name_col: Color = C.HUD_TEXT if ok else C.CARD_TEXT_DIM
	draw_string(font, Vector2(r.position.x, r.end.y - 8), NAMES.get(card, card),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, PixelFont.SIZE, name_col)
	_draw_cost(r.position + Vector2(2, 2), cost_of(card) / MILLI, ok)


## Pixel mana drop: 16x18 badge with the cost number.
func _draw_cost(at: Vector2, cost: int, ok: bool) -> void:
	var fill: Color = C.MANA if ok else C.MANA_DARK
	draw_rect(Rect2(at + Vector2(3, 0), Vector2(10, 18)), C.OUTLINE)
	draw_rect(Rect2(at + Vector2(0, 3), Vector2(16, 12)), C.OUTLINE)
	draw_rect(Rect2(at + Vector2(4, 1), Vector2(8, 16)), fill)
	draw_rect(Rect2(at + Vector2(1, 4), Vector2(14, 10)), fill)
	draw_string(PixelFont.get_font(), at + Vector2(0, 14), str(cost),
			HORIZONTAL_ALIGNMENT_CENTER, 16, PixelFont.SIZE, C.HUD_TEXT if ok else C.HUD_DIM)


func _draw_next() -> void:
	var r := HandLayout.next_rect()
	var font := PixelFont.get_font()
	draw_string(font, Vector2(r.position.x, r.position.y - 6), "다음",
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, PixelFont.SIZE, C.HUD_DIM)
	if _next_pop > 0:
		r.position.y += 2
	draw_rect(r, C.OUTLINE)
	draw_rect(r.grow(-1), C.CARD_EDGE_DIM)
	draw_rect(r.grow(-2), C.CARD_BG)
	var card: String = deck.next_card()
	var art := _art_for(card)
	draw_texture_rect_region(art["tex"], Rect2(r.position.x + 10, r.position.y + 4, 32, 40), art["src"])
	draw_string(font, Vector2(r.position.x, r.end.y - 5), str(cost_of(card) / MILLI),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, PixelFont.SIZE, C.MANA)


func _art_for(card: String) -> Dictionary:
	if not _art.has(card):
		var p: Dictionary = provider.portrait(card, team)
		_art[card] = {"tex": p["tex"], "dim": Dither.dimmed(p["tex"]), "src": p["src"]}
	return _art[card]
