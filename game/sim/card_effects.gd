extends RefCounted
## What the card fields of card_rules.gd do in battle: stateless queries over
## the living entities. Integer math; ties go to the lower id (`entities` is
## in ascending id order). Nothing here knows about lanes, bridges or where
## the castles stand.

const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")
const CardRules = preload("card_rules.gd")


## Nearest active enemy of `u` that taunts it, 0 = none.
static func taunter(u, entities: Array) -> int:
	var best_id := 0
	var best_d2 := CardRules.TAUNT_RANGE * CardRules.TAUNT_RANGE + 1
	for e in entities:
		if not e.taunts or e.team == u.team or not e.is_active():
			continue
		var d2 := Arena.dist2(e.pos, u.pos)
		if d2 < best_d2:
			best_d2 = d2
			best_id = e.id
	return best_id


## attack_cycle index the next attack of `u` uses (its rally may skip one).
static func next_attack(u, entities: Array) -> int:
	var rally: Dictionary = u.def.get("rally", {})
	if rally.is_empty() or u.cycle_pos != rally["skip"]:
		return u.cycle_pos
	var near := 0
	for e in entities:
		if e != u and _is_ally(e, u, rally["tribe"]) and _within(e, u, rally["radius"]):
			near += 1
	return (u.cycle_pos + 1) % u.def["attack_cycle"].size() if near >= rally["count"] else u.cycle_pos


## Extra damage per hit `u` gets from allied auras (the highest one).
static func aura_damage(u, entities: Array) -> int:
	var best := 0
	var tribe: String = u.def.get("tribe", "")
	if tribe == "":
		return 0
	for e in entities:
		if not e.has_aura or e.team != u.team or not e.is_active():
			continue
		var aura: Dictionary = e.def["aura"]
		if aura["tribe"] == tribe and aura["damage"] > best and _within(e, u, aura["radius"]):
			best = aura["damage"]
	return best


## Extra damage per hit `u` gets from standing with another ally of its
## formation's tribe.
static func formation_damage(u, entities: Array) -> int:
	var f: Dictionary = u.def.get("formation", {})
	if f.is_empty():
		return 0
	for e in entities:
		if e != u and _is_ally(e, u, f["tribe"]) and _within(e, u, f["radius"]):
			return f["damage"]
	return 0


## Enemy of `attacker` that takes the damage left over from killing `victim`:
## the nearest one behind it (seen from the attacker), 0 = none.
static func pierce_target(attacker, victim, entities: Array) -> int:
	var dir: Vector2i = victim.contact_point(attacker.pos) - attacker.pos
	var best_id := 0
	var best_d2 := 0
	for e in entities:
		if e == victim or e.team == attacker.team or e.hp <= 0:
			continue
		var to: Vector2i = e.contact_point(victim.pos) - victim.pos
		if to.x * dir.x + to.y * dir.y <= 0:
			continue
		var reach: int = victim.radius + CardRules.PIERCE_GAP + e.radius
		var d2 := to.x * to.x + to.y * to.y
		if d2 <= reach * reach and (best_id == 0 or d2 < best_d2):
			best_d2 = d2
			best_id = e.id
	return best_id


## Queued hits of a spell played by `team` at `at` (attacker 0 = no body).
static func spell_hits(spell: Dictionary, team: int, at: Vector2i, entities: Array, tick: int) -> Array:
	var out: Array = []
	for e in entities:
		if e.team == team or e.kind != Entity.Kind.UNIT or e.building or not e.is_alive():
			continue
		var reach: int = spell["radius"] + e.radius
		if Arena.dist2(e.pos, at) <= reach * reach:
			out.append({"tick": tick, "attacker": 0, "target": e.id, "damage": spell["damage"]})
	return out


static func _is_ally(e, u, tribe: String) -> bool:
	return e.team == u.team and e.kind == Entity.Kind.UNIT and e.is_active() and e.def.get("tribe", "") == tribe


static func _within(a, b, radius: int) -> bool:
	return Arena.dist2(a.pos, b.pos) <= radius * radius
