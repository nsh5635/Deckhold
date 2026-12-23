extends RefCounted
## Ground collision. Units are circles (radius from their def); living
## towers are static square obstacles. After movement each tick, overlaps
## are resolved pairwise in ascending id order, `iterations` passes at most.
##
## Push split: each unit of an overlapping pair moves by the overlap times
## the OTHER unit's share of the total mass (heavier moves less). A unit in
## the windup or recovery of an attack is not pushed by allies (infinite
## mass against them) but still separates from enemies. A building is never
## pushed by anyone.
## A push never moves a unit off the arena or into non-bridge river; on a
## bridge it is kept `radius` (capped) inside the rails. A blocked push
## keeps whichever axis is legal, else the unit stays put.
## Integer math only; coincident centres split along a fixed direction
## picked from the pair's ids (mirror-safe: y flips for team 1).

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")

const DIR_ONE := 1024 # fixed-point length of a unit direction vector
const SPREAD := [Vector2i(1024, 0), Vector2i(724, 724), Vector2i(0, 1024), Vector2i(-724, 724),
		Vector2i(-1024, 0), Vector2i(-724, -724), Vector2i(0, -1024), Vector2i(724, -724)]

var arena
var iterations: int
var _towers: Array = [] # living towers during resolve()


func _init(p_arena, cfg: Dictionary) -> void:
	arena = p_arena
	iterations = cfg["separation_iterations"]


## Living towers that legal_position() must respect until the next resolve().
func set_towers(towers: Array) -> void:
	_towers = towers


## `units`: living units in ascending id order. `towers`: living towers.
func resolve(units: Array, towers: Array) -> void:
	_towers = towers
	for it in iterations:
		var moved := false
		var n := units.size()
		for i in n:
			var a = units[i]
			for j in range(i + 1, n):
				var b = units[j]
				var reach: int = a.radius + b.radius # cheap reject before the call
				if absi(b.pos.x - a.pos.x) >= reach or absi(b.pos.y - a.pos.y) >= reach:
					continue
				if _separate_pair(a, b):
					moved = true
		for u in units:
			if u.building:
				continue
			var ur: int = u.radius
			for t in towers:
				var tr: Rect2i = t.rect
				if u.pos.x + ur <= tr.position.x or u.pos.x - ur >= tr.end.x \
						or u.pos.y + ur <= tr.position.y or u.pos.y - ur >= tr.end.y:
					continue # cheap reject before the call
				if _push_out_of_rect(u, tr):
					moved = true
		if not moved:
			return


## Largest remaining overlap between any two units (0 = none). For tests.
static func max_overlap(units: Array) -> int:
	var worst := 0
	for i in units.size():
		for j in range(i + 1, units.size()):
			var a = units[i]
			var b = units[j]
			var gap: int = Arena.isqrt(Arena.dist2(a.pos, b.pos)) - a.radius - b.radius
			worst = maxi(worst, -gap)
	return worst


static func anchored(u) -> bool:
	return u.phase != Entity.Phase.NONE


func _separate_pair(a, b) -> bool:
	var min_d: int = a.radius + b.radius
	var dx: int = b.pos.x - a.pos.x
	var dy: int = b.pos.y - a.pos.y
	var d2 := dx * dx + dy * dy
	if min_d <= 0 or d2 >= min_d * min_d:
		return false
	var allies: bool = a.team == b.team
	var a_fixed: bool = a.building or (allies and anchored(a))
	var b_fixed: bool = b.building or (allies and anchored(b))
	if a_fixed and b_fixed:
		return false
	var d := Arena.isqrt(d2)
	var nx: int
	var ny: int
	if d > 0:
		nx = dx * DIR_ONE / d
		ny = dy * DIR_ONE / d
	else: # coincident: spread allies in 8 directions (y flipped for team 1)
		var k: int = (a.id + b.id) % 8 if allies else 0
		nx = SPREAD[k].x
		ny = SPREAD[k].y * (-1 if a.team == 1 else 1)
	if allies and d * 2 < min_d: # deep overlap (e.g. a stack): skew the
		# push sideways a little so a pile spreads in 2D, not along one line.
		var skew: int = ((a.id + b.id) % 3 - 1) * (-1 if a.team == 1 else 1)
		var px := -ny * skew / 2
		var py := nx * skew / 2
		nx += px
		ny += py
	var overlap := min_d - d + 1 # +1 beats integer truncation
	var total: int = a.mass + b.mass
	var share_a: int = (overlap * b.mass + total - 1) / total # ceil: heavy units still yield
	if a_fixed:
		share_a = 0
	elif b_fixed:
		share_a = overlap
	var moved := _push(a, Vector2i(-nx * share_a / DIR_ONE, -ny * share_a / DIR_ONE))
	# Whatever a could not take (wall, water, tower) goes to b, then back.
	if not b_fixed and _push(b, Vector2i(nx, ny) * _overlap(a, b) / DIR_ONE):
		moved = true
	if not a_fixed and _push(a, Vector2i(-nx, -ny) * _overlap(a, b) / DIR_ONE):
		moved = true
	return moved


static func _overlap(a, b) -> int:
	var d := Arena.isqrt(Arena.dist2(a.pos, b.pos))
	return maxi(0, a.radius + b.radius - d + 1)


## Pushes unit `u` out of a closed rect (fixed-point) if its circle overlaps.
func _push_out_of_rect(u, r: Rect2i) -> bool:
	var p: Vector2i = u.pos
	var q := Vector2i(clampi(p.x, r.position.x, r.end.x), clampi(p.y, r.position.y, r.end.y))
	var dx := p.x - q.x
	var dy := p.y - q.y
	var d2 := dx * dx + dy * dy
	var rad: int = u.radius
	if d2 > 0:
		if d2 >= rad * rad:
			return false
		var d := Arena.isqrt(d2)
		var push := rad - d
		return _push(u, Vector2i(dx * push / d, dy * push / d))
	# Centre inside (or on) the footprint: leave by the nearest side.
	# Ties between top and bottom go toward the unit's own half (mirror-safe).
	var to_left := p.x - r.position.x
	var to_right := r.end.x - p.x
	var to_top := p.y - r.position.y
	var to_bottom := r.end.y - p.y
	var best_y := to_bottom if (to_bottom < to_top or (to_bottom == to_top and u.team == 0)) else -to_top
	var best_x := -to_left if to_left <= to_right else to_right
	if absi(best_x) < absi(best_y):
		return _push(u, Vector2i(best_x + (rad if best_x > 0 else -rad), 0))
	return _push(u, Vector2i(0, best_y + (rad if best_y > 0 else -rad)))


func _push(u, delta: Vector2i) -> bool:
	if delta == Vector2i.ZERO:
		return false
	var p := legal_position(u, u.pos + delta)
	if p == u.pos:
		return false
	u.pos = p
	return true


## Where `u` ends up if pushed toward `want`: inside the arena (radius
## margin, mirror-symmetric), never in water, kept inside bridge rails.
func legal_position(u, want: Vector2i) -> Vector2i:
	var lo_x := clampi(u.radius, 1, arena.width() / 2)
	var lo_y := clampi(u.radius, 1, arena.height() / 2)
	var p := Vector2i(clampi(want.x, lo_x, arena.width() - lo_x),
			clampi(want.y, lo_y, arena.height() - lo_y))
	if arena.is_walkable(p.x, p.y) and not _in_tower(p, u.radius, u.pos):
		return _inside_rails(u, p) # common case: no allocation
	for c in [Vector2i(p.x, u.pos.y), Vector2i(u.pos.x, p.y)]:
		if arena.is_walkable(c.x, c.y) and not _in_tower(c, u.radius, u.pos):
			return _inside_rails(u, c)
	return u.pos


## True when a circle at `p` would cut deeper into a tower than at `from`.
func _in_tower(p: Vector2i, radius: int, from: Vector2i) -> bool:
	for t in _towers:
		var tr: Rect2i = t.rect
		if p.x + radius <= tr.position.x or p.x - radius >= tr.end.x \
				or p.y + radius <= tr.position.y or p.y - radius >= tr.end.y:
			continue
		var zone: Rect2i = tr.grow(radius)
		if _strictly_inside(p, zone) and not _strictly_inside(from, zone):
			return true
	return false


static func _strictly_inside(p: Vector2i, r: Rect2i) -> bool:
	return p.x > r.position.x and p.x < r.end.x and p.y > r.position.y and p.y < r.end.y


func _inside_rails(u, p: Vector2i) -> Vector2i:
	var b: int = arena.bridge_at(p.x, p.y)
	if b < 0:
		return p
	var x0: int = arena.bridge_x0[b]
	var x1: int = arena.bridge_x1[b]
	var inset := mini(u.radius, (x1 - x0) / 2 - 1)
	return Vector2i(clampi(p.x, x0 + inset, x1 - 1 - inset), p.y)
