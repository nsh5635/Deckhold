extends RefCounted
## Ground movement for one idle unit per call: choose a goal, then take one
## speed-limited step toward the next routed waypoint (bridges only).
## Goal: the current target if any; otherwise the enemy side tower of the
## unit's lane, and once that is gone the enemy keep. Other towers on the
## way are walked around (tower_avoidance.gd).
## Stepped walking: a def with walk_step = N > 1 moves only on every N-th
## walking tick (walk_elapsed % N == 0), by step_fx at once, so the body
## moves exactly when the walk animation frame changes (no foot sliding).
## The caller resets walk_elapsed to 0 whenever the unit does not walk.

const Arena = preload("arena.gd")
const Entity = preload("sim_entity.gd")
const TowerAvoidance = preload("tower_avoidance.gd")

var arena


func _init(p_arena) -> void:
	arena = p_arena


## `towers` = living towers and buildings (obstacles to walk around).
func move(u, by_id: Dictionary, entities: Array, towers: Array) -> void:
	var goal_e = null
	if u.target_id != 0 and by_id.has(u.target_id):
		goal_e = by_id[u.target_id]
	else:
		goal_e = lane_objective(u, entities)
	if goal_e == null:
		u.walk_elapsed = 0
		return
	var forward: int = Arena.SIDE_TOP if u.team == 0 else Arena.SIDE_BOTTOM
	var wp: Vector2i = arena.next_waypoint(u.pos, goal_e.pos, u.lane, forward)
	wp = TowerAvoidance.detour(u.pos, wp, u.radius, towers, goal_e.id, arena)
	var n: int = u.def.get("walk_step", 1)
	if n <= 1:
		u.pos = _dry(u.pos, Arena.step_toward(u.pos, wp, u.def["speed"]))
	elif u.walk_elapsed % n == 0:
		u.pos = _dry(u.pos, Arena.step_toward(u.pos, wp, u.def["step_fx"]))
	u.walk_elapsed += 1


## A detour may lead across the corner between bridge and bank: go along the
## edge instead of through the water.
func _dry(from: Vector2i, to: Vector2i) -> Vector2i:
	for p in [to, Vector2i(from.x, to.y), Vector2i(to.x, from.y)]:
		if arena.is_walkable(p.x, p.y):
			return p
	return from


## Enemy side tower on the unit's lane, else the enemy keep, else null.
static func lane_objective(u, entities: Array):
	var keep = null
	for e in entities:
		if e.kind != Entity.Kind.TOWER or e.team == u.team or not e.is_alive():
			continue
		if e.tower_kind == "side" and e.lane == u.lane:
			return e
		if e.tower_kind == "keep":
			keep = e
	return keep
