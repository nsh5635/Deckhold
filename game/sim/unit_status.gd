extends RefCounted
## Forced unit states (cannot act): fall, getup, knockback. A state runs for
## its `ticks`, then the next entry of its sequence starts, then the unit is
## free again. Sequences come from the def:
##   status_src = k  -> def.attacks[def.attack_cycle[k]].follow_up
##   status_src = -1 -> knockback: [{knockback, states.knockback.ticks}]
##                      + states.knockback.then
## Knockback also pushes the unit by `push` per tick for `push_left` ticks.
## Events: {type: "state_change", tick, id, state} with state one of
## fall / getup / knockback / none (and "dead", emitted by sim.gd).

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")
const AttackRunner = preload("attack_runner.gd")

const STATE_IDS := {"fall": Entity.Status.FALL, "getup": Entity.Status.GETUP,
		"knockback": Entity.Status.KNOCKBACK}

var legal: Callable # func(u, want: Vector2i) -> Vector2i


func _init(p_legal: Callable) -> void:
	legal = p_legal


static func sequence(u) -> Array:
	if u.status_src >= 0:
		return u.def["attacks"][u.def["attack_cycle"][u.status_src]]["follow_up"]
	var ks: Dictionary = u.def["states"]["knockback"]
	return [{"state": "knockback", "ticks": ks["ticks"]}] + ks.get("then", [])


static func current(u) -> Dictionary:
	if u.status == Entity.Status.NONE:
		return {}
	return sequence(u)[u.status_idx]


## Ticks the current state lasts in total (0 when free).
static func current_ticks(u) -> int:
	return current(u).get("ticks", 0)


## Damage multiplier in percent for hits landing on `u` now.
static func taken_pct(u) -> int:
	return current(u).get("damage_taken_pct", 100)


func begin(u, src: int, tick: int, events: Array) -> void:
	u.status_src = src
	u.status_idx = 0
	u.walk_elapsed = 0
	_enter(u, tick, events)


## One tick of a unit in a forced state.
func tick(u, p_tick: int, events: Array) -> void:
	u.status_elapsed += 1
	if u.push_left > 0:
		u.pos = legal.call(u, u.pos + u.push)
		u.push_left -= 1
	if u.status_elapsed < current_ticks(u):
		return
	u.status_idx += 1
	if u.status_idx < sequence(u).size():
		_enter(u, p_tick, events)
		return
	u.status = Entity.Status.NONE
	u.status_elapsed = 0
	u.status_idx = 0
	u.status_src = -1
	events.append({"type": "state_change", "tick": p_tick, "id": u.id, "state": "none"})


## A heavy hit from `attacker` landed on living unit `t`. Knocks it back
## unless it is bigger (radius) than the attacker, already in a state, or
## in an attack flagged "armor" (e.g. the goblin's spin).
func knock(t, attacker, tick: int, events: Array) -> void:
	var kb: Dictionary = attacker.def.get("knockback", {})
	if t.kind != Entity.Kind.UNIT or t.building or t.status != Entity.Status.NONE \
			or t.radius > attacker.radius or kb.get("distance", 0) <= 0:
		return
	if t.phase != Entity.Phase.NONE and AttackRunner.attack_def(t).get("armor", false):
		return
	if t.phase != Entity.Phase.NONE:
		events.append({"type": "attack_cancel", "tick": tick, "id": t.id, "target": t.target_id})
		AttackRunner.stop(t)
	t.locked = false
	t.target_id = 0
	var d: Vector2i = t.pos - attacker.pos
	var len := Arena.isqrt(d.x * d.x + d.y * d.y)
	if len == 0:
		d = Vector2i(0, -1 if attacker.team == 0 else 1)
		len = 1
	var n: int = kb["ticks"]
	t.push = Vector2i(d.x * kb["distance"] / len / n, d.y * kb["distance"] / len / n)
	t.push_left = n
	begin(t, -1, tick, events)


func _enter(u, tick: int, events: Array) -> void:
	var entry: Dictionary = sequence(u)[u.status_idx]
	u.status = STATE_IDS[entry["state"]]
	u.status_elapsed = 0
	events.append({"type": "state_change", "tick": tick, "id": u.id, "state": entry["state"]})
