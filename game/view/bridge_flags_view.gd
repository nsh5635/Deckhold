extends Node2D
## One small pixel flag per bridge on the far bank beside it. The cloth shows
## the owner's team colour (grey when neutral) and changes on `bridge_captured`.

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")

const POLE_H := 14
const CLOTH := Vector2i(8, 6) # including 1-px outline

var _arena
var _owners: Array[int] = []


func setup(sim) -> void:
	_arena = sim.arena
	_owners.clear()
	for i in _arena.bridge_count():
		_owners.append(sim.bridge_owner(i))
	queue_redraw()


func set_bridge_owner(bridge: int, team: int) -> void:
	if bridge >= 0 and bridge < _owners.size():
		_owners[bridge] = team
		queue_redraw()


func owner_of(bridge: int) -> int:
	return _owners[bridge]


static func team_color(team: int) -> Color:
	return C.TEAM[team] if team == 0 or team == 1 else C.NEUTRAL


## Pole foot on the top bank, just outside the bridge rail.
func flag_foot(i: int) -> Vector2i:
	var y: int = Layout.ARENA_Y + Layout.fx_len(_arena.river_top) - 1
	if _outward(i) < 0:
		return Vector2i(Layout.ARENA_X + Layout.fx_len(_arena.bridge_x0[i]) - 3, y)
	return Vector2i(Layout.ARENA_X + Layout.fx_len(_arena.bridge_x1[i]) + 2, y)


func _draw() -> void:
	if _arena == null:
		return
	for i in _owners.size():
		var foot := flag_foot(i)
		_draw_flag(foot, _outward(i), team_color(_owners[i]))


## -1 for bridges on the left half (flag flies left), +1 on the right.
func _outward(i: int) -> int:
	return -1 if _arena.bridge_center_x(i) * 2 < _arena.width() else 1


func _draw_flag(foot: Vector2i, dir: int, col: Color) -> void:
	# pole with outline
	draw_rect(Rect2(foot.x - 1, foot.y - POLE_H, 3, POLE_H + 1), C.OUTLINE)
	draw_rect(Rect2(foot.x, foot.y - POLE_H + 1, 1, POLE_H - 1), C.STONE_A)
	# cloth flies outward, away from the bridge
	var x0 := foot.x + 1 if dir > 0 else foot.x - CLOTH.x
	var top := foot.y - POLE_H + 1
	draw_rect(Rect2(x0, top, CLOTH.x, CLOTH.y), C.OUTLINE)
	draw_rect(Rect2(x0 + 1, top + 1, CLOTH.x - 2, CLOTH.y - 2), col)
