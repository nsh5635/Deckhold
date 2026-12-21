extends Node2D
## Pixel-dashed outline of where the local player may deploy, shown only
## while a card is selected. Geometry comes from the sim arena (read-only):
## the team's own half (river bank to back edge) plus dashed boxes around the
## team's tower footprints, which are not deployable.

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")

const DASH := 4
const GAP := 3

var _arena
var _team := 0
var active := false:
	set(v):
		if v != active:
			active = v
			visible = v
			queue_redraw()


func setup(arena, team: int) -> void:
	_arena = arena
	_team = team
	visible = false
	queue_redraw()


## The deployable half as a screen rect.
func area_rect() -> Rect2:
	var h: int = _arena.height()
	var r := Rect2i(0, _arena.river_bottom, _arena.width(), h - _arena.river_bottom)
	if _team == 1:
		r = Rect2i(0, 0, _arena.width(), _arena.river_top)
	return Layout.fx_rect(r)


func _draw() -> void:
	if _arena == null or not active:
		return
	var r := area_rect().grow(-1)
	_dashed_rect(r, C.DEPLOY_HINT)
	for slot in _arena.tower_slots():
		if slot["team"] == _team:
			_dashed_rect(Layout.fx_rect(slot["rect"]).grow(-2), C.HUD_DIMMER)


func _dashed_rect(r: Rect2, col: Color) -> void:
	var x0 := int(r.position.x)
	var y0 := int(r.position.y)
	var x1 := int(r.end.x) - 1
	var y1 := int(r.end.y) - 1
	var pitch := DASH + GAP
	for x in range(x0, x1 + 1, pitch):
		var w := mini(DASH, x1 - x + 1)
		draw_rect(Rect2(x, y0, w, 1), col)
		draw_rect(Rect2(x, y1, w, 1), col)
	for y in range(y0, y1 + 1, pitch):
		var hh := mini(DASH, y1 - y + 1)
		draw_rect(Rect2(x0, y, 1, hh), col)
		draw_rect(Rect2(x1, y, 1, hh), col)
