extends RefCounted
## Walking around tower footprints. Separation alone would pin a unit that
## walks squarely into the back of a tower, so movement asks for a detour:
## when the straight line to the waypoint crosses a living tower (other than
## the one being walked to), head for a corner of that tower's footprint
## grown by the unit's radius + CLEARANCE first. Corners are taken from the
## face the unit is on; the one with the shorter total path wins (ties:
## first in fixed order). Integer math only.

const Arena = preload("arena.gd")

const CLEARANCE := 24


## Returns `wp` or a detour corner. `towers` = living tower entities.
static func detour(pos: Vector2i, wp: Vector2i, radius: int, towers: Array,
		ignore_id: int, arena) -> Vector2i:
	var arena_w: int = arena.width()
	var arena_h: int = arena.height()
	for t in towers:
		if t.id == ignore_id:
			continue
		# Zone the unit's centre may not enter (1 smaller so a unit pressed
		# against the wall is outside it and may walk away freely).
		var blocked: Rect2i = t.rect.grow(radius - 1)
		if maxi(pos.x, wp.x) < blocked.position.x or mini(pos.x, wp.x) > blocked.end.x \
				or maxi(pos.y, wp.y) < blocked.position.y or mini(pos.y, wp.y) > blocked.end.y:
			continue # cheap bounding-box reject
		if not segment_hits_rect(pos, wp, blocked):
			continue
		var r: Rect2i = t.rect.grow(radius + CLEARANCE)
		var best := wp
		var best_cost := -1
		for c in _face_corners(pos, t.rect, r):
			var cc := Vector2i(clampi(c.x, radius, arena_w - radius), clampi(c.y, radius, arena_h - radius))
			if not arena.is_walkable(cc.x, cc.y): # a building may stand right at the river
				cc.y = arena.river_top if t.pos.y <= arena.river_top else arena.river_bottom
			if cc == pos:
				continue
			var cost := Arena.isqrt(Arena.dist2(pos, cc)) + Arena.isqrt(Arena.dist2(cc, wp))
			if best_cost < 0 or cost < best_cost:
				best = cc
				best_cost = cost
		return best
	return wp


## Corners of `grown` on the faces of `core` that `p` is outside of.
static func _face_corners(p: Vector2i, core: Rect2i, grown: Rect2i) -> Array[Vector2i]:
	var x0 := grown.position.x
	var y0 := grown.position.y
	var x1 := grown.end.x
	var y1 := grown.end.y
	var out: Array[Vector2i] = []
	if p.y <= core.position.y:
		out.append_array([Vector2i(x0, y0), Vector2i(x1, y0)])
	elif p.y >= core.end.y:
		out.append_array([Vector2i(x0, y1), Vector2i(x1, y1)])
	if p.x <= core.position.x:
		out.append_array([Vector2i(x0, y0), Vector2i(x0, y1)])
	elif p.x >= core.end.x:
		out.append_array([Vector2i(x1, y0), Vector2i(x1, y1)])
	return out


## True when segment a-b touches the closed rect r.
static func segment_hits_rect(a: Vector2i, b: Vector2i, r: Rect2i) -> bool:
	if _inside(a, r) or _inside(b, r):
		return true
	if maxi(a.x, b.x) < r.position.x or mini(a.x, b.x) > r.end.x:
		return false
	if maxi(a.y, b.y) < r.position.y or mini(a.y, b.y) > r.end.y:
		return false
	var c := [Vector2i(r.position.x, r.position.y), Vector2i(r.end.x, r.position.y),
			Vector2i(r.end.x, r.end.y), Vector2i(r.position.x, r.end.y)]
	for i in 4:
		if _segments_cross(a, b, c[i], c[(i + 1) % 4]):
			return true
	return false


static func _inside(p: Vector2i, r: Rect2i) -> bool:
	return p.x >= r.position.x and p.x <= r.end.x and p.y >= r.position.y and p.y <= r.end.y


static func _orient(a: Vector2i, b: Vector2i, c: Vector2i) -> int:
	var v := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	return signi(v)


static func _segments_cross(a: Vector2i, b: Vector2i, c: Vector2i, d: Vector2i) -> bool:
	var o1 := _orient(a, b, c)
	var o2 := _orient(a, b, d)
	var o3 := _orient(c, d, a)
	var o4 := _orient(c, d, b)
	return o1 * o2 <= 0 and o3 * o4 <= 0
