class_name Boons
extends RefCounted
## What works on a unit just now beside its own strength, in one short word each: from the friends beside it, from the land
## under it, and from enchantments. FightView shows a word when it begins.

const AURAS := {"ward": "활 막기", "nullify": "주문 막기", "steady": "피해 -40%", "banner": "공격 +50%", "breath": "안 쓰러짐", "longshot": "공격 +60%", "vines": "공격 +40%",
	"renew": "1초 +12%", "boots": "2배 빠르게", "cloak": "안 보임", "rage": "2배 빠르게", "flame": "옆까지", "bomb": "펑! 둘레 16", "double": "하나 더", "loot": "마나 +2",
	"leech": "피해만큼 회복", "thorns": "70% 되돌리기", "undying": "한 번 일어남", "moon": "공격 +60%", "plague": "4초 계속 아픔"}
const BOND := {"human": "피해 -%d%%", "elf": "공격 속도 +%d%%", "goblin": "공격 +%d%%", "dark": "피해 %d%% 회복"}


## What standing together gives a people, in one line
static func bond_line(rules: Rules, tribe: String) -> String:
	var gain: Array = rules.bonds[tribe]["gain"]
	return Words.of("2종 %s · 3종 %s") % [Words.of(BOND[tribe]) % roundi(gain[0] * 100), Words.of(BOND[tribe]) % roundi(gain[1] * 100)]


## key -> [word, whether it is good for him]
static func of(g: MatchSim, u: Body) -> Dictionary:
	var out := {}
	if u.c.formation and g._mates(u, "human"):
		out["formation"] = [Words.of("공격 +%d") % roundi(u.c.formation / 10), true]
	if u.c.horde:
		var n := mini(3, g._mates(u, "goblin"))
		if n:
			out["horde%d" % n] = [Words.of("공격 +%d") % roundi(n * u.c.horde / 10), true]
	if not g.has(u, "banner") and g.units.any(func(v: Body) -> bool: return v.team == u.team and v.at == u.at and g.has(v, "banner")):
		out["banner"] = [Words.of("공격 +50%"), true]
	var tribe := u.c.tribe
	var gain := g._bond(u, tribe) if tribe else 0.0
	if gain:
		out["bond%d" % g.level(u.team, tribe)] = [Words.of(BOND[tribe]) % roundi(gain * 100), true]
	for aura in u.auras:
		if g.has(u, aura) and AURAS.has(aura):
			out["aura " + aura] = [Words.of(AURAS[aura]), true]
	if u.sick > g.tick:
		out["sick"] = [Words.of("아픔"), false]
	if g._spur(u, "cheer"):
		out["cheer"] = [Words.of("공격 +%d%%") % roundi(g._spur(u, "cheer") * 100), true]
	if g._spur(u, "jolt"):
		out["jolt"] = [Words.of("번개 튐"), true]
	if g._spur(u, "sip"):
		out["sip"] = [Words.of("피해 %d%% 회복") % roundi(g._spur(u, "sip") * 100), true]
	if u.veil:
		out["veil"] = [Words.of("한 번 막기"), true]
	if u.rooted > g.tick:
		out["rooted"] = [Words.of("발 묶임"), false]
	if u.to < 0:
		_of_land(g, u, out)
	return out


static func _of_land(g: MatchSim, u: Body, out: Dictionary) -> void:
	var l := g.under(u)
	if not l or l.owner < 0:
		return
	var key := "land %d %s %d" % [l.n, l.kind, l.owner]
	if l.owner == u.team:
		match l.kind:
			"forest":
				out[key] = [Words.of("사거리 +25%" if u.c.ranged else "피해 -10%"), true]
			"crystal":
				if u.hp < u.max_hp:
					out[key] = [Words.of("1초 +2"), true]
			"wind":
				out[key] = [Words.of("걸음 +40%"), true]
			"worldtree":
				out[key] = [Words.of("되살아남"), true]
	else:
		match l.kind:
			"swamp":
				out[key] = [Words.of("느려짐"), false]
			"lava":
				out[key] = [Words.of("1초 -2"), false]
			"desert":
				if u.c.ranged:
					out[key] = [Words.of("사거리 -35%"), false]
			"canyon":
				out[key] = [Words.of("하나씩만"), false]
			"thorn":
				out[key] = [Words.of("때리면 아픔"), false]
			"dragon":
				out[key] = [Words.of("불길 조심"), false]


## What one blow of a unit really does and how often it comes; the number on the card is an average. might: 1 at level 1
static func blow_line(c: CardDef, might: float) -> String:
	var blows: Array[String] = []
	var ticks := 0
	for a in c.attacks:
		ticks += a.length + a.fall
		blows.append(_blow(a, might))
	if blows.all(func(b: String) -> bool: return b == "0"): # it throws itself at them, once
		return Words.of("한 번에 피해 %s") % _short(c.show * might / 10)
	if blows.all(func(b: String) -> bool: return b == blows[0]):
		return Words.of("한 번에 피해 %s · %s초마다") % [blows[0], _short(ticks / float(Rules.TPS) / blows.size())]
	return Words.of("차례로 피해 %s · 한 바퀴 %s초") % [", ".join(blows), _short(ticks / float(Rules.TPS))]


## "8", "6+9" for two hits, "1×12" for many of the same
static func _blow(a: AttackDef, might: float) -> String:
	var hits := a.hits.map(func(h: AttackDef.Hit) -> String: return _short(h.damage * might / 10))
	if hits.size() > 2 and hits.count(hits[0]) == hits.size():
		return "%s×%d" % [hits[0], hits.size()]
	return "+".join(hits) if hits else "0"


static func _short(x: float) -> String:
	return String.num(x, 1).trim_suffix(".0")
