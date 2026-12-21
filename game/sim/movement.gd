extends RefCounted
## Ground movement for one idle unit per call: choose a goal, then take one
## speed-limited step toward the next routed waypoint (bridges only).
## Goal: the current target if any; otherwise the enemy side tower of the
## unit's lane, and once that is gone the enemy keep. Other towers on the
## way are walked around (tower_avoidance.gd).

const Arena = preload("arena.gd")
const Entity = preload("sim_entity.gd")
const TowerAvoidance = preload("tower_avoidance.gd")

var arena


func _init(p_arena) -> void:
	arena = p_arena


## `towers` = living towers (obstacles to walk around).
func move(u, by_id: Dictionary, entities: Array, towers: Array) -> void:
	var goal_e = null
	if u.target_id != 0 and by_id.has(u.target_id):
		goal_e = by_id[u.target_id]
	else:
		goal_e = lane_objective(u, entities)
	if goal_e == null:
		return
	var forward: int = Arena.SIDE_TOP if u.team == 0 else Arena.SIDE_BOTTOM
	var wp: Vector2i = arena.next_waypoint(u.pos, goal_e.pos, u.lane, forward)
	wp = TowerAvoidance.detour(u.pos, wp, u.radius, towers, goal_e.id,
			arena.width(), arena.height())
	u.pos = Arena.step_toward(u.pos, wp, u.def["speed"])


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
