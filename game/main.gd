extends Node2D
## Grid-sanity scene: 18x32 board of 24px tiles, river + bridges, version label.
## Pure drawing only — no game rules live here.

const COLS := 18
const ROWS := 32
const TILE := 24
const BOARD_TOP := 96
const RIVER_ROWS: Array[int] = [15, 16]          # 1-based rows 16-17
const BRIDGE_COLS: Array[int] = [2, 3, 14, 15]   # 1-based cols 3-4, 15-16

const C_LIGHT := Color8(74, 120, 64)
const C_DARK := Color8(62, 104, 54)
const C_RIVER_A := Color8(52, 98, 172)
const C_RIVER_B := Color8(44, 86, 156)
const C_BRIDGE_A := Color8(132, 92, 54)
const C_BRIDGE_B := Color8(116, 80, 46)

const FONT_PATH := "res://game/ui/fonts/Galmuri11-Bold.ttf"
const VERSION_TEXT := "Deckhold 0.1.0"

var _origin := Vector2i.ZERO


func _ready() -> void:
	var view_w := int(get_viewport_rect().size.x)
	_origin = Vector2i((view_w - COLS * TILE) >> 1, BOARD_TOP)
	_add_label()
	queue_redraw()


func _draw() -> void:
	for row in ROWS:
		for col in COLS:
			var rect := Rect2(Vector2(_origin + Vector2i(col, row) * TILE), Vector2(TILE, TILE))
			draw_rect(rect, _tile_color(col, row))


func _tile_color(col: int, row: int) -> Color:
	var even := (col + row) % 2 == 0
	if row in RIVER_ROWS:
		if col in BRIDGE_COLS:
			return C_BRIDGE_A if even else C_BRIDGE_B
		return C_RIVER_A if even else C_RIVER_B
	return C_LIGHT if even else C_DARK


func _add_label() -> void:
	var label := Label.new()
	label.name = "VersionLabel"
	label.text = VERSION_TEXT
	label.position = Vector2(_origin.x, 64)
	var font := load(FONT_PATH) as FontFile
	if font:
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 12)
	add_child(label)
