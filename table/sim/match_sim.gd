class_name MatchSim
extends RefCounted
## The rules of a match, 20 ticks a second, nothing about drawing. A faithful copy of
## prototype/card_table/sim.js: tests/ compares the two tick by tick, so keep the order of
## every calculation when you change something.
## Distances are points of a 440 wide field. Team 0 = jade (the player), team 1 = rust.

const BOLT := 80 ## ticks between two strokes of lightning
const BREATH := 100 ## between two breaths of the dragon in its nest
const RISEN := 160 ## how long the dead of a graveyard fight
const DRAW := 2
const CALLS := 130
const SHIELDS := 110
const CHAIN := 70.0 ## how far lightning leaps from the one it hits
const GUARD := 78.0 ## how far a guardian covers his friends
const TRAP := 14.0 ## how close to a bear trap one has to step
const EGG := 240.0 ## health of the casket in which a lich waits

## What happened during the last step, for the view: Dictionaries with a "type"
var events: Array[Dictionary] = []
var casts: Array[Dictionary] = [] ## magic on its way: at which tick, whose, which card
var rules: Rules
var tick: int
var table: Dictionary
var units: Array[Body] = []
var decks: Array[Body] = []
var lands: Array[Land] = [null] ## 1 to 5
var traps: Array[Dictionary] = [] ## bear traps on the ground: x, y, team, by, dmg, hold, id
var fires: Array[Dictionary] = [] ## ground that a breath has set alight: x, y, r, team, dmg (a second), until
const NEVER := 1 << 30
var hands: Array[Array] = [[], []] ## team -> Array of HandCard
var mana: Array[float] = [0.0, 0.0]
var levels: Array[Dictionary] = [{}, {}] ## of the cards of each side, by card; none is 1
var gush: Array[float] = [1.0, 1.0] ## how much faster the mana of each side comes; for weak and strong opponents
var bonds: Array[Dictionary] = [{}, {}]
var winner: int = -1 ## 0, 1 or DRAW
var why: String
var captures: int
var lays: Array[int] = [0, 0]
var linked_at: int
var extra: bool ## overtime is being played
var draw_at: int ## when the owner of the middle draws the next card
var rng: SimRng
var _id: int = 1


var halted: bool ## a lesson stands still: nobody moves or strikes, but cards can be played
var tied: bool ## in a lesson our units stay on their land
var firm: bool ## in a lesson our lands are nearly taken, but never quite
var only: int ## in a lesson our units can be put on no other land than this one, 0 for all
var longer: int ## ticks that a match lasts beyond the usual ones
var siege: Array[float] = [1.0, 1.0] ## how much faster units strike at a castle than at a foe
var forts: Array[float] = [1.0, 1.0] ## how strong each castle is, 1 for one that has not grown


func _init(with: Rules, on: Dictionary, start: int, deck_lists: Array) -> void:
	rules = with
	table = on
	rng = SimRng.new(start)
	for team in 2:
		mana[team] = rules.mana["start"]
		for id: String in deck_lists[team]:
			var h := HandCard.new(id)
			if rules.cards[id].land:
				h.ready = rules.land_first
				h.rest = rules.land_first
			hands[team].append(h)
		var d := Body.new()
		var place := rules.places[rules.home(team)]
		d.is_deck = true
		d.team = team
		d.x = place.x
		d.y = place.y
		d.r = rules.deck["r"]
		d.hp = rules.deck["hp"]
		d.max_hp = d.hp
		decks.append(d)
	for n in range(1, 6):
		var given: bool = rules.map["given"].has(float(n))
		var free: bool = n == 3 and rules.map["middle"]
		lands.append(Land.new(n, table["start"] if given or free else "", (1 if n == 5 else 0) if given else -1))


## A castle that has grown stands longer and shoots harder; before the first step
func fortify(team: int, strong: float) -> void:
	forts[team] = strong
	decks[team].max_hp = roundf(rules.deck["hp"] * strong)
	decks[team].hp = decks[team].max_hp


## Breaks the circles of who aims at whom, so that the memory is freed
func close() -> void:
	for u in units:
		u.target = null
		u.whom = null
		u.inside = null
	units.clear()


# ---- questions

static func dist(a: Body, b: Body) -> float:
	var dx := a.x - b.x
	var dy := a.y - b.y
	return sqrt(dx * dx + dy * dy)


static func gap(ax: float, ay: float, bx: float, by: float) -> float:
	var dx := ax - bx
	var dy := ay - by
	return sqrt(dx * dx + dy * dy)


func has(u: Body, aura: String) -> bool:
	return u.auras.get(aura, 0) > tick


func active(u: Body) -> bool:
	return u.hp > 0 and u.spawn <= 0 and not u.inside


## The tick at which the clock runs out
func ends_at() -> int:
	return rules.match_length + longer + (rules.overtime if extra else 0)


## The end is near: castles break more easily, mana comes faster
func rushing() -> bool:
	return tick >= rules.match_length + longer - rules.rush_time


## How many times faster mana comes now
func flow() -> float:
	return rules.overtime_mana if extra else rules.rush_mana if rushing() else 1.0


## The more lands, the faster the mana: 1.0 without any
func wealth(team: int) -> float:
	return 1 + rules.land_mana * count(team)


## All lands of a side, the middle too
func count(team: int) -> int:
	var n := 0
	for i in range(1, 6):
		if lands[i].owner == team:
			n += 1
	return n


## How much stronger a card is at its level
func might(team: int, card: String) -> float:
	return 1 + rules.level_gain * (levels[team].get(card, 1) - 1)


func held(team: int) -> int:
	var n := 0
	for i in range(1, 6):
		if i != 3 and lands[i].owner == team:
			n += 1
	return n


func landless(team: int) -> bool:
	for i in range(1, 6):
		if lands[i].owner == team:
			return false
	return true


## Pushed back: one land or none while the other side has the middle
func behind(team: int) -> bool:
	return held(team) < rules.middle_needs and lands[3].owner == 1 - team


## Once taken, the middle stays with its owner even if their lands grow fewer
func may_take(team: int, n: int) -> bool:
	return n != 3 or held(team) >= rules.middle_needs


func may_place(team: int, n: int) -> bool:
	if only and team == 0:
		return n == only
	return n == rules.home(team) or n >= 1 and n <= 5 and (lands[n].owner == team or _free(team, n))


## A land that is nobody's and goes to whoever puts a card there first
func _free(team: int, n: int) -> bool:
	return rules.first_owns and lands[n].kind != "" and lands[n].owner < 0 and may_take(team, n)


## Lands go on the own side, or on the middle
func may_lay(team: int, n: int) -> bool:
	if not rules.lies(n) or rules.near(1 - team).has(n):
		return false
	return lands[n].owner == team if lands[n].kind else may_take(team, n)


## Which node a card dropped at x, y would land on, or -1
func node_at(x: float, y: float) -> int:
	for n in range(1, 6):
		if rules.inside(n, x, y, -6):
			return n
	for n: int in [Rules.OWN_DECK, Rules.FOE_DECK]:
		if rules.inside(n, x, y, -22): # easy to hit with a thumb
			return n
	return -1


## The unit an enchantment dropped at x, y would go on, or null
func aura_at(team: int, x: float, y: float) -> Body:
	var best: Body = null
	var least := INF
	for u in units:
		if u.hp <= 0 or u.team != team:
			continue
		var d := gap(u.x, u.y, x, y)
		if d < u.r + 26 and d < least:
			least = d
			best = u
	return best


func price(c: CardDef, u: Body) -> int:
	if not c.aura or rules.whole:
		return c.cost
	return rules.aura_cost[0 if u and u.c.tribe == c.tribe else 1]


## Whether a card of this kind could go on this node, whatever it costs
func fits(team: int, c: CardDef, n: int) -> bool:
	if c.land:
		return may_lay(team, n) and lands[n].kind != c.land
	return c.spell or may_place(team, n)


## A card that falls a little beside its place slides to the nearest one where it may stay; else it stays where it fell
func settle(team: int, c: CardDef, at: Vector2) -> Vector2:
	if c.aura:
		if aura_at(team, at.x, at.y):
			return at
		var best := at
		var least := rules.slide
		for u in units:
			if u.hp > 0 and u.team == team and gap(u.x, u.y, at.x, at.y) < least:
				least = gap(u.x, u.y, at.x, at.y)
				best = Vector2(u.x, u.y)
		return best
	var on := node_at(at.x, at.y)
	if on >= 0 and fits(team, c, on):
		return at
	var best := at
	var least := rules.slide * (0.5 if on >= 0 else 1.0) # on a wrong land the finger must be close to the right one
	for n in rules.places.size():
		if not fits(team, c, n) or c.spell and not rules.lies(n):
			continue
		var p := rules.places[n]
		var q := Vector2(clampf(at.x, p.x - p.w / 2 + 8, p.x + p.w / 2 - 8), clampf(at.y, p.y - p.h / 2 + 8, p.y + p.h / 2 - 8))
		if q.distance_to(at) < least:
			least = q.distance_to(at)
			best = q
	return best


## Why this card cannot be played there: a word for the UI to explain, "" if it can
func problem(team: int, slot: int, x: float, y: float) -> String:
	var h: HandCard = hands[team][slot]
	var c := rules.cards[h.card]
	if winner >= 0:
		return "over"
	if h.spent:
		return "spent"
	if h.ready > tick:
		return "resting"
	if rules.whole and c.is_magic():
		if reached(team, c).is_empty():
			return "needs_ours" if c.aura else "needs_foe"
		return "mana" if mana[team] < c.cost - h.gift else ""
	var on := aura_at(team, x, y) if c.aura else null
	if c.aura and not on:
		return "needs_unit"
	var need := price(c, on) - h.gift
	if mana[team] < need:
		return "mana_other_tribe" if c.aura and need > c.cost else "mana"
	if c.aura:
		return ""
	var n := node_at(x, y)
	if n < 0:
		return "off_land"
	if c.land:
		if not may_lay(team, n):
			return "middle_locked" if n == 3 and not lands[3].kind else "not_ours_to_lay"
		return "same_land" if lands[n].kind == c.land else ""
	if not c.spell and not may_place(team, n):
		return "not_ours"
	return ""


func level(team: int, tribe: String) -> int:
	var n := 0
	for need: float in rules.bonds["need"]:
		if bonds[team].get(tribe, 0) >= need:
			n += 1
	return n


func _bond(u: Body, tribe: String) -> float:
	if u.c.tribe != tribe:
		return 0.0
	var n := level(u.team, tribe)
	return rules.bonds[tribe]["gain"][n - 1] if n else 0.0


func _open(n: int) -> bool:
	return n == Rules.OWN_DECK or n == Rules.FOE_DECK or lands[n].kind != ""


## Can a unit walk from one side's lands to the other's?
func linked() -> bool:
	var todo: Array[int] = rules.near(0).filter(_open)
	var i := 0
	while i < todo.size():
		for e: Rules.Step in rules.next[todo[i]]:
			if e.to != Rules.OWN_DECK and e.to != Rules.FOE_DECK and _open(e.to) and not todo.has(e.to):
				todo.append(e.to)
		i += 1
	return rules.near(1).any(func(n: int) -> bool: return todo.has(n))


func _note_link() -> void:
	if not linked_at and linked():
		linked_at = tick
		events.append({"type": "link"})


## How long somebody has to stand on a land to take it: walls hold them up
func capture_time(l: Land) -> int:
	var walls := _power(l, "hold", l.owner, true)
	return int(rules.capture * (walls if walls else 1.0))


## What a land does to a team's units: `good` helps them, otherwise it hampers them
func _power(l: Land, key: String, team: int, good: bool) -> float:
	if l and l.kind and l.owner >= 0 and (l.owner == team) == good:
		return rules.lands[l.kind].get(key, 0.0)
	return 0.0


## The land under a body's feet: what it does counts from the first step onto it
func under(u: Body) -> Land:
	if u.c.fly:
		return null
	for i in range(1, 6):
		if lands[i].kind and rules.inside(i, u.x, u.y):
			return lands[i]
	return null


# ---- playing a card

func _add(team: int, card: String, at: int, x: float, y: float) -> Body:
	var u := Body.new()
	u.c = rules.cards[card]
	u.id = _id
	_id += 1
	u.team = team
	u.card = card
	u.r = u.c.r
	u.might = might(team, card)
	u.hp = roundf(u.c.hp * u.might)
	u.max_hp = u.hp
	u.at = at
	u.spawn = 6 if u.c.haste else 20
	u.pick = rng.roll()
	u.spot_x = (rng.roll() - 0.5) * 70
	u.spot_y = (rng.roll() - 0.5) * 50
	u.x = x
	u.y = y
	if u.c.hides:
		u.auras["cloak"] = tick + u.spawn + u.c.hides
	units.append(u)
	return u


## Returns "" when it was played, else the same words as problem()
func play(team: int, slot: int, x: float, y: float) -> String:
	var no := problem(team, slot, x, y)
	if no:
		return no
	var h: HandCard = hands[team][slot]
	var c := rules.cards[h.card]
	var on := aura_at(team, x, y) if c.aura else null
	var need := price(c, on)
	mana[team] -= need - h.gift
	h.gift = 0
	h.rest = need * rules.rest_per_mana
	h.ready = tick + h.rest
	if c.once:
		h.spent = true
		h.ready = NEVER
	if rules.whole and c.is_magic():
		casts.append({"at": tick + rules.cast, "team": team, "card": h.card})
		events.append({"type": "cast", "team": team, "card": h.card, "slot": slot})
	elif c.aura:
		_enchant(on, h.card, c, team)
	elif c.spell:
		for u in units:
			if u.team != team and u.hp > 0 and gap(u.x, u.y, x, y) <= c.radius + u.r:
				_hurt(u, c.damage * might(team, h.card), "spell")
		events.append({"type": "fire", "x": x, "y": y, "r": c.radius, "team": team, "card": h.card})
	elif c.land:
		_lay(team, node_at(x, y), c.land, might(team, h.card))
	else:
		var n := node_at(x, y)
		var p := rules.places[n]
		if n >= 1 and n <= 5 and lands[n].owner < 0:
			lands[n].owner = team
			captures += 1
			draw_at = tick + rules.middle_draw
			events.append({"type": "capture", "n": n, "team": team})
		for i in maxi(c.count, 1):
			var off := (i - (c.count - 1) / 2.0) * 24 if c.count else 0.0
			_add(team, h.card, n, clampf(x + off, p.x - p.w / 2 + c.r, p.x + p.w / 2 - c.r),
				clampf(y, p.y - p.h / 2 + c.r, p.y + p.h / 2 - c.r))
		events.append({"type": "summon", "x": x, "y": y, "team": team, "card": h.card})
	return ""


## Whom magic of this side works on: an enchantment on all its own units, an attack on all others
func reached(team: int, c: CardDef) -> Array[Body]:
	return units.filter(func(u: Body) -> bool: return u.hp > 0 and (u.team == team) == (c.aura > 0))


## Magic over the whole battlefield
func _cast(team: int, card: String, c: CardDef) -> void:
	var all := reached(team, c)
	var hit: Array[int] = []
	for u in all:
		hit.append(u.id)
	events.append({"type": "magic", "team": team, "card": card, "hit": hit})
	for u in all:
		if c.aura:
			_enchant(u, card, c, team)
			continue
		if has(u, "nullify"):
			continue
		_hurt(u, c.damage * might(team, card), "spell")
		if c.slow and not _pure(u):
			u.slowed = maxi(u.slowed, tick + c.slow)
			u.dulled = maxi(u.dulled, tick + c.slow)
		if c.stun:
			u.stun = maxi(u.stun, c.stun)
		if c.root:
			_root(u, c.root)


func _enchant(u: Body, card: String, c: CardDef, team: int) -> void:
	var lasts := roundi(c.aura * might(team, card))
	u.auras[card] = tick + lasts
	if card == "double":
		var twin := u.twin()
		twin.id = _id
		_id += 1
		twin.x = u.x + 16
		twin.y = u.y + 10
		twin.hp = ceilf(u.hp / 2)
		twin.spot_x = -u.spot_x
		twin.spot_y = -u.spot_y
		twin.leaves = tick + lasts
		units.append(twin)
	events.append({"type": "aura", "x": u.x, "y": u.y, "team": team, "card": card, "id": u.id})


func _lay(team: int, n: int, kind: String, more: float = 1) -> void:
	var covered := lands[n].kind != ""
	if not covered: # a new land, not a cover
		mana[team] = minf(rules.mana["max"], mana[team] + (rules.middle_gift if n == 3 else float(rules.mana["gift"])) * more)
	lands[n] = Land.new(n, kind, team if covered or n != 3 or rules.first_owns else -1)
	if n == 3 and not covered:
		draw_at = tick + rules.middle_draw
	for h: HandCard in hands[team]:
		if rules.cards[h.card].land:
			h.rest = rules.land_rest
			h.ready = tick + rules.land_rest
	lays[team] += 1
	_note_link()
	events.append({"type": "lay", "n": n, "team": team})


# ---- fighting

## kind: "arrow", "spell" or "" for a plain blow, "blast", "thorn" and "wear" (sickness, hot ground) only for the eye; by = the unit that did it.
## Returns the damage that is left over, which can go on to the next one.
func _hurt(e: Body, dmg: float, kind: String = "", by: Body = null) -> float:
	if e.is_deck:
		e.hp = maxf(0, e.hp - dmg * (rules.rush_deck if rushing() else 1.0))
		return 0
	if kind == "arrow" and (has(e, "ward") or _walled(e, by)) or kind == "spell" and has(e, "nullify"):
		events.append({"type": "block", "x": e.x, "y": e.y, "team": e.team})
		return 0
	if e.c.parry and not e.parried and by and by != e and not by.is_deck and kind != "thorn":
		e.parried = true
		events.append({"type": "block", "x": e.x, "y": e.y, "team": e.team})
		if can_hit(e, by) and dist(e, by) <= 120:
			_hurt(by, e.c.show * e.might, "", e)
		return 0
	if e.veil and by and by != e and kind != "thorn": # the butterflies take it, then they are gone
		e.veil = false
		events.append({"type": "block", "x": e.x, "y": e.y, "team": e.team})
		return 0
	var cover := _power(under(e), "cover", e.team, true)
	dmg = floorf(dmg * (cover if cover else 1.0) * (1.2 if has(e, "rage") else 1.0) * (1 - _bond(e, "human")) \
		* (1 - _guarded(e)) * (0.6 if has(e, "steady") else 1.0) * (0.65 if has(e, "nullify") else 1.0) * ((1 - e.c.stone if e.c.stone else 1.5) if e.down > 0 else 1.0) + 0.5)
	if e.shield > 0:
		var kept := minf(e.shield, dmg)
		e.shield -= kept
		dmg -= kept
		if not dmg:
			events.append({"type": "block", "x": e.x, "y": e.y, "team": e.team})
			return 0
	var low := minf(e.hp, 10) if has(e, "breath") else 0.0
	var done := minf(dmg, e.hp - low)
	e.hp -= done
	e.flash = 4
	if done:
		e.asleep = 0
	if e.greets > tick and done and kind != "wear":
		e.greets = 0
		e.stun = 0
	if done and (by or e.hit_tick != tick): # only told, the rules never ask
		e.hit_by = by.id if by else 0
		e.hit_kind = kind
		e.hit_tick = tick
	if by:
		if by.hp > 0:
			_heal(by, done * (by.c.drain + (1.0 if has(by, "leech") else 0.0) + _bond(by, "dark") + _spur(by, "sip")))
		if has(by, "vines"):
			_root(e, 30)
		if has(by, "plague") and not _pure(e):
			e.sick = tick + 80
		if e.hp <= 0 and has(by, "loot"):
			mana[by.team] = minf(rules.mana["max"], mana[by.team] + 2)
		if e.hp <= 0 and by.c.steals:
			mana[by.team] = minf(rules.mana["max"], mana[by.team] + by.c.steals)
		if done and has(e, "thorns"):
			_hurt(by, done * 0.7, "thorn")
		elif done and e.c.thorns and kind != "thorn":
			_hurt(by, done * e.c.thorns, "thorn")
		var prick := _power(under(e), "prick", e.team, true)
		if done and prick and kind != "thorn":
			_hurt(by, done * prick, "thorn")
	return 0.0 if low else dmg - done


## Health comes back, unless the plague doctor forbids it
func _heal(u: Body, health: float) -> void:
	if u.blighted <= tick:
		u.hp = minf(u.max_hp, u.hp + health)


func _root(e: Body, ticks: int) -> void:
	if not _pure(e):
		e.rooted = tick + ticks


## Beside the unicorn nobody is slowed, held or poisoned
func _pure(e: Body) -> bool:
	return not e.is_deck and units.any(func(v: Body) -> bool: return v.c.pure and v.team == e.team and v.at == e.at and active(v))


## Whether the gate stands between e and who shoots at him
func _walled(e: Body, by: Body) -> bool:
	return by != null and units.any(func(v: Body) -> bool: return v.c.wall and v != e and v.team == e.team and active(v) and v.egg <= tick \
		and dist(v, e) <= v.c.wall + e.r and dist(by, v) < dist(by, e))


## The best guardian close by; he does not cover himself
func _guarded(e: Body) -> float:
	var most := 0.0
	for v in units:
		if v.c.guard > most and v != e and v.team == e.team and active(v) and dist(v, e) <= GUARD + e.r:
			most = v.c.guard
	return most


## Swords do not reach what flies
func can_hit(u: Body, e: Body) -> bool:
	return e.is_deck or not e.c.fly or u.c.fly or u.c.ranged or e.netted > tick


func _reach(u: Body, e: Body) -> float:
	var far := _power(under(u), "range", u.team, true) if u.c.ranged else 0.0
	var short := _power(under(u), "short", u.team, false) if u.c.ranged else 0.0 # sand in the eyes
	return (u.c.reach * 1.3 + 8 if has(u, "longshot") else u.c.reach) * (far if far else 1.0) * (short if short else 1.0) + u.r + e.r


## Two bodies can fight when they share a land, or the path that touches it
func _can_fight(u: Body, e: Body) -> bool:
	if e.hp <= 0 or not e.is_deck and (e.spawn > 0 or e.inside) or not can_hit(u, e):
		return false
	var d := dist(u, e)
	if d <= _reach(u, e):
		return true
	if d > rules.sight + (60 if e.is_deck else 0):
		return false
	if e.is_deck:
		var n := rules.home(e.team)
		return u.at == n or u.to == n
	return u.at == e.at or u.at == e.to or u.to >= 0 and (u.to == e.at or u.to == e.to)


func _may_hit_deck(team: int) -> bool:
	return rules.near(1 - team).any(func(n: int) -> bool: return lands[n].owner == team)


## Hunters choose one foe and stay with him
func _find_prey(u: Body) -> Body:
	if u.target and not u.target.is_deck and active(u.target) and not has(u.target, "cloak") and _can_fight(u, u.target):
		return u.target
	var best: Body = null
	var most := -INF
	for e in units:
		if e.team == u.team or not active(e) or has(e, "cloak") or not _can_fight(u, e):
			continue
		var worth := -e.hp if u.c.hunts == "weak" else dist(u, e) + (200.0 if e.c.ranged else 0.0)
		if worth > most:
			most = worth
			best = e
	return best


func _find_target(u: Body) -> Body:
	if u.c.hunts:
		var prey := _find_prey(u)
		if prey:
			return prey
	var foe: Body = null
	var bait: Body = null
	var foe_d := INF
	var bait_d := INF
	for e in units:
		if e.team == u.team or not active(e) or has(e, "cloak"):
			continue
		var d := dist(u, e)
		if d >= foe_d and not (e.c.taunt and d <= rules.taunt and d < bait_d) or not _can_fight(u, e):
			continue
		if d < foe_d:
			foe_d = d
			foe = e
		if e.c.taunt and d <= rules.taunt and d < bait_d:
			bait_d = d
			bait = e
	if bait or foe:
		return bait if bait else foe
	var deck := decks[1 - u.team]
	return deck if _may_hit_deck(u.team) and _can_fight(u, deck) else null


## Canyon: only the first few of a team fight, the rest wait behind
func _crowded(u: Body) -> bool:
	var l := under(u)
	var most := _power(l, "crowd", u.team, false)
	if not most:
		return false
	var n := 0
	for v in units:
		if v != u and v.team == u.team and v.atk and under(v) == l:
			n += 1
	return n >= most


func _mates(u: Body, tribe: String) -> int:
	var n := 0
	for v in units:
		if v != u and v.team == u.team and v.at == u.at and active(v) and v.c.tribe == tribe:
			n += 1
	return n


## Next step of the cheapest way to a land this team lacks, or to the deck
func _route(u: Body) -> Rules.Step:
	if tied and u.team == 0:
		return null
	var cost: Array[float] = []
	cost.resize(7)
	cost.fill(INF)
	var first: Array[Rules.Step] = []
	first.resize(7)
	var done: Array[bool] = []
	done.resize(7)
	cost[u.at] = 0
	var goal_deck := rules.home(1 - u.team)
	var may_hit := _may_hit_deck(u.team)
	while true:
		var n := -1
		for i in 7:
			if not done[i] and cost[i] < INF and (n < 0 or cost[i] < cost[n]):
				n = i
		if n < 0:
			return null
		done[n] = true
		if n == goal_deck and may_hit or n >= 1 and n <= 5 and lands[n].kind and lands[n].owner != u.team and may_take(u.team, n):
			return first[n]
		if n == goal_deck and n != u.at:
			continue # no way through, but a way back
		for e: Rules.Step in rules.next[n]:
			if not _open(e.to) or e.to == goal_deck and not may_hit:
				continue
			# each body leans to one side a little, so that ties split up
			var c := cost[n] + e.length + (u.pick if rules.places[e.to].x > 220 else 1 - u.pick) * 30
			if c < cost[e.to]:
				cost[e.to] = c
				first[e.to] = first[n] if first[n] else e
	return null


## The most that a friend on the same land gives him
func _spur(u: Body, power: String) -> float:
	var most := 0.0
	for card: String in rules.spurs[power]:
		var gives: float = rules.cards[card].get(power)
		if gives > most and units.any(func(v: Body) -> bool: return v.card == card and v != u and v.team == u.team and v.at == u.at and active(v)):
			most = gives
	return most


func _walk(u: Body, x: float, y: float) -> void:
	if u.rooted > tick:
		return
	var on := under(u)
	var slow := 0.0 if has(u, "steady") or _pure(u) else _power(on, "speed", u.team, false)
	var wind := _power(on, "haste", u.team, true)
	var s := u.c.speed / Rules.TPS * (slow if slow else 1.0) * (wind if wind else 1.0) * (2.0 if has(u, "boots") else 1.5 if has(u, "moon") else 1.0) \
		* (rules.outer_speed if u.via else 1.0) * (0.5 if u.slowed > tick else 1.0) * (1 + _spur(u, "hurry"))
	var d := gap(x, y, u.x, u.y)
	if d < 0.5:
		return
	s = minf(s, d)
	u.run += s
	u.x += (x - u.x) / d * s
	u.y += (y - u.y) / d * s


func _strike(u: Body, hit: AttackDef.Hit) -> void:
	var dmg := hit.damage + (u.c.formation if u.c.formation and _mates(u, "human") else 0.0)
	if u.c.horde:
		dmg += mini(3, _mates(u, "goblin")) * u.c.horde
	if u.c.charge and u.run >= 48:
		dmg *= 2
	u.run = 0
	if u.c.first and not u.struck:
		dmg *= u.c.first
	u.struck = true
	if u.edge:
		dmg += u.edge / maxi(1, u.atk.hits.size() if u.atk else 1)
	if u.cursed > tick:
		dmg *= 0.65
	dmg *= 1 + 0.08 * u.fed
	if u.atk and u.atk.tends:
		_tend(u, u.atk.tends)
	if u.atk and u.atk.mend:
		for v in units:
			if v != u and v.team == u.team and v.hp > 0 and dist(u, v) <= 60 + v.r:
				if v.hp < v.max_hp:
					events.append({"type": "mend", "x": v.x, "y": v.y, "team": v.team})
				_heal(v, u.atk.mend)
	if has(u, "longshot"):
		dmg *= 1.6
	if has(u, "moon"):
		dmg *= 1.6
	if has(u, "vines"):
		dmg *= 1.4
	dmg *= u.might * (1 + _bond(u, "goblin")) * (1 + _spur(u, "cheer"))
	if units.any(func(v: Body) -> bool: return v.team == u.team and v.at == u.at and has(v, "banner")):
		dmg *= 1.5
	if has(u, "cloak"):
		dmg *= 1.5 if u.c.hides else 3.0
	u.auras.erase("cloak") # the first blow gives it away
	var t := u.target
	if u.atk and (u.atk.line or u.atk.fan):
		_breathe(u, hit, dmg)
		_jolt(u, t, dmg)
		return
	if u.c.dive:
		if t and t.is_deck:
			_hurt(t, u.c.blast * u.might)
		u.hp = 0 # and _fall lets him burst
		return
	if hit.area:
		for e in units:
			if e.team != u.team and active(e) and can_hit(u, e) and dist(u, e) <= hit.area + rules.area_more + e.r:
				_hurt(e, dmg, "", u)
				_touch(u, e)
				if u.atk and u.atk.pull and e.c.r < 20 and not has(e, "steady"):
					var d_ := maxf(1, dist(u, e))
					var k := clampf(d_ - u.r - e.r, 0, u.atk.pull) / d_
					e.x += (u.x - e.x) * k
					e.y += (u.y - e.y) * k
		var d := decks[1 - u.team]
		if t and t.is_deck and dist(u, d) <= hit.area + rules.area_more + d.r:
			_hurt(d, dmg)
		events.append({"type": "area", "card": u.card, "x": u.x, "y": u.y, "r": hit.area, "team": u.team})
		_jolt(u, t, dmg)
		return
	if not t or t.hp <= 0 or t.inside or dist(u, t) > _reach(u, t) + 14:
		return
	if u.c.ranged:
		events.append({"type": "arrow", "x": u.x, "y": u.y, "tx": t.x, "ty": t.y, "team": u.team, "by": u.id})
	var left := _hurt(t, dmg, "arrow" if u.c.ranged else "", u)
	_touch(u, t)
	if u.c.splash:
		for e in units:
			if e != t and e.team != u.team and active(e) and dist(e, t) <= u.c.splash + e.r:
				_hurt(e, dmg * 0.6, "blast", u)
				_touch(u, e)
		events.append({"type": "area", "card": u.card, "x": t.x, "y": t.y, "r": u.c.splash, "team": u.team})
	if not t.is_deck and u.atk and u.atk.root:
		_root(t, u.atk.root)
	if u.atk and u.atk.sleep and not t.is_deck and t.hp > 0:
		t.asleep = tick + u.atk.sleep
		events.append({"type": "sleep", "x": t.x, "y": t.y, "team": t.team})
	if u.c.twin:
		var other := _beside(u, t, _reach(u, t) + 14)
		if other:
			_hurt(other, dmg, "", u)
			_touch(u, other)
	if t.hp <= 0 and not t.is_deck:
		_slain(u, t, dmg)
	if u.atk and u.atk.chain:
		_leap(u, t, dmg, u.atk.chain)
	_jolt(u, t, dmg)
	if not t.is_deck and u.c.spark:
		t.marked = tick + u.c.spark
	if has(u, "flame"):
		for e in units:
			if e != t and e.team != u.team and active(e) and dist(e, t) <= 34 + e.r:
				_hurt(e, dmg, "", u)
		events.append({"type": "area", "card": u.card, "x": t.x, "y": t.y, "r": 34.0, "team": u.team})
	if t.is_deck:
		return
	_push(u, t, hit.heavy)
	if u.c.pierce and left > 0:
		var back: Body = null
		var least := INF
		for e in units:
			if e == t or e.team == u.team or not active(e) or not can_hit(u, e):
				continue
			var d := dist(e, t)
			if d <= rules.pierce + e.r + t.r and d < least and (e.x - t.x) * (t.x - u.x) + (e.y - t.y) * (t.y - u.y) > 0:
				least = d
				back = e
		if back:
			_hurt(back, left, "", u)


## The foe closest to him but t, on his land and within reach
func _beside(u: Body, t: Body, far: float) -> Body:
	var near: Body = null
	for e in units:
		if e != t and e.team != u.team and active(e) and not has(e, "cloak") and can_hit(u, e) and e.at == u.at and dist(u, e) <= far + e.r and (not near or dist(u, e) < dist(u, near)):
			near = e
	return near


## What some do when their blow kills
func _slain(u: Body, t: Body, dmg: float) -> void:
	if u.c.hides:
		u.auras["cloak"] = tick + u.c.hides
		u.leapt = false
	if u.c.follow:
		var e := _beside(u, t, u.c.follow)
		if e:
			_spring(u, e, 1)
			u.target = e
			_hurt(e, dmg, "", u)


## Leaps to e at once: side 1 = in front of him, -1 = behind his back
func _spring(u: Body, e: Body, side: int) -> void:
	var d := maxf(1, dist(u, e))
	var away := (u.r + e.r) * side / d
	events.append({"type": "spring", "x": u.x, "y": u.y, "tx": e.x + (u.x - e.x) * away, "ty": e.y + (u.y - e.y) * away, "team": u.team, "by": u.id})
	var from := Vector2(u.x, u.y)
	u.x = e.x + (from.x - e.x) * away
	u.y = e.y + (from.y - e.y) * away


## Beside the storm mage a part of every blow leaps on to one foe more
func _jolt(u: Body, t: Body, dmg: float) -> void:
	var part := _spur(u, "jolt")
	if part and t and not t.is_deck:
		_leap(u, t, dmg * part, 1)


## Lightning leaps from the one who is hit to the foes closest to it
func _leap(u: Body, t: Body, dmg: float, many: int) -> void:
	var near: Array[Body] = units.filter(func(e: Body) -> bool: return e != t and e.team != u.team and active(e) and dist(e, t) <= CHAIN + e.r)
	near.sort_custom(func(a: Body, b: Body) -> bool: return a.id < b.id if dist(a, t) == dist(b, t) else dist(a, t) < dist(b, t))
	for e: Body in near.slice(0, many):
		events.append({"type": "leap", "x": t.x, "y": t.y, "tx": e.x, "ty": e.y, "team": u.team})
		_hurt(e, dmg, "blast", u)
		_touch(u, e)


## What his blow leaves on the one who got it
func _touch(u: Body, e: Body) -> void:
	if e.is_deck or e.hp <= 0:
		return
	var pure := _pure(e)
	if u.c.chill and not pure:
		e.slowed = tick + u.c.chill
	if u.c.webs and not pure:
		e.rooted = tick + u.c.webs
		e.webbed = tick + u.c.webs + 10
	if u.c.nets and e.c.fly and (not e.netted or e.netted + 60 <= tick):
		e.netted = tick + u.c.nets
		_root(e, u.c.nets)
		events.append({"type": "net", "x": e.x, "y": e.y, "team": e.team, "id": e.id})
	if u.c.blight:
		e.blighted = tick + u.c.blight
	if u.c.venom and not pure:
		e.sick = maxi(e.sick, tick + u.c.venom)
	if u.c.curse:
		e.cursed = tick + u.c.curse
	if u.c.dull:
		e.dulled = tick + u.c.dull
	if e.hp <= e.max_hp * u.c.reap:
		_hurt(e, e.hp * 9, "", u)


func _tend(u: Body, health: float) -> void:
	var worst: Body = null
	for v in units:
		if v != u and v.team == u.team and active(v) and v.hp < v.max_hp and dist(u, v) <= 130 + v.r and (not worst or v.hp / v.max_hp < worst.hp / worst.max_hp):
			worst = v
	if worst:
		_heal(worst, health * u.might)
		events.append({"type": "mend", "x": worst.x, "y": worst.y, "team": u.team})


## Some do more than fight: they call others, or shield them
func _step_gift(u: Body) -> void:
	if u.held:
		_digest(u)
	if u.c.gift and active(u) and tick >= u.due and u.egg <= tick and not u.young:
		_give(u)
	if not (u.c.calls or u.c.shields or u.c.veils) or not active(u) or tick < u.due:
		return
	if u.c.calls and u.target and u.target.hp > 0:
		u.due = tick + CALLS
		var side := 1 if tick % 2 else -1
		var v := _add(u.team, u.c.calls, u.at, u.x + side * 22, u.y)
		v.to = u.to
		v.via = u.via
		v.hp = v.max_hp / 2
		v.leaves = tick + RISEN
		events.append({"type": "raise", "x": v.x, "y": v.y, "team": u.team})
	elif u.c.shields:
		var near: Body = null
		for v in units:
			if v != u and v.team == u.team and active(v) and v.shield <= 0 and dist(u, v) <= 110 + v.r and (not near or dist(u, v) < dist(u, near)):
				near = v
		if near:
			u.due = tick + SHIELDS
			near.shield = u.c.shields * u.might
			events.append({"type": "aura", "x": near.x, "y": near.y, "team": u.team})
	elif u.c.veils:
		var near: Body = null # who fights comes first, then who is closest
		for v in units:
			if v == u or v.team != u.team or not active(v) or v.veil or dist(u, v) > 130 + v.r:
				continue
			if not near or (v.target != null) != (near.target != null) and v.target != null or (v.target != null) == (near.target != null) and dist(u, v) < dist(u, near):
				near = v
		if near:
			u.due = tick + u.c.veils
			near.veil = true
			events.append({"type": "aura", "x": near.x, "y": near.y, "team": u.team})


## The gifts of the heroes of 12-31, by the name in rules.json; each sets when he may do it again
func _give(u: Body) -> void:
	match u.c.gift:
		"forge": # the blade of the friend who has the bluntest one
			var one: Body = null
			for v in units:
				if v != u and v.team == u.team and v.at == u.at and active(v) and v.c.show and (not one or v.edge < one.edge):
					one = v
			if one:
				u.due = tick + 100
				one.edge += 30
				events.append({"type": "forge", "x": one.x, "y": one.y, "team": u.team})
		"stars": # where most of them stand
			var at: Body = null
			var most := 0
			for e in units:
				if e.team == u.team or not active(e) or dist(u, e) > 170 + e.r:
					continue
				var n := units.filter(func(v: Body) -> bool: return v.team != u.team and active(v) and dist(v, e) <= 44 + v.r).size()
				if n > most:
					most = n
					at = e
			if at:
				u.due = tick + 120
				var x := at.x
				var y := at.y
				for e: Body in units.duplicate():
					if e.team != u.team and active(e) and gap(e.x, e.y, x, y) <= 44 + e.r:
						_hurt(e, 110 * u.might, "spell")
				events.append({"type": "star", "x": x, "y": y, "r": 44.0, "team": u.team})
		"swallow": # one small foe
			if u.held or not u.target or u.target.is_deck:
				return
			for e in units:
				if e.team != u.team and active(e) and not has(e, "cloak") and not has(e, "steady") and not e.c.fly and e.r < 15 and dist(u, e) <= 95 + e.r:
					u.held = e
					e.inside = u
					e.atk = null
					e.target = null
					u.due = tick + 80
					events.append({"type": "gulp", "x": e.x, "y": e.y, "tx": u.x, "ty": u.y, "team": u.team, "by": u.id})
					return
		"trap":
			if traps.any(func(q: Dictionary) -> bool: return q["by"] == u.id):
				return
			u.due = tick + 110
			traps.append({"x": u.x, "y": u.y, "team": u.team, "by": u.id, "dmg": 120 * u.might, "hold": 40, "id": _id})
			_id += 1
			events.append({"type": "trap", "x": u.x, "y": u.y, "team": u.team})
		"mirror": # once: the strongest foe he sees, legends too proud for it
			var best: Body = null
			for e in units:
				if e.team != u.team and active(e) and not e.c.once and not e.copy and not e.young and e.c.gift != "mirror" and dist(u, e) <= 170 + e.r \
						and (not best or e.c.cost > best.c.cost or e.c.cost == best.c.cost and e.max_hp > best.max_hp):
					best = e
			if best:
				u.due = NEVER
				var v := _add(u.team, best.card, u.at, u.x + 26, u.y)
				v.to = u.to
				v.via = u.via
				v.might = best.might
				v.max_hp = best.max_hp
				v.hp = ceilf(best.max_hp / 2)
				v.copy = true
				v.leaves = tick + 240
				events.append({"type": "mirror", "x": v.x, "y": v.y, "team": u.team})


## Who sits in the toad goes along with it, and comes out after a while, or when it dies
func _digest(u: Body) -> void:
	var e := u.held
	if e.hp > 0 and u.hp > 0 and tick < u.due:
		e.x = u.x
		e.y = u.y
		return
	u.held = null
	e.inside = null
	if e.hp <= 0:
		return
	u.due = tick + 50
	e.at = u.at
	e.to = u.to
	e.via = u.via
	e.x = u.x
	e.y = u.y + (u.r + e.r) * (1 if u.team else -1)
	e.stun = 14
	events.append({"type": "spit", "x": e.x, "y": e.y, "team": e.team})
	if u.hp > 0:
		_hurt(e, 80 * u.might, "", u)


## The first foe who steps on it is held
func _step_traps() -> void:
	for q: Dictionary in traps.duplicate():
		for e in units:
			if e.team != q["team"] and active(e) and not e.c.fly and gap(e.x, e.y, q["x"], q["y"]) <= TRAP + e.r:
				traps.erase(q)
				_root(e, q["hold"])
				_hurt(e, q["dmg"], "wear")
				events.append({"type": "snap", "x": q["x"], "y": q["y"], "team": q["team"]})
				break


## Whether e stands in the breath of u, who looks at nx, ny
func _in_breath(u: Body, a: AttackDef, nx: float, ny: float, e: Body) -> bool:
	var ahead := (e.x - u.x) * nx + (e.y - u.y) * ny
	var aside := absf((e.x - u.x) * ny - (e.y - u.y) * nx)
	if a.line:
		return ahead > -e.r and ahead <= a.line + e.r and aside <= a.wide + e.r
	return dist(u, e) <= a.fan + e.r and aside <= maxf(0, ahead) * tan(deg_to_rad(a.wide)) + e.r


## A dragon's breath reaches everybody before him, and the castle if he aims at it
func _breathe(u: Body, hit: AttackDef.Hit, dmg: float) -> void:
	var a := u.atk
	var t := u.target
	if not t:
		return
	var d := dist(u, t)
	var nx := (t.x - u.x) / d if d else 0.0
	var ny := (t.y - u.y) / d if d else (1.0 if u.team else -1.0)
	events.append({"type": "breath", "x": u.x, "y": u.y, "nx": nx, "ny": ny, "long": a.line if a.line else a.fan, "wide": a.wide, "fan": a.fan > 0, "bombs": a.bombs, "team": u.team, "by": u.id})
	for e: Body in units.duplicate(): # the slain rise while we count
		if e.team == u.team or not active(e) or not _in_breath(u, a, nx, ny, e):
			continue
		_hurt(e, dmg, "", u)
		if e.hp > 0:
			if a.root:
				_root(e, a.root)
			_push(u, e, hit.heavy)
		elif a.raises and e.leaves == Body.NEVER and not e.c.heir and not has(e, "undying"):
			var risen := _add(u.team, a.raises, e.at, e.x, e.y)
			risen.leaves = tick + RISEN
			events.append({"type": "raise", "x": e.x, "y": e.y, "team": u.team})
	if t.is_deck and _in_breath(u, a, nx, ny, t):
		_hurt(t, dmg, "", u)
	if a.burn and not t.is_deck:
		fires.append({"x": t.x, "y": t.y, "r": 34.0, "team": u.team, "dmg": a.burn, "until": tick + a.burn_for})
		events.append({"type": "burn", "x": t.x, "y": t.y, "r": 34.0, "time": a.burn_for / float(Rules.TPS)})


func _step_fires() -> void:
	if fires.is_empty():
		return
	if tick % 10 == 0:
		for f in fires:
			for e in units:
				if e.team != f["team"] and active(e) and not e.c.fly and gap(e.x, e.y, f["x"], f["y"]) <= f["r"] + e.r:
					_hurt(e, f["dmg"] / 2, "wear")
	fires.assign(fires.filter(func(f: Dictionary) -> bool: return f["until"] > tick))


func _push(u: Body, t: Body, heavy: bool) -> void:
	var l := under(t)
	var slip := _power(l, "slip", u.team, true) # on laid ice every hit pushes
	if not (heavy or slip) or t.hp <= 0 or t.c.r >= 20 or has(t, "steady"):
		return
	var more := _power(l, "push", u.team, true)
	var push := (16 if heavy else 5) * (more if more else 1.0)
	var d := dist(u, t)
	if d == 0:
		d = 1
	t.x += (t.x - u.x) / d * push
	t.y += (t.y - u.y) / d * push
	t.stun = 6
	if heavy:
		t.atk = null


## Ticks of an attack that pass in one tick of the match
func _pace(u: Body) -> int:
	var wind := _power(under(u), "pace", u.team, true)
	var k := (wind if wind else 1.0) * (2.0 if has(u, "rage") else 1.0) * (1.6 if has(u, "boots") else 1.0) * (1 + _bond(u, "elf")) \
		* (1.5 if u.c.wild and u.hp < u.max_hp / 2 else 1.0) * (1 + _spur(u, "tempo")) * (0.6 if u.dulled > tick else 1.0) * (siege[u.team] if u.target and u.target.is_deck else 1.0)
	return int(floorf(tick * k)) - int(floorf((tick - 1) * k))


func _explode(u: Body, dmg: float, radius: float, against: int) -> void:
	for e in units:
		if e.team == against and e != u and active(e) and dist(u, e) <= radius + e.r:
			_hurt(e, dmg, "blast")
	events.append({"type": "fire", "x": u.x, "y": u.y, "r": radius})


## What works on a unit by itself, even while it is stunned
func _wear(u: Body) -> void:
	if u.hp > 0 and u.c.regen:
		_heal(u, u.c.regen / Rules.TPS)
	if u.hp > 0 and has(u, "renew"):
		_heal(u, u.max_hp * 0.12 / Rules.TPS)
	if u.sick > tick and tick % 10 == 0:
		_hurt(u, 20, "wear")
	var land := under(u)
	if u.hp > 0 and tick % 10 == 0:
		var burn := _power(land, "burn", u.team, false)
		if burn:
			_hurt(u, burn / 2, "wear")
		_heal(u, _power(land, "mend", u.team, true) / 2)
	if u.leaves <= tick:
		u.hp = 0
	_fall(u)


## What happens when a unit dies. It may tear others with it: step() asks again until nobody new is dead
func _fall(u: Body) -> void:
	var land := under(u)
	if u.auras.has("bomb") and (u.hp <= 0 or u.auras["bomb"] <= tick):
		u.auras.erase("bomb")
		_explode(u, 160, 50, 1 - u.team)
		var d := decks[1 - u.team]
		if dist(u, d) <= 50 + d.r:
			_hurt(d, 160)
	if u.hp > 0:
		return
	if u.c.again and not u.rose and u.leaves == Body.NEVER:
		u.rose = true
		u.hp = u.max_hp * 0.4
		u.atk = null
		u.stun = 16
		events.append({"type": "aura", "x": u.x, "y": u.y, "team": u.team})
		return
	if u.c.returns and u.leaves == Body.NEVER and u.egg <= tick: # his soul waits in a casket; who breaks it is rid of him
		u.egg = tick + u.c.returns
		u.hp = EGG * u.might
		u.atk = null
		u.target = null
		u.auras.clear()
		events.append({"type": "casket", "x": u.x, "y": u.y, "team": u.team})
		return
	u.fallen = true
	for v in units:
		if v.c.fury and v != u and v.team == u.team and u.c.tribe == "goblin" and v.at == u.at and active(v):
			v.edge += v.c.fury
			events.append({"type": "fury", "x": v.x, "y": v.y, "team": v.team})
		if v.c.webs and u.webbed > tick and v.team != u.team and active(v) and not v.young and dist(v, u) <= 130 + u.r:
			_hatch(v, u)
			u.webbed = 0
		if v.c.feast and v.team != u.team and active(v) and dist(v, u) <= 110 + u.r:
			_heal(v, v.c.feast * v.might)
			v.fed = mini(6, v.fed + 1)
			events.append({"type": "mend", "x": v.x, "y": v.y, "team": v.team})
	if u.c.blast and not u.burst:
		u.burst = true
		_explode(u, u.c.blast, 45, 1 - u.team)
	if u.marked > tick:
		u.marked = 0
		_explode(u, 50, 30, u.team)
	if not has(u, "undying") and _regrow(land, u):
		return
	if u.c.heir and u.leaves == Body.NEVER and not has(u, "undying"):
		var heir := _add(u.team, u.c.heir, u.at, u.x, u.y)
		heir.to = u.to
		heir.via = u.via
	if has(u, "undying"):
		u.auras.erase("undying")
		u.hp = u.max_hp / 2
		u.fallen = false
		u.atk = null
		u.stun = 10
		events.append({"type": "aura", "x": u.x, "y": u.y, "team": u.team})
	elif u.leaves == Body.NEVER and _power(land, "raise", u.team, false) and tick >= land.raise_at:
		_raise(land, u)


## A small spider creeps out of who died in the web
func _hatch(queen: Body, dead: Body) -> void:
	var v := _add(queen.team, queen.card, dead.at, dead.x, dead.y)
	v.young = true
	v.r = 9
	v.max_hp = 160 * queen.might
	v.hp = v.max_hp
	v.might = 0.35 * queen.might
	v.leaves = tick + RISEN
	events.append({"type": "raise", "x": v.x, "y": v.y, "team": v.team})


## Who falls under the tree of their own side gets up again with half of the health; then the tree rests
func _regrow(l: Land, u: Body) -> bool:
	var rest := _power(l, "regrow", u.team, true)
	if not rest or u.leaves != Body.NEVER or tick < l.raise_at:
		return false
	l.raise_at = tick + int(rest)
	u.hp = u.max_hp / 2
	u.fallen = false
	u.atk = null
	u.sick = 0
	u.stun = 10
	events.append({"type": "regrow", "x": u.x, "y": u.y, "team": u.team})
	return true


## Who falls on a foreign graveyard rises again for its owner, half as strong and not for long
func _raise(l: Land, fallen: Body) -> void:
	l.raise_at = tick + int(rules.lands[l.kind]["raise"])
	var u := _add(l.owner, "zombie", l.n, fallen.x, fallen.y)
	u.hp = u.max_hp / 2
	u.leaves = tick + RISEN
	events.append({"type": "raise", "x": u.x, "y": u.y, "team": u.team})


## Lightning strikes the strongest foe on a hill of storms
func _thunder() -> void:
	if tick % BOLT:
		return
	for i in range(1, 6):
		var dmg := _power(lands[i], "bolt", lands[i].owner, true)
		if not dmg:
			continue
		var on: Body = null
		for u in units:
			if u.team != lands[i].owner and u.hp > 0 and u.spawn <= 0 and under(u) == lands[i] and (not on or u.hp > on.hp):
				on = u
		if on:
			_hurt(on, dmg, "spell")
			events.append({"type": "bolt", "x": on.x, "y": on.y, "n": i})


## The dragon breathes on all foes in its nest at once
func _dragon() -> void:
	if tick % BREATH:
		return
	for i in range(1, 6):
		var dmg := _power(lands[i], "breath", lands[i].owner, true)
		if not dmg:
			continue
		var foes := units.filter(func(u: Body) -> bool: return u.team != lands[i].owner and u.hp > 0 and u.spawn <= 0 and under(u) == lands[i])
		for u: Body in foes:
			_hurt(u, dmg, "spell")
		if foes:
			events.append({"type": "nest", "n": i, "team": lands[i].owner})


# ---- one tick

func _step_unit(u: Body) -> void:
	if u.flash > 0:
		u.flash -= 1
	if u.spawn > 0:
		u.spawn -= 1
		return
	if u.inside or u.asleep > tick:
		u.atk = null
		return
	if u.egg:
		if u.egg > tick:
			return
		u.egg = 0
		u.hp = u.max_hp / 2
		u.stun = 16
		events.append({"type": "risen", "x": u.x, "y": u.y, "team": u.team})
		return
	if u.stun > 0:
		u.stun -= 1
		return
	if u.down > 0:
		u.down -= 1
		return
	if u.atk:
		_step_attack(u)
		return
	var t := _find_target(u)
	u.target = t
	if t and not u.greeted and _greet(u, t):
		return
	if t:
		_approach(u, t)
		return
	if u.to >= 0:
		_travel(u)
		return
	var l := lands[u.at] if u.at >= 1 and u.at <= 5 else null
	if l and l.owner != u.team and may_take(u.team, l.n):
		_walk(u, rules.places[u.at].x + u.spot_x, rules.places[u.at].y + u.spot_y)
		return
	var step := _route(u)
	if step:
		u.to = step.to
		u.via = step.via


## Two who meet for the first time do not strike at once. Both stand as long, whoever they are; a blow ends it
func _greet(u: Body, t: Body) -> bool:
	if not rules.greet or t.is_deck or u.c.hides or t.c.hides or dist(u, t) >= (150 if u.c.ranged else 100):
		return false
	for q: Array in [[u, t], [t, u]]:
		var b: Body = q[0]
		if not b.greeted and not b.atk and b.spawn <= 0:
			b.greeted = true
			b.whom = q[1]
			b.greets = tick + rules.greet
			b.stun = maxi(b.stun, rules.greet)
	return true


func _step_attack(u: Body) -> void:
	if u.atk.spin and rules.spin_walks and u.target and u.target.hp > 0 and dist(u, u.target) > u.r + u.target.r + 6:
		_walk(u, u.target.x, u.target.y)
	for i in _pace(u):
		if not u.atk:
			return
		for h in u.atk.hits:
			if h.tick == u.t:
				_strike(u, h)
		u.t += 1
		if u.t >= u.atk.length:
			u.down = u.atk.fall
			u.atk = null


func _approach(u: Body, t: Body) -> void:
	if u.c.hook and not u.hooked and not t.is_deck:
		_throw_hook(u)
	if _crowded(u):
		return
	if u.c.hides and not u.leapt and not t.is_deck and u.rooted <= tick and dist(u, t) <= 120 and t.at == u.at:
		u.leapt = true
		_spring(u, t, -1)
	if dist(u, t) > _reach(u, t):
		_walk(u, t.x, t.y)
		return
	if u.c.rally and u.cycle == 1 and _mates(u, "human") >= u.c.rally:
		u.cycle = 2
	u.atk = u.c.attacks[u.cycle]
	u.t = 0 if has(u, "steady") else -int(_power(under(u), "daze", u.team, false))
	u.cycle = (u.cycle + 1) % u.c.attacks.size()


## Once: the farthest foe in reach comes to him
func _throw_hook(u: Body) -> void:
	var far: Body = null
	var most := -INF
	for e in units:
		if e.team == u.team or not active(e) or has(e, "cloak"):
			continue
		var d := dist(u, e)
		if d <= u.c.hook + e.r and d > most:
			most = d
			far = e
	if not far:
		return
	var d := most if most else 1.0
	var k := 0.0 if has(far, "steady") else maxf(0, minf(60, d - u.r - far.r)) / d
	events.append({"type": "arrow", "x": far.x, "y": far.y, "tx": u.x, "ty": u.y, "team": u.team, "by": 0})
	far.x += (u.x - far.x) * k
	far.y += (u.y - far.y) * k
	far.stun = 6
	far.atk = null
	u.hooked = true


func _travel(u: Body) -> void:
	var p := rules.places[u.to]
	if u.via and absf(u.y - p.y) > p.h / 2 - 12:
		_walk(u, u.via, p.y)
	else:
		var k := 0.4 if u.to == Rules.OWN_DECK or u.to == Rules.FOE_DECK else 1.0
		_walk(u, p.x + u.spot_x * k, p.y + u.spot_y * k)
	if rules.inside(u.to, u.x, u.y, 14):
		u.at = u.to
		u.to = -1
		u.via = 0


func _separate() -> void:
	var us: Array[Body] = units.filter(func(u: Body) -> bool: return u.hp > 0 and not u.inside)
	for i in us.size():
		var a := us[i]
		for j in range(i + 1, us.size()):
			var b := us[j]
			if a.c.fly != b.c.fly:
				continue
			var d := dist(a, b)
			var over := (a.r + b.r) * 0.9 - d
			if over <= 0:
				continue
			var nx := (b.x - a.x) / d if d else 1.0
			var ny := (b.y - a.y) / d if d else 0.0
			var wa := b.r * b.r / (a.r * a.r + b.r * b.r)
			# a small sideways part lets two walkers slip past each other
			var p := over * 0.35
			a.x -= (nx - ny * 0.3) * p * wa
			a.y -= (ny + nx * 0.3) * p * wa
			b.x += (nx - ny * 0.3) * p * (1 - wa)
			b.y += (ny + nx * 0.3) * p * (1 - wa)
	for u in us:
		if u.to < 0:
			var p := rules.places[u.at]
			var m := u.r * 0.6
			u.x = clampf(u.x, p.x - p.w / 2 + m, p.x + p.w / 2 - m)
			u.y = clampf(u.y, p.y - p.h / 2 + m, p.y + p.h / 2 - m)
		else:
			u.x = clampf(u.x, u.r, 440 - u.r)
			u.y = clampf(u.y, u.r, 640 - u.r)


func _step_lands() -> void:
	for i in range(1, 6):
		var l := lands[i]
		var on: Array[bool] = [false, false]
		var over: Array[bool] = [false, false]
		for u in units:
			if u.at == l.n and u.to < 0 and active(u):
				(over if u.c.fly else on)[u.team] = true
		if rules.flyers_take and not on[0] and not on[1]:
			on = over
		var by := (0 if on[0] else 1) if on[0] != on[1] else -1
		if by < 0 or by == l.owner or not may_take(by, l.n):
			l.by = -1
			l.hold = 0
			continue
		if l.by != by:
			l.by = by
			l.hold = 0
		l.hold += 1
		if firm and l.owner == 0:
			l.hold = mini(l.hold, capture_time(l) * 3 / 4)
		if l.hold >= capture_time(l):
			var before := l.owner
			l.owner = by
			l.by = -1
			l.hold = 0
			captures += 1
			if l.n == 3:
				draw_at = tick + 1
			events.append({"type": "capture", "n": l.n, "team": by})
			if before >= 0 and landless(before):
				events.append({"type": "last", "team": before})


func _step_decks() -> void:
	for d in decks:
		if d.wait > 0:
			d.wait -= 1
			continue
		var t: Body = null
		var least := INF
		for u in units:
			if u.team == d.team or not active(u) or has(u, "cloak"):
				continue
			var far := dist(u, d)
			if far <= rules.deck["range"] + u.r and far < least:
				least = far
				t = u
		if not t:
			continue
		_hurt(t, rules.deck["dmg"] * forts[d.team], "arrow")
		d.wait = int(rules.last["cycle"] if landless(d.team) else rules.deck["cycle"])
		events.append({"type": "arrow", "x": d.x, "y": d.y - 10, "tx": t.x, "ty": t.y, "team": d.team, "by": -1})


func _gather() -> void:
	for team in 2:
		for tribe: String in rules.tribes:
			var kinds: Dictionary[String, bool] = {}
			for u in units:
				if u.team == team and u.c.tribe == tribe and u.hp > 0:
					kinds[u.card] = true
			bonds[team][tribe] = kinds.size()


## Whoever holds the middle land draws a card there: the unit that would rest longest comes back at once, a little cheaper
func _draw_card() -> void:
	var team := lands[3].owner
	if not rules.middle_draw or team < 0 or tick < draw_at:
		return
	var best := -1
	for i in hands[team].size():
		var h: HandCard = hands[team][i]
		if rules.cards[h.card].is_unit() and not h.gift and not h.spent and h.ready > tick + 20 and (best < 0 or h.ready > (hands[team][best] as HandCard).ready):
			best = i
	if best < 0:
		return # everything is at hand: the right to draw is kept
	var drawn: HandCard = hands[team][best]
	drawn.ready = tick
	drawn.gift = 1
	draw_at = tick + rules.middle_draw
	events.append({"type": "draw", "team": team, "slot": best, "card": drawn.card})


func _finish() -> void:
	var a := decks[0]
	var b := decks[1]
	if a.hp <= 0 or b.hp <= 0:
		winner = 0 if a.hp > 0 else 1 if b.hp > 0 else DRAW
		why = "deck"
	elif tick >= ends_at():
		var more := float(count(0) - count(1))
		var stronger := a.hp - b.hp
		if rules.overtime and not more and not extra:
			extra = true
			events.append({"type": "overtime"})
			return
		var by_lands := more != 0 if rules.overtime else not stronger
		var lead := more if by_lands else stronger
		why = "lands" if by_lands else "time"
		winner = 0 if lead > 0 else 1 if lead < 0 else DRAW


func _fill_mana() -> void:
	var k := flow()
	for t in 2:
		var land_mana := 0.0
		for i in range(1, 6):
			land_mana += _power(lands[i], "mana", t, true)
		mana[t] = minf(rules.mana["max"], mana[t] + (rules.mana["regen"] * k * wealth(t) \
			* (rules.last["mana"] if landless(t) else rules.last["behind"] if behind(t) else 1.0) \
			+ (rules.mana["middle"] * k if lands[3].owner == t else 0.0) + land_mana * k) * gush[t])


## What the units, the castles and the lands do in one tick
func _move() -> void:
	# alternate the order, so that neither side always strikes first
	var order: Array[Body] = units.duplicate()
	if tick % 2 == 0:
		order.reverse()
	for u in order:
		if u.hp > 0:
			_step_unit(u)
	_step_decks()
	_separate()
	_thunder()
	_dragon()
	_step_fires()
	_step_traps()
	for u: Body in units.duplicate():
		_step_gift(u)
		_wear(u)


## Only who has just been sent out still arrives
func _stand() -> void:
	for u in units:
		u.spawn = maxi(u.spawn - 1, 0)


func step() -> void:
	if winner >= 0:
		return
	tick += 1
	while casts and casts[0]["at"] <= tick:
		var due: Dictionary = casts.pop_front()
		_cast(due["team"], due["card"], rules.cards[due["card"]])
	_gather()
	if tick == rules.match_length + longer - rules.rush_time: # rushing() from here on
		events.append({"type": "rush"})
	if rules.lies(3) and tick == rules.link_by and not linked_at and not lands[3].kind:
		lands[3] = Land.new(3, table["start"], -1)
		events.append({"type": "lay", "n": 3, "team": -1})
		_note_link()
	_fill_mana()
	_draw_card()
	if halted:
		_stand()
	else:
		_move()
	while rules.all_fall:
		var late := units.filter(func(u: Body) -> bool: return u.hp <= 0 and not u.fallen)
		if late.is_empty():
			break
		for u: Body in late:
			_fall(u)
	for u in units:
		if u.hp <= 0:
			events.append({"type": "death", "x": u.x, "y": u.y, "team": u.team, "id": u.id})
			u.target = null
			u.whom = null
			if u.held: # its belly opens
				_digest(u)
			if u.inside:
				u.inside.held = null
				u.inside = null
	units.assign(units.filter(func(u: Body) -> bool: return u.hp > 0))
	if not halted:
		_step_lands()
	_finish()
