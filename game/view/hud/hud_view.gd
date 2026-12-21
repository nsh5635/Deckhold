extends CanvasLayer
## Battle HUD (not affected by screen shake). Top strip: tick + clock, enemy
## mana, both bridges' owners. Bottom: 10-pip mana bar for the bottom player
## and a tap hint. Reads sim state each frame; never writes to it.

const Layout = preload("../layout.gd")
const C = preload("../view_colors.gd")
const PixelFont = preload("pixel_font.gd")
const BridgeFlagsView = preload("../bridge_flags_view.gd")

const PLAYER := 0
const ENEMY := 1
const PIPS := 10
const MILLI := 1000
const TEXT_Y := 60 # below the Dynamic Island area
const BAR_Y := Layout.HAND_Y + 26
const PIP_X0 := 8
const PIP_PITCH := 43
const PIP_W := 41
const PIP_H := 12

var sim
var clock
var _canvas := Node2D.new()
var _tick_label: Label
var _mana_label: Label
var _enemy_label: Label
var _bridge_label: Label
var _hint_label: Label
var _last_draw_key := ""


func setup(p_sim, p_clock, hint: String) -> void:
	sim = p_sim
	clock = p_clock
	layer = 10
	add_child(_canvas)
	_canvas.draw.connect(_draw_canvas)
	_tick_label = _add(PixelFont.label("", C.HUD_TEXT, Vector2(8, TEXT_Y)))
	_enemy_label = _add(PixelFont.label("", C.TEAM[ENEMY], Vector2(132, TEXT_Y)))
	_bridge_label = _add(PixelFont.label("다리", C.HUD_DIM, Vector2(300, TEXT_Y)))
	_mana_label = _add(PixelFont.label("", C.HUD_TEXT, Vector2(8, Layout.HAND_Y + 8)))
	_hint_label = _add(PixelFont.label(hint, C.HUD_DIM, Vector2(8, BAR_Y + PIP_H + 10)))
	refresh()


func _add(node: Node) -> Node:
	add_child(node)
	return node


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if sim == null:
		return
	var secs := int(sim.tick / 20)
	_tick_label.text = "틱 %05d  %02d:%02d" % [sim.tick, secs / 60, secs % 60]
	_mana_label.text = "마나 %d/%d" % [sim.mana_of(PLAYER) / MILLI, PIPS]
	_enemy_label.text = "적 마나 %d" % (sim.mana_of(ENEMY) / MILLI)
	var key := "%d|%d|%d" % [sim.mana_of(PLAYER) / 50, sim.bridge_owner(0),
			sim.bridge_owner(sim.arena.bridge_count() - 1)]
	if key != _last_draw_key:
		_last_draw_key = key
		_canvas.queue_redraw()


func _draw_canvas() -> void:
	_canvas.draw_rect(Rect2(0, 0, Layout.SCREEN_W, Layout.ARENA_Y), C.HUD_BG)
	_canvas.draw_rect(Rect2(0, Layout.ARENA_Y - 1, Layout.SCREEN_W, 1), C.HUD_LINE)
	_canvas.draw_rect(Rect2(0, Layout.HAND_Y, Layout.SCREEN_W, Layout.SCREEN_H - Layout.HAND_Y), C.HUD_BG)
	_canvas.draw_rect(Rect2(0, Layout.HAND_Y, Layout.SCREEN_W, 1), C.HUD_LINE)
	if sim == null:
		return
	_draw_bridge_swatches()
	_draw_mana_pips(sim.mana_of(PLAYER))


## One outlined swatch per bridge, left to right, in the owner's colour.
func _draw_bridge_swatches() -> void:
	for i in sim.arena.bridge_count():
		var x: int = 332 + i * 18
		_canvas.draw_rect(Rect2(x, TEXT_Y + 3, 12, 11), C.OUTLINE)
		_canvas.draw_rect(Rect2(x + 1, TEXT_Y + 4, 10, 9), BridgeFlagsView.team_color(sim.bridge_owner(i)))


func _draw_mana_pips(milli: int) -> void:
	var full := milli / MILLI
	var partial := float(milli % MILLI) / MILLI
	for i in PIPS:
		var x := PIP_X0 + i * PIP_PITCH
		_canvas.draw_rect(Rect2(x, BAR_Y, PIP_W, PIP_H), C.OUTLINE)
		_canvas.draw_rect(Rect2(x + 1, BAR_Y + 1, PIP_W - 2, PIP_H - 2), C.MANA_DARK)
		if i < full:
			_canvas.draw_rect(Rect2(x + 1, BAR_Y + 1, PIP_W - 2, PIP_H - 2), C.MANA)
			_canvas.draw_rect(Rect2(x + 1, BAR_Y + 1, PIP_W - 2, 1), C.MANA.lightened(0.35))
		elif i == full and partial > 0.0:
			var w := int(floor(partial * (PIP_W - 2)))
			_canvas.draw_rect(Rect2(x + 1, BAR_Y + 1, w, PIP_H - 2), C.MANA.darkened(0.35))
