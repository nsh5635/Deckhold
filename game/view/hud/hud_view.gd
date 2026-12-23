extends CanvasLayer
## Battle HUD (not affected by screen shake). Top row (below the 62 px
## status-bar zone): match clock, enemy mana, bridge owners, tick counter.
## Bottom: hand of cards + next card + mana bar; result banner on
## match_over. Reads sim state each frame; never writes to it.

const Layout = preload("../layout.gd")
const C = preload("../view_colors.gd")
const PixelFont = preload("pixel_font.gd")
const BridgeFlagsView = preload("../bridge_flags_view.gd")
const CardHandView = preload("card_hand_view.gd")
const FanHandView = preload("fan_hand_view.gd")
const ManaBarView = preload("mana_bar_view.gd")
const ResultBanner = preload("result_banner.gd")

const ArenaTitle = preload("arena_title.gd")
const HandLayout = preload("hand_layout.gd")

const FAN_MANA_Y := 764
const ENEMY := 1
const MILLI := 1000
const TEXT_Y := Layout.SAFE_TOP + 4

var _bridge_x := 300
var sim
var clock
var local_team := 0
var hand: Node2D # CardHandView (null when no deck is given)
var mana_bar: Node2D
var banner: Node2D
var _canvas := Node2D.new()
var _clock_label: Label
var _tick_label: Label
var _enemy_label: Label
var _last_draw_key := ""
var arena := 0 # ladder arena shown at the top; 0 = tick counter instead
var title: Node2D
var _fan := false # 3D battle: the map shows behind the HUD


## `deck`/`input` may be null (no hand drawn, e.g. in sim-only tests).
func setup(p_sim, p_clock, deck = null, input = null, provider = null, p_local_team: int = 0) -> void:
	sim = p_sim
	clock = p_clock
	local_team = p_local_team
	layer = 10
	Layout.configure(sim.config)
	add_child(_canvas)
	_canvas.draw.connect(_draw_canvas)
	_clock_label = _add(PixelFont.label("", C.HUD_TEXT, Vector2(8, TEXT_Y)))
	_enemy_label = _add(PixelFont.label("", C.TEAM[ENEMY], Vector2(132, TEXT_Y)))
	# Three markers need more room before the label on the right.
	_bridge_x = 300 if sim.arena.bridge_count() < 3 else 288
	_add(PixelFont.label("다리", C.HUD_DIM, Vector2(_bridge_x, TEXT_Y)))
	_tick_label = _add(PixelFont.label("", C.HUD_DIMMER, Vector2(372, TEXT_Y)))
	mana_bar = ManaBarView.new()
	mana_bar.setup(sim, local_team)
	add_child(mana_bar)
	if deck != null:
		_fan = "dial" in input # rotating fan: mana bar moves above the cards
		if _fan:
			mana_bar.position.y = FAN_MANA_Y - HandLayout.mana_y()
		hand = FanHandView.new() if _fan else CardHandView.new()
		hand.setup(sim, deck, input, provider, local_team)
		add_child(hand)
	banner = ResultBanner.new()
	add_child(banner)
	title = ArenaTitle.new()
	add_child(title)
	sim.tick_finished.connect(_on_tick)
	refresh()


func show_arena(number: int, text: String) -> void:
	arena = number
	_tick_label.text = "아레나 %d" % number
	_tick_label.add_theme_color_override("font_color", C.HUD_TEXT)
	title.show_title(text)


func show_next(text: String) -> void:
	title.show_hint(text)


func _add(node: Node) -> Node:
	add_child(node)
	return node


func _on_tick(_tick: int, events: Array) -> void:
	for ev in events:
		if ev["type"] == "match_over":
			banner.show_result(ev["winner"], ev["reason"], local_team)


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if sim == null:
		return
	var secs: int = (sim.ticks_left() + 19) / 20
	var period := "연장 " if sim.is_overtime() else ""
	_clock_label.text = "%s%d:%02d" % [period, secs / 60, secs % 60]
	_clock_label.add_theme_color_override("font_color",
			C.TEAM[ENEMY] if sim.is_overtime() or secs <= 10 else C.HUD_TEXT)
	_enemy_label.text = "적 마나 %d" % (sim.mana_of(ENEMY) / MILLI)
	if arena == 0:
		_tick_label.text = "틱%05d" % sim.tick # debug readout
	mana_bar.refresh()
	if hand != null:
		hand.refresh()
	var key := ""
	for i in sim.arena.bridge_count():
		key += "%d|" % sim.bridge_owner(i)
	if key != _last_draw_key:
		_last_draw_key = key
		_canvas.queue_redraw()


func _draw_canvas() -> void:
	var hy := Layout.hand_y()
	if _fan:
		_shade(0, Layout.ARENA_Y + 14, 0.62, 0.0)
		_shade(hy - 26, hy + 14, 0.0, 0.34)
		_shade(hy + 14, Layout.SCREEN_H, 0.34, 0.5)
		_draw_bridges()
		return
	_canvas.draw_rect(Rect2(0, 0, Layout.SCREEN_W, Layout.ARENA_Y), C.HUD_BG)
	_canvas.draw_rect(Rect2(0, Layout.ARENA_Y - 1, Layout.SCREEN_W, 1), C.HUD_LINE)
	_canvas.draw_rect(Rect2(0, hy, Layout.SCREEN_W, Layout.SCREEN_H - hy), C.HUD_BG)
	_canvas.draw_rect(Rect2(0, hy, Layout.SCREEN_W, 1), C.HUD_LINE)
	_draw_bridges()


## Soft dark band over the map so cards and text stay readable.
func _shade(y0: float, y1: float, a0: float, a1: float) -> void:
	var top := Color(0.03, 0.04, 0.08, a0)
	var low := Color(0.03, 0.04, 0.08, a1)
	var w := float(Layout.SCREEN_W)
	_canvas.draw_polygon([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)], [top, top, low, low])


func _draw_bridges() -> void:
	if sim == null:
		return
	for i in sim.arena.bridge_count():
		var x: int = _bridge_x + 30 + i * (18 if sim.arena.bridge_count() < 3 else 14)
		_canvas.draw_rect(Rect2(x, TEXT_Y + 3, 12, 11), C.OUTLINE)
		_canvas.draw_rect(Rect2(x + 1, TEXT_Y + 4, 10, 9), BridgeFlagsView.team_color(sim.bridge_owner(i)))
