class_name Bot
extends RefCounted
## Computer player. It follows the same rules as a person. One with craft plays as people who know the game do: it saves
## mana, sends a strong one ahead and the others right behind him, answers what comes with the card that suits it, and
## throws the fire when it is worth most.

var _g: MatchSim
var _team: int
var _pause: int
var _guard: bool
var _front: bool
var _rush: bool
var _craft: bool
var _storm := false ## a wave of its own is on the way
var _next: int = 30
var _wish: int = -1
var _ours: Array[Body] = []
var _foes: Array[Body] = []


func _init(g: MatchSim, team: int, skill: Dictionary) -> void:
	_g = g
	_team = team
	_pause = int(skill["pause"])
	_guard = skill.get("guard", false)
	_front = skill.get("front", false)
	_rush = skill.get("rush", false)

	_craft = skill.get("craft", false)


const SAVE := 8.0 ## so much mana before a wave begins
const SPENT := 2.0 ## and it is over with so little
const QUICK := 14 ## ticks between two cards of a wave


func think() -> void:
	if _g.tick < _next or _g.winner >= 0:
		return
	_ours.assign(_g.units.filter(func(u: Body) -> bool: return u.team == _team and u.hp > 0))
	_foes.assign(_g.units.filter(func(u: Body) -> bool: return u.team != _team and u.hp > 0))
	if not (_burn() or _enchant()):
		_build()
	_ours.clear()
	_foes.clear()


func _card(slot: int) -> CardDef:
	return _g.rules.cards[(_g.hands[_team][slot] as HandCard).card]


func _rested(slot: int) -> bool:
	return (_g.hands[_team][slot] as HandCard).ready <= _g.tick


func _burn() -> bool:
	if _g.rules.whole:
		return _strike_all()
	for slot in _g.hands[_team].size():
		if _card(slot).id != "firestorm":
			continue
		if not _rested(slot) or _g.mana[_team] < 2:
			return false
		var best: Body = null
		var most := -1
		for f in _foes:
			if _g.node_at(f.x, f.y) < 0:
				continue
			var worth := 0
			for u in _foes:
				if MatchSim.dist(u, f) <= _card(slot).radius + u.r:
					worth += 1
			if worth > most:
				most = worth
				best = f
		var worth_it := most >= 3 or best and _craft and most >= 2 and _takes(best)
		if worth_it and not _g.play(_team, slot, best.x, best.y):
			_next = _g.tick + _pause
			return true
		return false
	return false


## Attack magic over the whole field, which comes only once: when it does much
func _strike_all() -> bool:
	for slot in _g.hands[_team].size():
		var c := _card(slot)
		if c.is_attack() and _rested(slot) and _g.mana[_team] >= c.cost and _pays(c) and not _g.play(_team, slot, 0, 0):
			_next = _g.tick + _pause
			return true
	return false


const LATE := 1600 ## from this tick on nobody waits for the best moment
const SOON := 2000 ## and from this one on an enchantment is not kept any longer
const MANY := 4 ## so many must be hit, or one less late in the match
const WORTH := 1.6 ## lives that it takes, all shares added up, or LAST late in the match
const LAST := 1.0
const KIN := 2 ## so many own units at least must want an enchantment


func _pays(c: CardDef) -> bool:
	var late := _g.tick > LATE
	var hit := _foes.filter(func(u: Body) -> bool: return not _g.has(u, "nullify"))
	var worth := 0.0
	for u: Body in hit:
		worth += minf(1, c.damage / maxf(1, u.hp))
	if c.slow or c.stun or c.root: # holding them is worth something too
		worth += hit.filter(func(u: Body) -> bool: return u.atk != null).size() * 0.2
	return hit.size() >= MANY - int(late) and worth >= (LAST if late else WORTH)


## An enchantment for all its own units, which comes only once
func _bless() -> bool:
	for slot in _g.hands[_team].size():
		var c := _card(slot)
		if c.aura and _rested(slot) and _g.mana[_team] >= c.cost + (0 if _g.tick > LATE else 2) and _pleases(c) and not _g.play(_team, slot, 0, 0):
			return true
	return false


func _pleases(c: CardDef) -> bool:
	if _g.tick > SOON and _ours.size() > KIN and _ours.any(func(u: Body) -> bool: return u.target != null): # else it is never used
		return true
	return _ours.size() > KIN and _ours.filter(func(u: Body) -> bool: return _wants(c.id, u)).size() >= KIN - int(_g.tick > LATE)


## Enchantments, each where it does its work
func _enchant() -> bool:
	if _g.rules.whole:
		return _bless()
	for slot in _g.hands[_team].size():
		var c := _card(slot)
		if not c.aura or not _rested(slot):
			continue
		var best: Body = null
		for u in _ours:
			if _g.mana[_team] < _g.price(c, u) + 4 or _g.has(u, c.id) or not _wants(c.id, u): # units come first
				continue
			if not best or _g.price(c, u) < _g.price(c, best) or _g.price(c, u) == _g.price(c, best) and u.hp > best.hp:
				best = u
		if best and not _g.play(_team, slot, best.x, best.y):
			return true
	return false


func _hitters(u: Body) -> int:
	var n := 0
	for f in _foes:
		if f.atk and f.target == u:
			n += 1
	return n


func _shot(u: Body) -> bool:
	for f in _foes:
		if f.c.ranged and f.target == u:
			return true
	var p := _g.rules.places[_g.rules.home(1 - _team)]
	return MatchSim.gap(u.x, u.y, p.x, p.y) < _g.rules.deck["range"]


func _crowd(u: Body) -> bool:
	if not u.target or u.target.is_deck:
		return false
	var n := 0
	for f in _foes:
		if MatchSim.dist(f, u.target) < 44:
			n += 1
	return n >= 2


func _wants(aura: String, u: Body) -> bool:
	var fighting := u.atk != null and u.target != null and u.hp > u.max_hp * 0.4
	var big := u.max_hp >= 450
	match aura:
		"ward": return u.hp >= 200 and _shot(u)
		"nullify", "boots", "moon": return fighting and big
		"steady": return _hitters(u) >= 2 and big
		"banner": return fighting and _ours.filter(func(v: Body) -> bool: return v.at == u.at and v.atk).size() >= 2
		"breath", "undying": return u.atk and u.hp < 250 and big
		"longshot": return fighting and u.c.ranged
		"vines": return u.atk and u.c.ranged and _hitters(u) == 0
		"renew": return u.hp < u.max_hp * 0.5 and u.max_hp >= 700
		"cloak": return not u.atk and u.target and u.c.show >= 80
		"rage": return fighting and u.max_hp >= 300
		"flame": return fighting and _crowd(u)
		"bomb": return u.atk and _crowd(u)
		"double": return u.hp >= 500 and u.target
		"loot": return u.atk and u.target and u.target.hp < 200
		"leech": return u.atk and u.hp < u.max_hp * 0.6 and big
		"thorns": return _hitters(u) >= (1 if u.max_hp > 900 else 2)
		"plague": return fighting and not u.target.is_deck
	return false


## Large = close to home
func _depth(l: Land) -> float:
	var y := _g.rules.places[l.n].y
	return -y if _team == 1 else y


func _build() -> void:
	var mine: Array[Land] = []
	for i in range(1, 6):
		if _g.lands[i].owner == _team:
			mine.append(_g.lands[i])
	if _g.rng.roll() < 0.5: # no favourite among lands that are equally far
		mine.reverse()
	var threat: Land = null
	var front: Land = null
	for l in mine:
		if not front or _depth(l) < _depth(front):
			front = l
		if _guard and (not threat or _depth(l) > _depth(threat)) \
				and _foes.any(func(u: Body) -> bool: return u.at == l.n or u.to == l.n):
			threat = l
	if _lay_land(mine):
		return
	if _craft:
		_send(threat, front)
		return
	if _wish < 0 or not _rested(_wish):
		var can: Array[int] = []
		for i in _g.hands[_team].size():
			if _rested(i) and _card(i).is_unit():
				can.append(i)
		if can.is_empty():
			return
		_wish = can[int(floorf(_g.rng.roll() * can.size()))]
	if _g.mana[_team] < _card(_wish).cost:
		return
	var spot := threat
	if not spot:
		if _front:
			spot = front
		else:
			var i := int(floorf(_g.rng.roll() * mine.size()))
			spot = mine[i] if i < mine.size() else null
	var p := _g.rules.places[spot.n if spot else _g.rules.home(_team)]
	var back := 40.0 if _card(_wish).ranged else 0.0
	var x := p.x + (_g.rng.roll() - 0.5) * p.w * 0.5
	var y := p.y + (_g.rng.roll() - 0.5) * p.h * 0.3 + (-back if _team == 1 else back) * (1 if spot else 0)
	if not _g.play(_team, _wish, x, y):
		_wish = -1
		_next = _g.tick + _pause


## Whether this foe stands on a land that is ours and about to be lost
func _takes(u: Body) -> bool:
	var n := _g.node_at(u.x, u.y)
	if n < 1 or n > 5:
		return false
	var l := _g.lands[n]
	return l.owner == _team and l.by == 1 - _team


## With craft: an answer to who comes, or else a wave as soon as there is mana for one
func _send(threat: Land, front: Land) -> void:
	var have := _g.mana[_team]
	if have < SPENT:
		_storm = false
	elif have >= SAVE:
		_storm = true
	if not threat and not _storm:
		return
	var on := threat if threat else front
	var best := -1
	var most := -INF
	var strong_there := _ours.any(func(u: Body) -> bool: return on and u.at == on.n and not u.c.ranged and u.hp > u.max_hp * 0.5)
	for i in _g.hands[_team].size():
		var c := _card(i)
		if not c.is_unit() or not _rested(i) or c.cost > have or c.once and not _storm:
			continue
		var worth := _suits(c, threat) if threat else (c.hp * maxi(1, c.count) / 100 if not c.ranged else 0.0) if not strong_there else (6.0 if c.ranged else 2.0) + c.show * maxi(1, c.count) / 100
		worth += _g.rng.roll() * 2
		if worth > most:
			most = worth
			best = i
	if best < 0:
		return
	var p := _g.rules.places[on.n if on else _g.rules.home(_team)]
	var behind := 45.0 if _card(best).ranged else 0.0
	var x := p.x + (_g.rng.roll() - 0.5) * p.w * 0.35
	var y := p.y + (_g.rng.roll() - 0.5) * p.h * 0.2 + (-behind if _team == 1 else behind) * (1 if on else 0)
	if not _g.play(_team, best, x, y):
		_next = _g.tick + (QUICK + _pause / 6 if _storm else _pause / 2)


## How well a card answers those who come to this land
func _suits(c: CardDef, threat: Land) -> float:
	var there := _foes.filter(func(u: Body) -> bool: return u.at == threat.n or u.to == threat.n)
	var worth := 0.0
	for u: Body in there:
		if u.c.fly and not (c.ranged or c.fly):
			worth -= 5
		elif u.c.ranged and (c.haste or c.charge or c.fly):
			worth += 2
	if there.size() >= 3 and (c.splash or c.blast or c.pierce or c.count > 2):
		worth += 4
	var health := 0.0
	for u: Body in there:
		health += u.hp
	return worth - absf(health - c.show * maxi(1, c.count) * 8) / 400 - c.cost * 0.3 # neither too little nor more than is needed


## A land to stop a capture, else on an empty place
func _lay_land(mine: Array[Land]) -> bool:
	for slot in _g.hands[_team].size():
		var kind := _card(slot).land
		if not kind or not _rested(slot):
			continue
		var on: Land = null
		for l in mine:
			if l.by >= 0 and l.hold > _g.capture_time(l) / 2.0 and l.kind != kind:
				on = l
				break
		if not on:
			var order: Array[int] = _g.rules.near(_team)
			if _rush:
				order.push_front(3)
			else:
				order.append(3)
			for n in order:
				if not _g.lands[n].kind and _g.may_lay(_team, n):
					on = _g.lands[n]
					break
		if on:
			var p := _g.rules.places[on.n]
			if not _g.play(_team, slot, p.x, p.y):
				return true
	return false
