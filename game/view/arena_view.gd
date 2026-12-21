extends Node2D
## Flat placeholder terrain, drawn once from code: grass checker, river,
## stone bridges, and a hint line + corner marks for the bottom deploy half.
## Geometry comes read-only from the sim's arena.

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")

var _arena # sim arena (read-only)


func setup(arena) -> void:
	_arena = arena
	queue_redraw()


func _draw() -> void:
	if _arena == null:
		return
	for ty in Layout.ROWS:
		for tx in Layout.COLS:
			_draw_tile(tx, ty)
	_draw_river_edges()
	_draw_deploy_hint()


func _tile_kind(tx: int, ty: int) -> int: # 0 grass, 1 water, 2 bridge
	var cx: int = tx * Layout.TILE_FX + Layout.TILE_FX / 2
	var cy: int = ty * Layout.TILE_FX + Layout.TILE_FX / 2
	if _arena.side_of(cy) != _arena.SIDE_RIVER:
		return 0
	return 2 if _arena.bridge_at(cx, cy) >= 0 else 1


func _draw_tile(tx: int, ty: int) -> void:
	var r := Layout.tile_rect(tx, ty)
	var even := (tx + ty) % 2 == 0
	match _tile_kind(tx, ty):
		0:
			draw_rect(r, C.GRASS_A if even else C.GRASS_B)
			if (tx * 7 + ty * 13) % 5 == 0: # sparse grass tufts
				var p := r.position + Vector2((tx * 5) % 14 + 4, (ty * 3) % 12 + 6)
				draw_rect(Rect2(p, Vector2(1, 2)), C.GRASS_A.darkened(0.18))
				draw_rect(Rect2(p + Vector2(2, -1), Vector2(1, 3)), C.GRASS_A.darkened(0.18))
		1:
			draw_rect(r, C.WATER_A if even else C.WATER_B)
			var wy := 6 + ((tx * 5 + ty * 3) % 3) * 5
			draw_rect(Rect2(r.position + Vector2((tx * 7) % 10 + 3, wy), Vector2(5, 1)), C.WATER_SHINE)
		2:
			_draw_bridge_tile(r, tx)


func _draw_bridge_tile(r: Rect2, tx: int) -> void:
	# 6x6 cobbles, staggered every other row of cobbles.
	for by in 4:
		for bx in 4:
			var shift := 3 if by % 2 == 1 else 0
			var cr := Rect2(r.position + Vector2(bx * 6 - shift, by * 6), Vector2(6, 6)).intersection(r)
			draw_rect(cr, C.STONE_A if (bx + by + tx) % 2 == 0 else C.STONE_B)
	# rails on the outer columns of each bridge span
	var x_fx: int = tx * Layout.TILE_FX
	var b: int = _arena.bridge_at(x_fx + 1, (_arena.river_top + _arena.river_bottom) / 2)
	if b < 0:
		return
	if x_fx == _arena.bridge_x0[b]:
		draw_rect(Rect2(r.position, Vector2(2, r.size.y)), C.STONE_RAIL)
	if x_fx + Layout.TILE_FX == _arena.bridge_x1[b]:
		draw_rect(Rect2(r.position + Vector2(r.size.x - 2, 0), Vector2(2, r.size.y)), C.STONE_RAIL)


func _draw_river_edges() -> void:
	var y0: int = Layout.ARENA_Y + Layout.fx_len(_arena.river_top)
	var y1: int = Layout.ARENA_Y + Layout.fx_len(_arena.river_bottom) - 1
	for tx in Layout.COLS:
		if _tile_kind(tx, _arena.river_top / Layout.TILE_FX) != 1:
			continue
		var x := Layout.ARENA_X + tx * Layout.TILE_PX
		draw_rect(Rect2(x, y0, Layout.TILE_PX, 1), C.WATER_EDGE)
		draw_rect(Rect2(x, y1, Layout.TILE_PX, 1), C.WATER_EDGE)


## Dashed line on the top edge of the bottom (player) half + corner marks.
func _draw_deploy_hint() -> void:
	var y: int = Layout.ARENA_Y + Layout.fx_len(_arena.river_bottom)
	var x := Layout.ARENA_X
	while x < Layout.ARENA_X + Layout.ARENA_W:
		draw_rect(Rect2(x + 1, y, 4, 1), C.DEPLOY_HINT)
		x += 8
	var bottom := Layout.ARENA_Y + Layout.ARENA_H - 1
	var left := Layout.ARENA_X
	var right := Layout.ARENA_X + Layout.ARENA_W - 1
	for corner in [Vector2(left, y), Vector2(right, y), Vector2(left, bottom), Vector2(right, bottom)]:
		var sx := 1 if corner.x == left else -1
		var sy := 1 if corner.y == y else -1
		draw_rect(Rect2(corner.x + (0 if sx > 0 else -5), corner.y, 6, 1).abs(), C.DEPLOY_HINT)
		draw_rect(Rect2(corner.x, corner.y + (0 if sy > 0 else -5), 1, 6).abs(), C.DEPLOY_HINT)
