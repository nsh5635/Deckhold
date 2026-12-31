class_name Foes
extends RefCounted
## Finds an opponent who fits the player: cards of about the same grades, and weak or strong in the order of data/foes.json.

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


## A key of data.kinds for the match after so many
func kind(played: int) -> String:
	return data["first"] if played == 0 else data["plan"][played % data["plan"].size()]


## deck, levels: what the player fights with; played: how many matches the player has met opponents in; map: a key of Rules.maps
func find(deck: Array, levels: Dictionary, played: int, level: int, trophies: int, dice: RandomNumberGenerator, map: String = Rules.USUAL) -> Foe:
	var k: Dictionary = data["kinds"][kind(played)].merged(data["on"].get(map, {}).get(kind(played), {}), true)
	var f := Foe.new()
	f.tribe = _rules.tribes.keys()[dice.randi() % _rules.tribes.size()]
	f.table = _rules.tables[dice.randi() % _rules.tables.size()]
	f.skill = k
	f.map = map
	f.stage = int(k["stage"])
	_arm(f, deck, levels, dice)
	f.tongue = names.keys()[dice.randi() % names.size()]
	f.name = names[f.tongue][dice.randi() % names[f.tongue].size()]
	f.level = maxi(1, level + dice.randi_range(-1, 1) + signi(int(k["shift"])))
	f.trophies = maxi(0, trophies + dice.randi_range(-12, 12) + 15 * signi(int(k["shift"])))
	return f


## For every card of the player one of the same sort, of a grade that is so much higher or lower
func _arm(f: Foe, mine: Array, levels: Dictionary, dice: RandomNumberGenerator) -> void:
	var k := f.skill
	var hand: Array = []
	var charms: Array = []
	var lands: Array = []
	var grades: Array = []
	for id: String in mine:
		var c := _rules.cards[id]
		if c.spell and not c.aura:
			hand.append(id) # everybody has the firestorm
			f.levels[id] = levels.get(id, 1)
		else:
			grades.append([lands if c.land else charms if c.aura else hand, id, _packs.grade(id)])
	for row: Array in grades:
		var want := clampi(row[2] + (int(k["shift"]) if dice.randf() < float(k["share"]) else 0), 0, Packs.LEGEND)
		var card := _like(row[1], f.tribe, want, hand + charms + lands, dice)
		(row[0] as Array).append(card)
		f.levels[card] = clampi(levels.get(row[1], 1) + int(k["levels"]), 1, int(data["most_level"]))
	f.deck = _rules.with_lands(_first_cheap(hand.slice(0, _rules.hand + _rules.charms - charms.size())) + charms, lands)


## A card of the same sort, of this people if it can be, and of a grade as near as can be
func _like(card: String, tribe: String, grade: int, taken: Array, dice: RandomNumberGenerator) -> String:
	var c := _rules.cards[card]
	var best: Array[String] = []
	var least := 99
	for id in _rules.cards:
		var d := _rules.cards[id]
		if id in taken or [d.is_unit(), d.aura > 0, d.land != ""] != [c.is_unit(), c.aura > 0, c.land != ""]:
			continue
		var far := absi(_packs.grade(id) - grade) * 2 + (0 if d.tribe in [tribe, ""] else 3) + (1 if c.is_unit() and absi(d.cost - c.cost) > 1 else 0)
		if far < least:
			least = far
			best.clear()
		if far == least:
			best.append(id)
	return best[dice.randi() % best.size()] if best else card


## Nobody begins with nothing but dear cards; Bot chooses by itself, so only the order changes
func _first_cheap(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool: return [_rules.cards[a].cost, a] < [_rules.cards[b].cost, b])
	return out
