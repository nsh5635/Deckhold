class_name Advisor
extends Bot
## Looks over the player's shoulder: which land, spell or enchantment would do much just now. It plays nothing.

const EARLY := 500 ## ticks in which a legend is only recommended when there is nothing else
const CALM := 6.0 ## so much mana is waited for while no foe is on our land


func _init(g: MatchSim, team: int) -> void:
	super(g, team, {"pause": 0})


## slot -> [how much it is worth, and why, in a few words]; only cards that can be paid now
func ideas() -> Dictionary:
	var out := {}
	_ours.assign(_g.units.filter(func(u: Body) -> bool: return u.team == _team and u.hp > 0))
	_foes.assign(_g.units.filter(func(u: Body) -> bool: return u.team != _team and u.hp > 0))
	for slot in _g.hands[_team].size():
		var c := _card(slot)
		if c.is_unit() or not _rested(slot):
			continue
		var idea := _of_land(c) if c.land else _of_aura(c) if c.aura else _of_fire(c)
		if idea:
			out[slot] = idea
	_ours.clear()
	_foes.clear()
	return out


## A land for an empty place, else a unit that would do well now, and where: [slot, place], or [] when it is better to wait for more mana.
## last: what was said before; it stays as long as it is as good as any other
func unit(last: int = -1) -> Array:
	_foes.assign(_g.units.filter(func(u: Body) -> bool: return u.team != _team and u.hp > 0))
	var threat: Land = null
	var front: Land = null
	for l in _g.lands:
		if not l or l.owner != _team:
			continue
		if not front or _depth(l) < _depth(front):
			front = l
		if _foes.any(func(u: Body) -> bool: return u.at == l.n) and (not threat or _depth(l) > _depth(threat)):
			threat = l
	var on := threat if threat else front
	for i in _g.hands[_team].size(): # without a land nobody gets across
		if _card(i).land and _rested(i):
			for n: int in _g.rules.near(_team) + [3]:
				var q := _g.rules.places[n]
				if not _g.lands[n].kind and _g.may_lay(_team, n) and not _g.problem(_team, i, q.x, q.y):
					_foes.clear()
					return [i, Vector2(q.x, q.y)]
	var at := Vector2(_g.rules.places[on.n if on else _g.rules.home(_team)].x, _g.rules.places[on.n if on else _g.rules.home(_team)].y)
	var best := -1
	var most := -INF
	for i in _g.hands[_team].size():
		var c := _card(i)
		if not c.is_unit() or not _rested(i) or (_g.hands[_team][i] as HandCard).spent or _g.problem(_team, i, at.x, at.y):
			continue
		var worth := _suits(c, threat) if threat else float(c.cost) # with nobody to answer, the strongest one there is mana for
		worth += 1.5 if i == last else 0.0
		worth -= 20.0 if c.once and _g.tick < EARLY else 0.0 # the great ones are kept for the fight
		if worth > most:
			most = worth
			best = i
	_foes.clear()
	return [] if best < 0 or not threat and _g.mana[_team] < CALM else [best, at]


func _of_land(c: CardDef) -> Array:
	if _g.mana[_team] < c.cost:
		return []
	for n in range(1, 6):
		var l := _g.lands[n]
		if l.owner == _team and l.kind and l.kind != c.land and l.by >= 0 and l.by != _team and l.hold > _g.capture_time(l) * 0.4 and _g.may_lay(_team, n):
			return [6.0, "땅을 지켜요!"]
	if range(1, 6).any(func(n: int) -> bool: return not _g.lands[n].kind and _g.may_lay(_team, n)):
		return [2.0, "빈 땅에 깔아요!"]
	return []


func _of_fire(c: CardDef) -> Array:
	if _g.mana[_team] < c.cost:
		return []
	if _g.rules.whole:
		return [3.0 + _foes.size(), "지금 딱 좋아요!"] if _foes.size() >= 3 else []
	var most := 0
	for f in _foes:
		if _g.node_at(f.x, f.y) >= 0:
			most = maxi(most, _foes.filter(func(u: Body) -> bool: return MatchSim.dist(u, f) <= c.radius + u.r).size())
	return [3.0 + most, "지금 딱 좋아요!"] if most >= 3 else []


func _of_aura(c: CardDef) -> Array:
	if _g.rules.whole:
		return [4.0, "지금 딱 좋아요!"] if _g.mana[_team] >= c.cost and _pleases(c) else []
	for u in _ours:
		if _g.mana[_team] >= _g.price(c, u) and not _g.has(u, c.id) and _wants(c.id, u):
			return [4.0 if u.c.tribe == c.tribe else 3.0, "지금 딱 좋아요!"]
	return []
