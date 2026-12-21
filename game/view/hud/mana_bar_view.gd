extends Node2D
## 10-pip mana bar for the local player (master68 purples only):
## empty 3c3141, filling pip 6e3278 (partial width), full 9646a0.

const C = preload("../view_colors.gd")
const HandLayout = preload("hand_layout.gd")
const PixelFont = preload("pixel_font.gd")

const PIPS := 10
const MILLI := 1000

var sim
var team := 0
var _label: Label
var _key := -1


func setup(p_sim, p_team: int) -> void:
	sim = p_sim
	team = p_team
	_label = PixelFont.label("", C.HUD_TEXT, Vector2(HandLayout.NEXT_X, HandLayout.mana_y() - 1))
	add_child(_label)
	refresh()


func refresh() -> void:
	var m: int = sim.mana_of(team)
	_label.text = "마나 %d" % (m / MILLI)
	var key := m / 50 # redraw in 1/20-pip steps
	if key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var m: int = sim.mana_of(team)
	var full := m / MILLI
	var part := m % MILLI
	for i in PIPS:
		var r := HandLayout.pip_rect(i)
		draw_rect(r, C.OUTLINE)
		var inner := r.grow(-1)
		draw_rect(inner, C.MANA_EMPTY)
		if i < full:
			draw_rect(inner, C.MANA)
			draw_rect(Rect2(inner.position.x, inner.end.y - 2, inner.size.x, 2), C.MANA_DARK)
			draw_rect(Rect2(inner.position.x + 1, inner.position.y + 1, 3, 1), C.HUD_DIM)
		elif i == full and part > 0:
			var w := int(inner.size.x) * part / MILLI
			draw_rect(Rect2(inner.position, Vector2(w, inner.size.y)), C.MANA_DARK)
