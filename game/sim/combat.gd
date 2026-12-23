extends RefCounted
## Target acquisition, target lock and the attack cycle of one unit.
## Distances to towers are measured to the nearest point of their footprint.
## Targeting: while chasing, a unit re-picks the nearest enemy in sight every
## tick. Once an attack starts the target is locked until it dies or moves
## beyond attack reach + lock_margin. A taunting enemy nearby goes first: a
## chasing unit picks it at once, a fighting one when its attack has ended.
## Attacks are data-driven (attack_patterns.gd) and run by attack_runner.gd:
## WINDUP until the first hit, RECOVERY after it. A unit in a forced state
## (unit_status.gd: fall / getup / knockback) does nothing else.
## Hits are only queued; sim.gd applies them after all units acted.

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")
const AttackRunner = preload("attack_runner.gd")
const UnitStatus = preload("unit_status.gd")
const CardEffects = preload("card_effects.gd")

var sight_range: int
var lock_margin: int
var status # UnitStatus
var runner # AttackRunner


## `legal` = func(u, want: Vector2i) -> Vector2i, a walkable spot (drift, knockback).
func _init(cfg: Dictionary, legal: Callable) -> void:
	sight_range = cfg["sight_range"]
	lock_margin = cfg["lock_margin"]
	status = UnitStatus.new(legal)
	runner = AttackRunner.new(self, status, legal)


## Runs combat for one active unit. Returns true when the unit is idle
## (not attacking) and may move this tick.
## `entities` must be in ascending id order; `by_id` maps id -> entity.
func tick_unit(u, entities: Array, by_id: Dictionary, tick: int,
		hits: Array, events: Array) -> bool:
	if u.status != Entity.Status.NONE:
		status.tick(u, tick, events)
		if u.status != Entity.Status.NONE:
			return false # still down; a unit freed this tick acts at once
	_validate_target(u, by_id, tick, events)
	if u.phase != Entity.Phase.NONE:
		runner.advance(u, entities, by_id, tick, hits, events)
		if u.status != Entity.Status.NONE:
			return false # the attack ended in a forced follow-up state
	if u.locked and u.phase == Entity.Phase.NONE:
		_yield_to_taunt(u, entities, by_id)
	if u.target_id == 0:
		u.target_id = CardEffects.taunter(u, entities)
	if u.target_id == 0:
		u.target_id = acquire_target(u, entities)
	if u.phase != Entity.Phase.NONE:
		return false
	if u.target_id != 0 and in_attack_range(u, by_id[u.target_id]):
		runner.start(u, entities, by_id, tick, hits, events)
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
		AttackRunner.stop(u)
		events.append({"type": "attack_cancel", "tick": tick, "id": u.id,
				"target": u.target_id})
	u.target_id = 0
	u.locked = false


## Drops the target of a unit between two attacks when an enemy taunts it,
## unless it is fighting a taunting enemy already.
func _yield_to_taunt(u, entities: Array, by_id: Dictionary) -> void:
	var t = by_id.get(u.target_id)
	if (t == null or not t.taunts) and CardEffects.taunter(u, entities) != 0:
		u.target_id = 0
		u.locked = false


## Applies queued hits in order: damage x the target's damage_taken_pct,
## a hit event each, and knockback for heavy hits on survivors. A kill by a
## piercing unit adds one more hit ("pierce": true) with the damage left.
func apply_hits(hits: Array, entities: Array, by_id: Dictionary, tick: int, events: Array) -> void:
	var queue := hits.duplicate()
	while not queue.is_empty():
		var h: Dictionary = queue.pop_front()
		var t = by_id.get(h["target"])
		if t == null or not t.is_alive():
			continue
		var dmg: int = h["damage"] * status.taken_pct(t) / 100
		var hp_before: int = t.hp
		t.hp -= dmg
		var ev := {"type": "hit", "tick": tick, "attacker": h["attacker"],
				"target": h["target"], "damage": dmg, "hp_left": t.hp}
		if h.has("index"): # unit attacks: which hit of which attack
			ev["attack"] = h["attack"]
			ev["index"] = h["index"]
			ev["heavy"] = h["heavy"]
		if h.has("pierce"):
			ev["pierce"] = true
		events.append(ev)
		if hp_before > 0 and t.hp < 0 and not h.has("pierce"):
			_pierce(h, t, entities, by_id, queue)
		if h.get("heavy", false) and t.hp > 0 and by_id.has(h["attacker"]):
			status.knock(t, by_id[h["attacker"]], tick, events)


## Queues the damage left over from `h` killing `victim` as the next hit.
func _pierce(h: Dictionary, victim, entities: Array, by_id: Dictionary, queue: Array) -> void:
	var a = by_id.get(h["attacker"])
	if a == null or not "pierce" in a.def.get("keywords", []):
		return
	var id := CardEffects.pierce_target(a, victim, entities)
	if id == 0:
		return
	var rest := h.duplicate()
	rest["target"] = id
	rest["damage"] = -victim.hp
	rest["heavy"] = false
	rest["pierce"] = true
	queue.push_front(rest)
