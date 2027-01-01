class_name Advisor
extends Bot
## Looks over the player's shoulder: which land, spell or enchantment would do much just now. It plays nothing.


func _init(g: MatchSim, team: int) -> void:
	super(g, team, {"pause": 0})


## slot -> [how much it is worth, why, in a few words, and the number for them, if any]; only cards that can be paid now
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
		return [3.0 + _foes.size(), "적 %d명에게!", _foes.size()] if _foes.size() >= 3 else []
	var most := 0
	for f in _foes:
		if _g.node_at(f.x, f.y) >= 0:
			most = maxi(most, _foes.filter(func(u: Body) -> bool: return MatchSim.dist(u, f) <= c.radius + u.r).size())
	return [3.0 + most, "적 %d명에게!", most] if most >= 3 else []


func _of_aura(c: CardDef) -> Array:
	if _g.rules.whole:
		return [4.0, "지금 딱 좋아요!"] if _g.mana[_team] >= c.cost and _pleases(c) else []
	for u in _ours:
		if _g.mana[_team] >= _g.price(c, u) and not _g.has(u, c.id) and _wants(c.id, u):
			return [4.0 if u.c.tribe == c.tribe else 3.0, "지금 딱 좋아요!"]
	return []
