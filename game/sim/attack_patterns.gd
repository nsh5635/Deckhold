extends RefCounted
## Attack-pattern data of a unit def: normalising and validation only.
## A unit def (plain Dictionary, built outside the sim) may carry:
##   "attacks": {name: {
##       "clip": String           view clip name (defaults to the attack name)
##       "total_ticks": int       ticks the attack takes (elapsed 0 .. total-1)
##       "hit_ticks": [int]       elapsed ticks on which a hit lands (ascending,
##                                0..total_ticks; art clips use < total_ticks)
##       "damage": [int]          damage per hit (same length as hit_ticks)
##       "heavy_hits": [int]      hit indices that knock the target back
##       "area_radius": int       >0: each hit strikes every enemy within this
##                                distance (+ their radius) of the attacker
##       "drift": int             fixed-point units moved forward per tick
##       "follow_up": [{state, ticks, damage_taken_pct}]  forced states after
##       "armor": bool            true: heavy hits do not interrupt it
##   }}
##   "attack_cycle": [name, ...]  attack used on each successive attack
##   "walk_step": int             move only every N walking ticks ...
##   "step_fx": int               ... by this distance (feet do not slide)
##   "knockback": {"distance": int, "ticks": int}  what this unit's heavy hits do
##   "states": {"knockback": {"ticks": int, "then": [{state, ticks}]}}
## A legacy def (damage / windup_ticks / cycle_ticks only) becomes one
## attack "attack" with one hit at windup_ticks; behaviour is unchanged.
## Card fields (kind, keywords, effects) are handled by card_rules.gd.

const SimConfig = preload("sim_config.gd")
const CardRules = preload("card_rules.gd")

const STATES := ["fall", "getup", "knockback"]
const DEFAULT_KNOCKBACK_TICKS := 10


## Copy of `def` with every pattern field present (see header).
static func normalized(def: Dictionary) -> Dictionary:
	var d := CardRules.normalized(def.duplicate(true))
	if d["kind"] == "spell":
		return d # no body, no attacks
	if not d.has("radius") and d.has("size_class") and SimConfig.SIZE_CLASSES.has(d["size_class"]):
		d["radius"] = SimConfig.SIZE_CLASSES[d["size_class"]]["radius"]
		d["mass"] = SimConfig.SIZE_CLASSES[d["size_class"]]["mass"]
	if not d.has("attacks") and d.has("cycle_ticks") and d.has("windup_ticks") and d.has("damage"):
		d["attacks"] = {"attack": {"total_ticks": d["cycle_ticks"],
				"hit_ticks": [d["windup_ticks"]], "damage": [d["damage"]]}}
	if not d.has("attack_cycle") and d.has("attacks"):
		var names: Array = d["attacks"].keys()
		names.sort()
		d["attack_cycle"] = names.slice(0, 1)
	for name in d.get("attacks", {}):
		var a: Dictionary = d["attacks"][name]
		if not a.has("clip"):
			a["clip"] = name
		if typeof(a.get("damage")) == TYPE_INT:
			var per: Array = []
			for i in a.get("hit_ticks", []).size():
				per.append(a["damage"])
			a["damage"] = per
		if not a.has("armor"):
			a["armor"] = false
		for key in ["area_radius", "drift"]:
			if not a.has(key):
				a[key] = 0
		for key in ["heavy_hits", "follow_up"]:
			if not a.has(key):
				a[key] = []
	if not d.has("walk_step"):
		d["walk_step"] = 1
	if not d.has("step_fx"):
		d["step_fx"] = d.get("speed", 0) * d["walk_step"]
	if not d.has("knockback"):
		d["knockback"] = {"distance": 0, "ticks": 1}
	if not d.has("states"):
		d["states"] = {}
	if not d["states"].has("knockback"):
		d["states"]["knockback"] = {"ticks": DEFAULT_KNOCKBACK_TICKS, "then": []}
	return d


## "" when the attack-pattern part of a normalized def is usable.
static func validate(d: Dictionary) -> String:
	if not d.has("attacks") or typeof(d["attacks"]) != TYPE_DICTIONARY or d["attacks"].is_empty():
		return "no attacks"
	for name in d["attacks"]:
		var p := _validate_attack(name, d["attacks"][name])
		if p != "":
			return p
	var cyc = d.get("attack_cycle")
	if typeof(cyc) != TYPE_ARRAY or cyc.is_empty():
		return "attack_cycle empty"
	for name in cyc:
		if not d["attacks"].has(name):
			return "attack_cycle names unknown attack %s" % name
	if not _pos_int(d["walk_step"]) or typeof(d["step_fx"]) != TYPE_INT or d["step_fx"] < 0:
		return "walk_step must be >= 1 and step_fx >= 0"
	var kb: Dictionary = d["knockback"]
	if not _nonneg_int(kb.get("distance")) or not _pos_int(kb.get("ticks")):
		return "knockback needs distance >= 0 and ticks >= 1"
	var ks: Dictionary = d["states"]["knockback"]
	if not _pos_int(ks.get("ticks")):
		return "states.knockback.ticks must be >= 1"
	return _validate_seq("states.knockback.then", ks.get("then", []))


static func _validate_attack(name: String, a: Dictionary) -> String:
	var total = a.get("total_ticks")
	if not _pos_int(total):
		return "%s: total_ticks must be >= 1" % name
	var hits = a.get("hit_ticks")
	var dmg = a.get("damage")
	if typeof(hits) != TYPE_ARRAY or hits.is_empty() or typeof(dmg) != TYPE_ARRAY \
			or dmg.size() != hits.size():
		return "%s: needs hit_ticks and one damage per hit" % name
	var last := -1
	for i in hits.size():
		if typeof(hits[i]) != TYPE_INT or hits[i] <= last or hits[i] > total:
			return "%s: hit_ticks must ascend inside 0..total_ticks" % name
		if not _nonneg_int(dmg[i]):
			return "%s: damage must be integers >= 0" % name
		last = hits[i]
	for i in a["heavy_hits"]:
		if typeof(i) != TYPE_INT or i < 0 or i >= hits.size():
			return "%s: heavy_hits index out of range" % name
	if not _nonneg_int(a["area_radius"]) or not _nonneg_int(a["drift"]):
		return "%s: area_radius and drift must be integers >= 0" % name
	return _validate_seq(name + ".follow_up", a["follow_up"])


static func _validate_seq(where: String, seq) -> String:
	if typeof(seq) != TYPE_ARRAY:
		return "%s must be a list" % where
	for s in seq:
		if typeof(s) != TYPE_DICTIONARY or not s.get("state", "") in STATES or not _pos_int(s.get("ticks")):
			return "%s: each entry needs a known state and ticks >= 1" % where
		if s.has("damage_taken_pct") and not _pos_int(s["damage_taken_pct"]):
			return "%s: damage_taken_pct must be >= 1" % where
	return ""


static func _pos_int(v) -> bool:
	return typeof(v) == TYPE_INT and v >= 1


static func _nonneg_int(v) -> bool:
	return typeof(v) == TYPE_INT and v >= 0
