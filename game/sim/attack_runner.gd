extends RefCounted
## Runs a unit's data-driven attack (see attack_patterns.gd): start, the
## per-tick advance, hits on their exact elapsed ticks, forward drift, and
## the forced follow-up states when it ends.
## Elapsed 0 = the tick the attack starts; a hit listed at tick k is queued
## on the tick where elapsed == k. The attack ends on the tick elapsed
## reaches total_ticks, after that tick's hits (legacy defs may hit on it);
## a new attack may start on that same tick.
## The attack used is def.attack_cycle[cycle_pos]; cycle_pos advances by
## one (wrapping) every time an attack starts; a rally may leave one out
## (card_effects.gd). No randomness.
## Hits are only queued here; sim.gd applies them after all units acted.

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")
const CardEffects = preload("card_effects.gd")

var combat # combat.gd: reach rules
var status # unit_status.gd: follow-up states
var legal: Callable # func(u, want: Vector2i) -> Vector2i (walkable spot)


func _init(p_combat, p_status, p_legal: Callable) -> void:
	combat = p_combat
	status = p_status
	legal = p_legal


static func attack_def(u) -> Dictionary:
	return u.def["attacks"][u.def["attack_cycle"][u.attack_idx]]


func start(u, entities: Array, by_id: Dictionary, tick: int, hits: Array, events: Array) -> void:
	var cyc: Array = u.def["attack_cycle"]
	u.attack_idx = CardEffects.next_attack(u, entities)
	u.cycle_pos = (u.attack_idx + 1) % cyc.size()
	u.phase = Entity.Phase.WINDUP
	u.phase_elapsed = 0
	u.hits_done = 0
	u.locked = true
	events.append({"type": "attack_start", "tick": tick, "id": u.id, "target": u.target_id,
			"attack": cyc[u.attack_idx]})
	_resolve(u, entities, by_id, tick, hits)


## One more tick of the running attack.
func advance(u, entities: Array, by_id: Dictionary, tick: int, hits: Array, events: Array) -> void:
	u.phase_elapsed += 1
	var a := attack_def(u)
	_resolve(u, entities, by_id, tick, hits)
	if u.phase_elapsed >= a["total_ticks"]:
		var src: int = u.attack_idx
		stop(u)
		if not a["follow_up"].is_empty():
			status.begin(u, src, tick, events)


## Ends the running attack without side effects.
static func stop(u) -> void:
	u.phase = Entity.Phase.NONE
	u.phase_elapsed = 0
	u.attack_idx = -1
	u.hits_done = 0


func _resolve(u, entities: Array, by_id: Dictionary, tick: int, hits: Array) -> void:
	var a := attack_def(u)
	var ticks: Array = a["hit_ticks"]
	while u.hits_done < ticks.size() and ticks[u.hits_done] == u.phase_elapsed:
		var i: int = u.hits_done
		var dmg: int = a["damage"][i]
		if dmg > 0:
			dmg += CardEffects.aura_damage(u, entities) + CardEffects.formation_damage(u, entities)
		var hit := {"tick": tick, "attacker": u.id, "damage": dmg, "index": i,
				"heavy": i in a["heavy_hits"], "attack": u.def["attack_cycle"][u.attack_idx]}
		if a["area_radius"] > 0:
			_area_hits(u, a["area_radius"], entities, hit, hits)
		else:
			_single_hit(u, by_id, hit, hits)
		u.hits_done += 1
		u.phase = Entity.Phase.RECOVERY
	if a["drift"] > 0:
		_drift(u, a["drift"], by_id)


## The locked target, if it is still within reach + lock margin; else a whiff.
func _single_hit(u, by_id: Dictionary, hit: Dictionary, hits: Array) -> void:
	var t = by_id.get(u.target_id)
	if t == null or not t.is_alive():
		return
	var limit: int = combat.attack_reach(u, t) + combat.lock_margin
	if Arena.dist2(u.pos, t.contact_point(u.pos)) > limit * limit:
		return
	u.locked = true
	hit["target"] = t.id
	hits.append(hit)
	# TODO(projectiles): ranged units would spawn a projectile here.


## Every living enemy whose body is within `radius` of the attacker, id order.
func _area_hits(u, radius: int, entities: Array, hit: Dictionary, hits: Array) -> void:
	for e in entities:
		if e.team == u.team or not e.is_alive():
			continue
		var reach: int = radius + e.radius
		if Arena.dist2(u.pos, e.contact_point(u.pos)) <= reach * reach:
			var h := hit.duplicate()
			h["target"] = e.id
			hits.append(h)


## Forward drift: toward the target until bodies touch; with no target,
## straight toward the enemy side (mirror-symmetric).
func _drift(u, amount: int, by_id: Dictionary) -> void:
	var want: Vector2i
	var t = by_id.get(u.target_id)
	if t != null and t.is_alive():
		var goal: Vector2i = t.contact_point(u.pos)
		var touch: int = u.radius + t.radius
		if Arena.dist2(u.pos, goal) <= touch * touch:
			return
		want = Arena.step_toward(u.pos, goal, amount)
	else:
		want = u.pos + Vector2i(0, -amount if u.team == 0 else amount)
	u.pos = legal.call(u, want)
