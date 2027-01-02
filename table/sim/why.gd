class_name Why
extends RefCounted
## Watches how team 0 plays, and after a lost match names the one thing that would have helped most.

const FULL := 9.5 ## mana that is as good as full
const LONG := 20 ## seconds with full mana that are too many
const BARE := 8 ## seconds in which foes stood before the castle and nobody of ours did
var full := 0 ## ticks
var bare := 0
var _owned := false


func look(g: MatchSim) -> void:
	_owned = _owned or g.count(0) > 0
	full += int(g.mana[0] >= FULL)
	var home := g.rules.home(0)
	var near := func(u: Body) -> bool: return u.hp > 0 and (u.at == home or u.target == g.decks[0])
	if g.units.any(func(u: Body) -> bool: return u.team == 1 and near.call(u)) and not g.units.any(func(u: Body) -> bool: return u.team == 0 and u.hp > 0 and u.at == home):
		bare += 1


## What would have helped, the most important first, two at most: [words for Words.of, the number in them or -1]
func tell(g: MatchSim) -> Array:
	var out := []
	if not _owned:
		out.append(["땅 카드를 먼저 놓아야 유닛이 건너갈 수 있어요", -1])
	if bare >= BARE * 20:
		out.append(["성 앞을 지키는 유닛이 없었어요. 적이 오면 바로 막아 보세요", -1])
	if full >= LONG * 20:
		out.append(["마나가 가득 찬 채 %d초를 보냈어요. 카드를 더 자주 내 보세요", full / 20])
	if _owned and g.count(0) < g.count(1):
		out.append(["적이 땅을 더 많이 차지했어요. 적의 땅으로 유닛을 보내 보세요", -1])
	out.append(["상대 성을 덜 공격했어요. 가운데 땅을 차지하고 밀어붙여 보세요", -1])
	return out.slice(0, 2)
