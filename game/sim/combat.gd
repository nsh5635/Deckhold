extends RefCounted
## Target acquisition, target lock and the attack cycle of one unit.
## Distances to towers are measured to the nearest point of their footprint.
## Targeting: while chasing, a unit re-picks the nearest enemy in sight every
## tick. Once an attack starts the target is locked until it dies or moves
## beyond attack reach + lock_margin.
## Attack cycle: WINDUP (windup_ticks) -> hit -> RECOVERY until cycle_ticks.
## The tick an attack starts is elapsed 0; the hit is queued when
## elapsed == windup_ticks, so it lands exactly windup_ticks after the start.
## Hits are only queued here; sim.gd applies them after all units acted.

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")

var sight_range: int
var lock_margin: int


func _init(cfg: Dictionary) -> void:
	sight_range = cfg["sight_range"]
	lock_margin = cfg["lock_margin"]


## Runs combat for one active unit. Returns true when the unit is idle
## (not attacking) and may move this tick.
## `entities` must be in ascending id order; `by_id` maps id -> entity.
func tick_unit(u, entities: Array, by_id: Dictionary, tick: int,
		hits: Array, events: Array) -> bool:
	_validate_target(u, by_id, tick, events)
	_advance_attack(u, tick, hits)
	if u.target_id == 0:
		u.target_id = acquire_target(u, entities)
	if u.phase != Entity.Phase.NONE:
		return false
	if u.target_id != 0 and in_attack_range(u, by_id[u.target_id]):
		u.phase = Entity.Phase.WINDUP
		u.phase_elapsed = 0
		u.locked = true
		events.append({"type": "attack_start", "tick": tick, "id": u.id,
				"target": u.target_id})
		return false
	return true


func attack_reach(u, t) -> int:
	return u.def["range"] + u.radius + t.radius


func in_attack_range(u, t) -> bool:
	var reach := attack_reach(u, t)
	return Arena.dist2(u.pos, t.contact_point(u.pos)) <= reach * reach


## Nearest living enemy within sight; ties go to the lower id.
func acquire_target(u, entities: Array) -> int:
	var best_id := 0
	var best_d2 := sight_range * sight_range + 1
	var team: int = u.team
	var ux: int = u.pos.x
	var uy: int = u.pos.y
	for e in entities:
		if e.team == team or e.state == Entity.State.DEAD:
			continue
		# TODO(flying): skip targets on a layer this unit cannot hit.
		var p: Vector2i = e.pos if e.kind == Entity.Kind.UNIT else e.contact_point(u.pos)
		var dx: int = p.x - ux
		var dy: int = p.y - uy
		if dx > sight_range or dx < -sight_range or dy > sight_range or dy < -sight_range:
			continue
		var d2 := dx * dx + dy * dy
		if d2 < best_d2:
			best_d2 = d2
			best_id = e.id
	return best_id


## Clears an unlocked target; drops a lock when the target is gone or beyond range + lock margin.
## Losing the target during windup cancels the attack (no damage).
func _validate_target(u, by_id: Dictionary, tick: int, events: Array) -> void:
	if u.target_id == 0:
		return
	if not u.locked:
		u.target_id = 0 # chasing: re-acquire below
		return
	var t = by_id.get(u.target_id)
	var keep := false
	if t != null and t.is_alive():
		var limit := attack_reach(u, t) + lock_margin
		keep = Arena.dist2(u.pos, t.contact_point(u.pos)) <= limit * limit
	if keep:
		return
	if u.phase == Entity.Phase.WINDUP:
		u.phase = Entity.Phase.NONE
		u.phase_elapsed = 0
		events.append({"type": "attack_cancel", "tick": tick, "id": u.id,
				"target": u.target_id})
	u.target_id = 0
	u.locked = false


func _advance_attack(u, tick: int, hits: Array) -> void:
	if u.phase == Entity.Phase.NONE:
		return
	u.phase_elapsed += 1
	if u.phase == Entity.Phase.WINDUP and u.phase_elapsed >= u.def["windup_ticks"]:
		# TODO(projectiles): ranged units would spawn a projectile here.
		hits.append({"tick": tick, "attacker": u.id, "target": u.target_id,
				"damage": u.def["damage"]})
		u.phase = Entity.Phase.RECOVERY
	if u.phase == Entity.Phase.RECOVERY and u.phase_elapsed >= u.def["cycle_ticks"]:
		u.phase = Entity.Phase.NONE
		u.phase_elapsed = 0
