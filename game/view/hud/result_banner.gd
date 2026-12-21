extends Node2D
## Match result ribbon across the arena: 승리 / 패배 / 무승부 in Galmuri at an
## integer 4x scale (stays pixel-crisp), plus the reason in 1x text.
## Hidden until show_result().

const Layout = preload("../layout.gd")
const C = preload("../view_colors.gd")
const PixelFont = preload("pixel_font.gd")

const BAND_H := 84
const SCALE := 4
const REASONS := {"keep": "왕성 파괴", "time": "시간 종료 · 탑 수 우세",
		"overtime_tower": "연장전 · 탑 파괴", "overtime_end": "연장전 종료 · 남은 체력"}

var _title := ""
var _reason := ""
var _band := C.BANNER_DRAW
var _age := 0


func _ready() -> void:
	visible = false


## winner: 0/1 team or 2 draw; seen from `local_team`.
func show_result(winner: int, reason: String, local_team: int) -> void:
	if winner == 2:
		_title = "무승부"
		_band = C.BANNER_DRAW
	elif winner == local_team:
		_title = "승리"
		_band = C.BANNER_WIN
	else:
		_title = "패배"
		_band = C.BANNER_LOSE
	_reason = REASONS.get(reason, reason)
	_age = 0
	visible = true
	queue_redraw()


func title() -> String:
	return _title if visible else ""


func _process(_delta: float) -> void:
	if visible and _age < 12:
		_age += 1
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var cy := Layout.ARENA_Y + Layout.arena_h() / 2
	# Band grows open over the first frames (whole-pixel steps).
	var h := mini(BAND_H, 8 + _age * 8)
	var top := cy - h / 2
	draw_rect(Rect2(0, top - 3, Layout.SCREEN_W, h + 6), C.OUTLINE)
	draw_rect(Rect2(0, top - 2, Layout.SCREEN_W, 2), C.GOLD)
	draw_rect(Rect2(0, top + h, Layout.SCREEN_W, 2), C.GOLD)
	draw_rect(Rect2(0, top, Layout.SCREEN_W, h), _band)
	draw_rect(Rect2(0, top, Layout.SCREEN_W, 1), C.GOLD_DARK)
	if h < BAND_H:
		return
	var font := PixelFont.get_font()
	var tw := font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.SIZE).x
	var tx := floorf((Layout.SCREEN_W - tw * SCALE) / 2.0 / SCALE)
	draw_set_transform(Vector2(0, top + 2), 0.0, Vector2(SCALE, SCALE))
	draw_string(font, Vector2(tx + 1, 13), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.SIZE, C.OUTLINE)
	draw_string(font, Vector2(tx, 12), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.SIZE, C.HUD_TEXT)
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(0, top + h - 8), _reason, HORIZONTAL_ALIGNMENT_CENTER,
			Layout.SCREEN_W, PixelFont.SIZE, C.TEAM_LIGHT)
