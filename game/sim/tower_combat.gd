extends RefCounted
## Tower attacks. A tower with no attack running picks the nearest living
## enemy unit whose circle is within `range` of the tower's footprint
## (ties -> lower id), then runs the same cycle as units:
## WINDUP (windup_ticks) -> hit -> RECOVERY until cycle_ticks.
## If the target dies or leaves range during windup the attack is cancelled.
## Hits are instant for now and only queued here; sim.gd applies them.

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")


func tick_tower(t, entities: Array, by_id: Dictionary, tick: int,
		hits: Array, events: Array) -> void:
	if t.phase == Entity.Phase.WINDUP and not in_range(t, by_id.get(t.target_id)):
		events.append({"type": "attack_cancel", "tick": tick, "id": t.id,
				"target": t.target_id})
		_reset(t)
	if t.phase != Entity.Phase.NONE:
		t.phase_elapsed += 1
		if t.phase == Entity.Phase.WINDUP and t.phase_elapsed >= t.def["windup_ticks"]:
			# TODO(projectiles): spawn an arrow/bolt entity instead of hitting instantly.
			hits.append({"tick": tick, "attacker": t.id, "target": t.target_id,
					"damage": t.def["damage"]})
			t.phase = Entity.Phase.RECOVERY
		if t.phase == Entity.Phase.RECOVERY and t.phase_elapsed >= t.def["cycle_ticks"]:
			_reset(t)
	if t.phase != Entity.Phase.NONE:
		return
	var target_id := nearest_target(t, entities)
	if target_id == 0:
		return
	t.target_id = target_id
	t.locked = true
	t.phase = Entity.Phase.WINDUP
	t.phase_elapsed = 0
	events.append({"type": "attack_start", "tick": tick, "id": t.id, "target": target_id})


## True when unit `u` is alive and its circle is within the tower's range.
func in_range(t, u) -> bool:
	if u == null or not u.is_alive() or u.is_tower():
		return false
	var reach: int = t.def["range"] + u.radius
	return Arena.dist2(u.pos, t.contact_point(u.pos)) <= reach * reach


func nearest_target(t, entities: Array) -> int:
	var best_id := 0
	var best_d2 := 0
	for e in entities:
		if e.team == t.team or not in_range(t, e):
			continue
		var d2 := Arena.dist2(e.pos, t.contact_point(e.pos))
		if best_id == 0 or d2 < best_d2:
			best_id = e.id
			best_d2 = d2
	return best_id


func _reset(t) -> void:
	t.phase = Entity.Phase.NONE
	t.phase_elapsed = 0
	t.target_id = 0
	t.locked = false
