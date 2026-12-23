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
	# A building stands on the way onto a wide bridge: aim for its far end.
	var bank: bool = wp.y == arena.river_top - arena.tile / 2 or wp.y == arena.river_bottom + arena.tile / 2
	if bank and arena.side_of(pos.y) == arena.side_of(wp.y):
		for t in towers:
			if t.building and t.id != ignore_id and _inside(wp, t.rect.grow(radius - 1)):
				wp.y = arena.river_top if wp.y > arena.river_bottom else arena.river_bottom
				break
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
		# More than one corner to go: look at all obstacles at once.
		for o in towers:
			if o.id != ignore_id and (segment_hits_rect(pos, best, o.rect.grow(radius - 1)) \
					or segment_hits_rect(best, wp, o.rect.grow(radius - 1))):
				return _around_all(pos, wp, best, radius, towers, ignore_id, arena)
		return best
	return wp


## First corner of the shortest way past every obstacle (A* over their
## corners), or `fallback` when there is none.
static func _around_all(pos: Vector2i, wp: Vector2i, fallback: Vector2i, radius: int,
		towers: Array, ignore_id: int, arena) -> Vector2i:
	var zones: Array[Rect2i] = []
	var grown: Array[Rect2i] = []
	var from := 0
	for i in arena.bridge_count() + 1: # the water between the bridges
		var to: int = arena.bridge_x0[i] if i < arena.bridge_count() else arena.width()
		if to > from:
			zones.append(Rect2i(from, arena.river_top + 1, to - from - 1, arena.river_bottom - arena.river_top - 2))
		if i < arena.bridge_count():
			from = arena.bridge_x1[i]
	for t in towers:
		if t.id == ignore_id:
			continue
		var z: Rect2i = t.rect.grow(radius - 1)
		if not _inside(pos, z): # pushed into a wall: may walk out of it
			zones.append(z)
		grown.append(t.rect.grow(radius + CLEARANCE))
	var nodes: Array[Vector2i] = [pos, wp]
	for r in grown:
		# Near side first, so that both teams break ties the same way.
		var ys := [r.end.y, r.position.y] if wp.y < pos.y else [r.position.y, r.end.y]
		for y in ys:
			for x in [r.position.x, r.end.x]:
				var cc := Vector2i(clampi(x, radius, arena.width() - radius), clampi(y, radius, arena.height() - radius))
				if cc != pos and arena.is_walkable(cc.x, cc.y) and not _in_any(cc, zones):
					nodes.append(cc)
	var n := nodes.size()
	var cost: Array[int] = [] # way so far, -1 = not reached
	var left: Array[int] = [] # straight distance to wp
	var first: Array[int] = [] # the first corner on the way to each node
	var done: Array[bool] = []
	for i in n:
		cost.append(-1)
		left.append(Arena.isqrt(Arena.dist2(nodes[i], wp)))
		first.append(i)
		done.append(false)
	cost[0] = 0
	while true:
		var at := -1
		for i in n:
			if not done[i] and cost[i] >= 0 and (at < 0 or cost[i] + left[i] < cost[at] + left[at]):
				at = i
		if at < 0:
			return fallback
		if at == 1:
			return nodes[first[1]]
		done[at] = true
		for i in range(1, n):
			if done[i]:
				continue
			var way := cost[at] + Arena.isqrt(Arena.dist2(nodes[at], nodes[i]))
			if cost[i] >= 0 and way >= cost[i]:
				continue
			if _crosses_any(nodes[at], nodes[i], zones):
				continue
			cost[i] = way
			first[i] = i if at == 0 else first[at]
	return fallback


static func _in_any(p: Vector2i, zones: Array[Rect2i]) -> bool:
	for z in zones:
		if _inside(p, z):
			return true
	return false


static func _crosses_any(a: Vector2i, b: Vector2i, zones: Array[Rect2i]) -> bool:
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	for z in zones:
		if x1 < z.position.x or x0 > z.end.x or y1 < z.position.y or y0 > z.end.y:
			continue
		if segment_hits_rect(a, b, z):
			return true
	return false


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
