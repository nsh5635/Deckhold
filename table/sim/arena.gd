class_name Arena
extends RefCounted
## The practice arena: five stages that one climbs after the lessons, each with another kind of opponent. The first victory
## on a stage brings packs of cards, gold, gems, a level of the account and a badge. Numbers: data/arena.json

const FILE := "res://data/arena.json"
const WAYS: Array[String] = ["attack", "bow", "magic", "fly"] ## what a unit fights with

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
static var stages: Array = data["stages"]


## How a unit fights; "" for what is no unit
static func way(c: CardDef) -> String:
	if not c.is_unit():
		return ""
	return "magic" if c.id in data["magic"] else "fly" if c.fly else "bow" if c.ranged else "attack"


## Whether the stage, from 0, can be entered: the one before it is won
static func reached(me: Profile, stage: int) -> bool:
	return me.arena >= stage


static func won(me: Profile, stage: int) -> bool:
	return me.arena > stage


## Whether the arena is behind this person: from then on its button in the lobby leads to the ordinary match
static func done(me: Profile) -> bool:
	return me.arena >= int(data["opens"])


## Whether the ordinary match is open
static func opened(me: Profile) -> bool:
	return done(me) or me.has_all()


## The people whose deck is lent there; where nobody is set, the one that was chosen
static func people(stage: int, chosen: String) -> String:
	return stages[stage]["people"] if stages[stage]["people"] else chosen


## The ready deck of a people with its dragon and a hero to taste, in the order of the hand
static func lent(rules: Rules, tribe: String) -> Array[String]:
	var change: Dictionary = data["lends"][tribe]
	return rules.with_lands((rules.ready[tribe]["cards"] as Array).map(func(id: String) -> String: return change.get(id, id)), rules.ready[tribe]["lands"])


## Against whom this people fights there
static func against(stage: int, tribe: String) -> String:
	var all: Array = data["lends"].keys()
	return stages[stage]["foe"] if stages[stage]["foe"] else all[(all.find(tribe) + 1) % all.size()]


## Who waits there. Whoever has lost there before meets a weaker one
static func foe(me: Profile, stage: int, foes: Foes, rules: Rules, tribe: String, dice: RandomNumberGenerator) -> Foe:
	var s: Dictionary = stages[stage]
	var losses := me.arena_lost if stage == me.arena else 0
	var him := against(stage, tribe)
	var f := foes.guard(lent(rules, tribe), {}, clampf(float(s["strong"]) - losses * float(data["mercy"]), 0, 1), s["map"], s["way"], float(data["pure"]), int(s["most"]),
		int(foes.data["legends_from"]) if s.get("dragon", false) else me.level, dice, him)
	f.close = {} if s.get("hard", false) else data["close"].merged({"until": s["until"]}) # the last one is a real fight
	var dragon := "dragon_" + him
	if s.get("dragon", false) and dragon not in f.deck:
		f.deck[range(f.deck.size()).filter(func(i: int) -> bool: return rules.cards[f.deck[i]].is_unit())[-1]] = dragon
	return f


## A match there is over. Gives back what it brought as Profile.settle does, and the packs that can be opened, see Packs.deal
static func settle(me: Profile, stage: int, winner: int, packs: Packs) -> Dictionary:
	var got: Dictionary[String, int] = {"gold": 0, "gems": 0, "dust": 0, "exp": 0, "trophies": 0, "levels": 0}
	var gifts := []
	me.tally(winner)
	if winner == 0 and stage == me.arena:
		var s: Dictionary = stages[stage]
		got["gold"] = int(s["gold"])
		got["dust"] = int(s["dust"])
		got["levels"] = 1
		me.level += 1
		me.arena = stage + 1
		me.arena_lost = 0
		me.badge = str(stage + 1)
		me.receive(got)
		gifts = packs.hand_out(me, s["packs"])
	else:
		if winner == 1 and stage == me.arena:
			me.arena_lost += 1
		got["exp"] = int(data["again" if winner == 0 else "lost"]["exp"])
		got["levels"] = me.receive({"exp": got["exp"]})
	return {"got": got, "packs": gifts}


## The badges that this person may wear, "1" to "5"
static func badges(me: Profile) -> Array:
	return range(1, me.arena + 1).map(func(n: int) -> String: return str(n))


static func stage_of(badge: String) -> Dictionary:
	return stages[clampi(int(badge) - 1, 0, stages.size() - 1)]


## An opponent who was looked for has climbed the arena too
static func badge_of(level: int, dice: RandomNumberGenerator) -> String:
	return str(clampi(int(data["opens"]) + dice.randi_range(0, 1) + int(level > 8), 1, stages.size()))
