class_name Foes
extends RefCounted
## Finds an opponent who fits the player: cards of about the same grades, and as strong as this player can just beat: data/foes.json.

const FILE := "res://data/foes.json"
const NAMES := "res://data/tongues/names.json"

var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
var names: Dictionary ## language -> invented names
var _rules: Rules
var _packs: Packs


func _init(rules: Rules, packs: Packs) -> void:
	_rules = rules
	_packs = packs
	names = JSON.parse_string(FileAccess.get_file_as_string(NAMES))


## How strong the opponent of the match after so many is, 0 to 1. pitch: what fits this player, see after()
func strength(played: int, pitch: float) -> float:
	return data["first"] if played == 0 else clampf(pitch + float(data["plan"][played % data["plan"].size()]), 0, 1)


## What fits the player from now on: a little stronger after a victory, more than twice as much weaker after a loss
func after(pitch: float, winner: int) -> float:
	return clampf(pitch + (float(data["won"]) if winner == 0 else -float(data["lost"]) if winner == 1 else 0.0), 0, 1)


## What an opponent of this strength can do, between two of data.rungs
func skill(strong: float, map: String, dice: RandomNumberGenerator) -> Dictionary:
	var rungs: Array = data["rungs"]
	var i := 1
	while i < rungs.size() - 1 and rungs[i]["at"] < strong:
		i += 1
	var low: Dictionary = rungs[i - 1]
	var k := inverse_lerp(low["at"], rungs[i]["at"], strong)
	var out := {"even": data["even"]}
	for key: String in ["pause", "mana", "wits", "craft", "power"]:
		out[key] = lerpf(low[key], rungs[i][key], k)
	out["pause"] = roundi(out["pause"])
	for key: String in ["guard", "front", "rush"]:
		out[key] = dice.randf() < out["wits"]
	out["craft"] = dice.randf() < out["craft"]
	out["mana"] *= float(data["on"].get(map, 1))
	return out


## deck, levels: what the player fights with; played: how many matches the player has met opponents in; map: a key of Rules.maps
func find(deck: Array, levels: Dictionary, played: int, level: int, trophies: int, dice: RandomNumberGenerator, map: String, pitch: float) -> Foe:
	var strong := strength(played, pitch)
	var k := skill(strong, map, dice)
	var f := Foe.new()
	f.tribe = _rules.tribes.keys()[dice.randi() % _rules.tribes.size()]
	f.table = _rules.tables[dice.randi() % _rules.tables.size()]
	f.skill = k
	f.map = map
	f.stage = roundi(strong * 2)
	_arm(f, deck, levels, most_grade(level), dice)
	f.tongue = names.keys()[dice.randi() % names.size()]
	f.name = names[f.tongue][dice.randi() % names[f.tongue].size()]
	f.badge = Arena.badge_of(level, dice)
	f.level = maxi(1, level + dice.randi_range(-1, 1) + roundi(strong * 2 - 1))
	f.trophies = maxi(0, trophies + dice.randi_range(-12, 12) + roundi(30 * strong - 15))
	return f


## The one who waits on a stage of the arena: always as strong as it is told, and most of the units fight in one way (Arena.WAYS)
func guard(deck: Array, levels: Dictionary, strong: float, map: String, way: String, pure: float, most: int, level: int, dice: RandomNumberGenerator) -> Foe:
	var f := Foe.new()
	f.tribe = _rules.tribes.keys()[dice.randi() % _rules.tribes.size()]
	f.table = _rules.tables[dice.randi() % _rules.tables.size()]
	f.skill = skill(strong, map, dice)
	f.map = map
	_arm(f, deck, levels, mini(most, most_grade(level)), dice, way, pure)
	return f


## The best cards that an opponent may have against a player of this level: no dragons and other legends for a long time
func most_grade(level: int) -> int:
	return Packs.LEGEND if level >= int(data["legends_from"]) else int(data["most_grade"])


## How strong a deck is in one number: attack and health of its units, and what the other cards cost, all with their levels
static func power(rules: Rules, deck: Array, levels: Dictionary) -> float:
	var sum := 0.0
	for id: String in deck:
		sum += _worth(rules, id) * (1 + rules.level_gain * (int(levels.get(id, 1)) - 1))
	return sum


static func _worth(rules: Rules, id: String) -> float:
	var c := rules.cards[id]
	return (c.hp / 10 + c.show / 10 * 3) * maxi(1, c.count) if c.is_unit() else 60.0 + 20 * c.cost


## A deck about as strong as the player's own, a little better or a little worse: the nearest of a few that chance made
func _arm(f: Foe, mine: Array, levels: Dictionary, most: int, dice: RandomNumberGenerator, way: String = "", pure: float = 0) -> void:
	var goal := power(_rules, mine, levels) * float(f.skill["power"])
	var least := INF
	for i in int(data["tries"]):
		var row := _deal(f.tribe, mine, levels, most, goal, dice, way, pure)
		var far := absf(power(_rules, row[0], row[1]) - goal)
		if far < least:
			least = far
			f.deck = row[0]
			f.levels = row[1]


## For every card of the player one of the same sort, most of them plainer, then levels up or down until the deck is as strong as it should be
func _deal(tribe: String, mine: Array, levels: Dictionary, most: int, goal: float, dice: RandomNumberGenerator, way: String, pure: float) -> Array:
	var list := {"hand": [], "charms": [], "lands": []}
	var grown := {}
	for id: String in mine:
		var c := _rules.cards[id]
		var card := id
		if c.is_attack(): # everybody has one
			var all := _rules.attacks(_rules.units).filter(func(other: String) -> bool: return not other in list["hand"])
			card = all[dice.randi() % all.size()]
		else:
			var want := clampi(_packs.grade(id) - (1 if dice.randf() < float(data["plain"]) else 0), 0, most)
			card = _like(id, tribe, want, list["hand"] + list["charms"] + list["lands"], most, dice, way if dice.randf() < pure else "")
		(list["lands" if c.land else "charms" if c.aura else "hand"] as Array).append(card)
		grown[card] = clampi(levels.get(id, 1), 1, int(data["most_level"]))
	var deck := _rules.with_lands(_first_cheap(list["hand"].slice(0, _rules.hand + _rules.charms - list["charms"].size())) + list["charms"], list["lands"])
	for i in 200: # one level at a time, always the card where it is least noticed
		var gap := goal - power(_rules, deck, grown)
		var step := 1 if gap > 0 else -1
		var best := ""
		for id in deck:
			var to := int(grown[id]) + step
			if to >= 1 and to <= int(data["most_level"]) and _worth(_rules, id) * _rules.level_gain < absf(gap) * 2 and (not best or int(grown[id]) * step < int(grown[best]) * step):
				best = id
		if not best:
			break
		grown[best] += step
	return [deck, grown]


## A card of the same sort, of this people if it can be, of a grade as near as can be and rather plainer than dearer
func _like(card: String, tribe: String, grade: int, taken: Array, most: int, dice: RandomNumberGenerator, way: String) -> String:
	var c := _rules.cards[card]
	var best: Array[String] = []
	var least := 99
	for id in _rules.cards:
		var d := _rules.cards[id]
		if _packs.grade(id) > most or id in taken or [d.is_unit(), d.aura > 0, d.land != ""] != [c.is_unit(), c.aura > 0, c.land != ""]:
			continue
		var far := (_packs.grade(id) - grade) * (4 if _packs.grade(id) > grade else -2) + (0 if d.tribe in [tribe, ""] else 3) + (1 if c.is_unit() and absi(d.cost - c.cost) > 1 else 0) + (_off(d, way) if way and c.is_unit() else 0)
		if far < least:
			least = far
			best.clear()
		if far == least:
			best.append(id)
	var mine := _worth(_rules, card)
	best.sort_custom(func(a: String, b: String) -> bool: return absf(_worth(_rules, a) - mine) < absf(_worth(_rules, b) - mine))
	return best[dice.randi() % mini(best.size(), 4)] if best else card


## How little a unit suits the way: archers are few, so whoever else strikes from afar comes next to them
static func _off(d: CardDef, way: String) -> int:
	return 0 if Arena.way(d) == way else 5 if way == "bow" and d.ranged else 9


## Nobody begins with nothing but dear cards; Bot chooses by itself, so only the order changes
func _first_cheap(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool: return [_rules.cards[a].cost, a] < [_rules.cards[b].cost, b])
	return out
