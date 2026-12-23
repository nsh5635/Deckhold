extends RefCounted
## Card fields of a def: normalising and validation only (attack fields:
## attack_patterns.gd, behaviour: card_effects.gd). All are optional; a def
## without them is a plain unit.
##   "kind": "unit" | "building" | "spell"
##       building: never moves or is pushed, not a unit for spells
##       spell: no body, needs "spell"; may be played on any tile
##   "tribe": String       what auras and rallies look for ("" = none)
##   "keywords": [String]
##       "taunt"   enemy units within TAUNT_RANGE attack it first; one that is
##                 already fighting turns to it when its current attack ends
##       "haste"   deploys in HASTE_DELAY ticks
##       "pierce"  damage left over from a kill hits the nearest enemy behind
##                 the victim, at most PIERCE_GAP from its body (once per hit)
##       "anti_air" may hit flying units; no effect until flying exists
##   "count": int          bodies per card, side by side
##   "life_ticks": int     dies this long after it became active (0 = never)
##   "rally": {tribe, count, radius, skip}  while `count` other allies of the
##       tribe are within radius, attack_cycle[skip] is left out
##   "aura": {tribe, radius, damage}  allies of the tribe within radius deal
##       that much more per hit; several auras do not add up (highest counts)
##   "formation": {tribe, radius, damage}  deals that much more per hit while at
##       least one other ally of the tribe is within radius when the hit lands;
##       more allies add nothing, an aura still adds on top
##   "spell": {radius, damage}  hits every enemy unit touching the circle
##       at once; castles and buildings are not hit
## Distances between bodies' centres, except spell and pierce (to the body).

const KINDS := ["unit", "building", "spell"]
const KEYWORDS := ["taunt", "haste", "pierce", "anti_air"]
const TAUNT_RANGE := 768 # 3 tiles
const PIERCE_GAP := 256 # 1 tile
const HASTE_DELAY := 6
const EFFECT_KEYS := {"rally": ["count", "radius", "skip"], "aura": ["radius", "damage"],
		"formation": ["radius", "damage"],
		"spell": ["radius", "damage"]}


## Fills the card fields of `d` in place and returns it.
static func normalized(d: Dictionary) -> Dictionary:
	for key in [["kind", "unit"], ["tribe", ""], ["keywords", []], ["count", 1], ["life_ticks", 0]]:
		if not d.has(key[0]):
			d[key[0]] = key[1]
	if "haste" in d["keywords"]:
		d["spawn_delay_ticks"] = HASTE_DELAY
	return d


## "" when the card fields of a normalized def are usable.
static func validate(d: Dictionary) -> String:
	if not d["kind"] in KINDS:
		return "unknown card kind %s" % d["kind"]
	for k in d["keywords"]:
		if not k in KEYWORDS:
			return "unknown keyword %s" % k
	if typeof(d["count"]) != TYPE_INT or d["count"] < 1 or d["count"] > 2:
		return "count must be 1 or 2"
	if typeof(d["life_ticks"]) != TYPE_INT or d["life_ticks"] < 0:
		return "life_ticks must be an integer >= 0"
	if d["kind"] == "spell" and not d.has("spell"):
		return "a spell card needs spell data"
	for effect in EFFECT_KEYS:
		if not d.has(effect):
			continue
		for key in EFFECT_KEYS[effect]:
			if typeof(d[effect].get(key)) != TYPE_INT or d[effect][key] < 0:
				return "%s.%s must be an integer >= 0" % [effect, key]
		if effect != "spell" and d[effect].get("tribe", "") == "":
			return "%s needs a tribe" % effect
	if d.has("rally") and (d["rally"]["skip"] >= d["attack_cycle"].size() or d["attack_cycle"].size() < 2):
		return "rally.skip is not in the attack cycle"
	return ""
