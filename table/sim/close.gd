class_name Close
extends RefCounted
## Makes a match of the arena a close one that the person wins: the computer spends its mana at the person's pace, blows
## grow weaker for the side that is ahead, the walls give way slowly (but every blow is seen: "theirs" has a least part), and the last part tips to the person.
## Numbers: "close" in data/arena.json. The cards, the lands and the person's mana are never touched.

const EACH := 10 ## ticks between two looks at the blows
var _g: MatchSim
var _n: Dictionary
var _people := ""
var _until: float ## seconds, then the last part begins
var _base: float
var _had: Array[float] = []
var _spent: Array[float] = [0.0, 0.0]
var _walls: Array[float] = [0.0, 0.0]
var calls := 0 ## how often the guard of our castle has come
var _might: Dictionary[int, float] = {} ## of each unit as it came


func _init(g: MatchSim, skill: Dictionary, numbers: Dictionary, until: float) -> void:
	_g = g
	_n = numbers
	_until = until
	_base = maxf(float(skill.get("mana", 1)), float(_n["mana"][1]))
	_had = [g.mana[0], g.mana[1]]
	for h: HandCard in g.hands[0]: # the people of the deck: that of its first unit
		if g.rules.cards[h.card].is_unit():
			_people = g.rules.cards[h.card].tribe
			break
	g.siege[0] = float(numbers["siege"])


## 0 before the last part, 1 when it has fully come
func _late() -> float:
	return clampf((_g.tick / 20.0 - _until) / float(_n["turn"]), 0, 1)


## Before each step. Whether the computer may play a card now
func before() -> bool:
	var g := _g
	var lead := Evener.lead(g)
	for team in 2:
		if g.mana[team] < _had[team] - 0.5:
			_spent[team] += _had[team] - g.mana[team]
		_had[team] = g.mana[team]
		_walls[team] = g.decks[team].hp
	var pace: Array = _n["pace"] # with even forces, more for each bit of lead, least, most, in the last part
	var may: bool = _spent[1] < _spent[0] * lerpf(clampf(pace[0] + pace[1] * lead, pace[2], pace[3]), pace[4], _late()) + float(_n["ahead"])
	g.gush[1] = _base if may else float(_n["mana"][0])
	if g.tick % EACH == 0:
		_weigh(lead)
	if not g.extra and g.tick >= g.ends_at() - 2 and g.count(0) <= g.count(1):
		g.extra = true
	if g.extra and g.tick >= g.ends_at() - 2 and g.count(0) <= g.count(1) and g.longer < int(_n["longer"][1]) * 20: # nor does it end like this
		g.longer += int(_n["longer"][0]) * 20
	var wall := maxf(0, _walls[0] / g.decks[0].max_hp)
	var guard: Dictionary = _n["guard"]
	if calls < guard["at"].size() and wall < float(guard["at"][calls]):
		_guard(guard["cards"].get(_people, guard["cards"]["human"]))
	return may and wall > float(_n["spare"][0]) or wall > float(_n["spare"][1]) and g.count(0) > g.count(1)


## Who keeps the gate comes by himself, costs nothing and stands where the foes are
func _guard(card: String) -> void:
	calls += 1
	var home := _g.rules.home(0)
	var p := _g.rules.places[home]
	_g._add(0, card, home, p.x, p.y)
	_g.events.append({"type": "guard", "x": p.x, "y": p.y})


func _weigh(lead: float) -> void:
	for u in _g.units:
		var b: Array = _n["blows"][u.team] # with even forces, more for each bit of lead, least, most, in the last part
		u.might = _might.get_or_add(u.id, u.might) * lerpf(clampf(b[0] + b[1] * lead, b[2], b[3]), b[4], _late())


## After each step: ours break the more slowly the less is left, and never fall; theirs too until the last part begins
func after() -> void:
	for team in 2:
		var d := _g.decks[team]
		if d.hp >= _walls[team]:
			continue
		var part := _walls[team] / d.max_hp
		var soft := clampf(part * float(_n["ours"]), 0, 1) if team == 0 else 1.0 if _late() else clampf((part - float(_n["theirs"][0])) * float(_n["theirs"][1]), float(_n["theirs"][2]), 1)
		d.hp = _walls[team] - (_walls[team] - d.hp) * soft
		if team == 0:
			d.hp = maxf(d.hp, minf(_walls[team], d.max_hp * float(_n["hold"])))
