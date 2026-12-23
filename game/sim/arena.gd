extends RefCounted
## Arena geometry and ground routing. Pure integer math.
## Sides: 0 = top half, 1 = river band, 2 = bottom half.
## Team 0 deploys on the bottom half, team 1 on the top half.

const SIDE_TOP := 0
const SIDE_RIVER := 1
const SIDE_BOTTOM := 2
const OPEN_ROWS := 6 # depth of the ground a fallen side tower opens, from the river

var tile: int
var cols: int
var rows: int
var river_top: int # top edge line of the river
var river_bottom: int # bottom edge line of the river
# The river band is the OPEN interval (river_top, river_bottom): the edge
# lines count as bank. This keeps the rule mirror-symmetric (y -> H - y), so
# both teams cross in exactly the same number of ticks.
var bridge_x0: Array[int] = [] # inclusive
var bridge_x1: Array[int] = [] # exclusive
# Tower footprints from config, in config order (= tower entity order).
# Each: {team, kind, lane, rect: Rect2i} with rect in fixed-point units.
var _towers: Array = []


func _init(cfg: Dictionary) -> void:
	tile = cfg["tile"]
	cols = cfg["arena_cols"]
	rows = cfg["arena_rows"]
	river_top = (cfg["river_rows"][0] - 1) * tile
	river_bottom = cfg["river_rows"][1] * tile
	for pair in cfg["bridge_cols"]:
		bridge_x0.append((pair[0] - 1) * tile)
		bridge_x1.append(pair[1] * tile)
	for t in cfg["towers"]:
		var half: int = t["size"] / 2
		_towers.append({"team": t["team"], "kind": t["kind"], "lane": t["lane"],
				"rect": Rect2i(t["x"] - half, t["y"] - half, t["size"], t["size"])})


# --- read-only geometry for the view -----------------------------------------

## The river band as a rect (full width, edge lines count as bank).
func river_rect() -> Rect2i:
	return Rect2i(0, river_top, width(), river_bottom - river_top)


## Walkable deck of bridge i.
func bridge_rect(i: int) -> Rect2i:
	return Rect2i(bridge_x0[i], river_top, bridge_x1[i] - bridge_x0[i], river_bottom - river_top)


func tower_count() -> int:
	return _towers.size()


## Copy of tower slot i: {team, kind ("side"/"keep"), lane (-1 for keeps), rect}.
func tower_slot(i: int) -> Dictionary:
	return _towers[i].duplicate()


func tower_slots() -> Array:
	var out: Array = []
	for t in _towers:
		out.append(t.duplicate())
	return out


func width() -> int:
	return cols * tile


func height() -> int:
	return rows * tile


func bridge_count() -> int:
	return bridge_x0.size()


func bridge_center_x(i: int) -> int:
	return (bridge_x0[i] + bridge_x1[i]) / 2


func tile_center(tx: int, ty: int) -> Vector2i:
	return Vector2i(tx * tile + tile / 2, ty * tile + tile / 2)


func tile_in_bounds(tx: int, ty: int) -> bool:
	return tx >= 0 and tx < cols and ty >= 0 and ty < rows


func side_of(y: int) -> int:
	if y <= river_top:
		return SIDE_TOP
	if y >= river_bottom:
		return SIDE_BOTTOM
	return SIDE_RIVER


## Bridge index under (x, y), or -1 when not on a bridge tile.
func bridge_at(x: int, y: int) -> int:
	if side_of(y) != SIDE_RIVER:
		return -1
	for i in bridge_x0.size():
		if x >= bridge_x0[i] and x < bridge_x1[i]:
			return i
	return -1


## True when a ground unit may stand at (x, y).
func is_walkable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= width() or y >= height():
		return false
	return side_of(y) != SIDE_RIVER or bridge_at(x, y) >= 0


## A team may deploy only on its own half, never on a tower footprint.
func is_deploy_tile(team: int, tx: int, ty: int) -> bool:
	if not tile_in_bounds(tx, ty):
		return false
	var c := tile_center(tx, ty)
	if side_of(c.y) != (SIDE_BOTTOM if team == 0 else SIDE_TOP):
		return false
	for t in _towers: # no deploying onto a tower footprint
		if t["rect"].has_point(c):
			return false
	return true


## Lane of the enemy side tower whose fall lets `team` put units on this tile
## of the enemy half, or -1. Every column belongs to the nearest side tower
## (ties -> lower lane). The rubble itself is free, other towers are not.
func opened_by(team: int, tx: int, ty: int) -> int:
	if not tile_in_bounds(tx, ty):
		return -1
	var c := tile_center(tx, ty)
	if side_of(c.y) != (SIDE_TOP if team == 0 else SIDE_BOTTOM):
		return -1
	if (river_top - c.y if team == 0 else c.y - river_bottom) > OPEN_ROWS * tile:
		return -1
	var lane := -1
	var best := 0
	for t in _towers:
		if t["team"] == team or t["kind"] != "side":
			continue
		var r: Rect2i = t["rect"]
		var d := absi(r.position.x + r.size.x / 2 - c.x)
		if lane < 0 or d < best or (d == best and t["lane"] < lane):
			lane = t["lane"]
			best = d
	for t in _towers:
		if t["rect"].has_point(c) and not (t["team"] != team and t["lane"] == lane):
			return -1
	return lane


## Lane = index of the bridge whose centre is closest in x (ties -> lower).
func lane_of(x: int) -> int:
	var best := 0
	for i in range(1, bridge_x0.size()):
		if absi(bridge_center_x(i) - x) < absi(bridge_center_x(best) - x):
			best = i
	return best


## Next point a ground unit at `pos` should walk to on its way to `goal`.
## Any straight segment pos -> waypoint stays on walkable ground, and so does
## any integer step that stays inside the segment's bounding box.
## `lane` = bridge to use; `forward_side` = enemy half of the walking team.
func next_waypoint(pos: Vector2i, goal: Vector2i, lane: int, forward_side: int) -> Vector2i:
	var s := side_of(pos.y)
	var g := side_of(goal.y)
	if s != SIDE_RIVER and s == g:
		return goal
	var top_y := river_top - tile / 2
	var bottom_y := river_bottom + tile / 2
	if s == SIDE_RIVER:
		var on := bridge_at(pos.x, pos.y)
		if g == SIDE_RIVER and bridge_at(goal.x, goal.y) == on:
			return goal
		var exit_side := g if g != SIDE_RIVER else forward_side
		return Vector2i(bridge_center_x(on), top_y if exit_side == SIDE_TOP else bottom_y)
	# On a bank, goal is across the river or on a bridge.
	var b := lane
	if g == SIDE_RIVER:
		b = bridge_at(goal.x, goal.y)
	var bx := bridge_center_x(b)
	var near_y := top_y if s == SIDE_TOP else bottom_y
	var far_y := bottom_y if s == SIDE_TOP else top_y
	# Within approach_slack() of the bridge's centre line, the straight line
	# to the far side only meets the river on the bridge deck (its x range
	# stays inside the deck). Collision may nudge units off the exact line.
	if absi(pos.x - bx) <= approach_slack(b):
		return Vector2i(bx, far_y)
	return Vector2i(bx, near_y)


## How far off a bridge's centre line a unit may start its crossing.
func approach_slack(b: int) -> int:
	return (bridge_x1[b] - bridge_x0[b]) * 3 / 8


## Moves `pos` up to `speed` units straight toward `target`. The result stays
## inside the bounding box of pos and target (no overshoot).
static func step_toward(pos: Vector2i, target: Vector2i, speed: int) -> Vector2i:
	var dx := target.x - pos.x
	var dy := target.y - pos.y
	var d2 := dx * dx + dy * dy
	if d2 <= speed * speed:
		return target
	var d := isqrt(d2)
	return Vector2i(pos.x + dx * speed / d, pos.y + dy * speed / d)


static func isqrt(n: int) -> int:
	if n <= 0:
		return 0
	# Start from a power of two >= sqrt(n) so Newton needs few steps.
	var x := 1
	var m := n
	while m > 0:
		x <<= 1
		m >>= 2
	var y := (x + n / x) / 2
	while y < x:
		x = y
		y = (x + n / x) / 2
	return x


static func dist2(a: Vector2i, b: Vector2i) -> int:
	var dx := a.x - b.x
	var dy := a.y - b.y
	return dx * dx + dy * dy
