class_name Lean
extends RefCounted
## What a deck leans to: how many of its units fight in each way, and whether a people's bond is on

const NAMES := {"attack": ["swords", "공격"], "bow": ["bow", "활"], "magic": ["magic", "마법"], "fly": ["fast", "공중"]}


static func count(cards: Array, rules: Rules) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for way: String in Arena.WAYS:
		out[way] = cards.filter(func(id: String) -> bool: return Arena.way(rules.cards[id]) == way).size()
	return out


## Whether two kinds of one people are among them, so that their bond can be on
static func bonded(cards: Array, rules: Rules) -> bool:
	return rules.tribes.keys().any(func(tribe: String) -> bool:
		return cards.filter(func(id: String) -> bool: return rules.cards[id].is_unit() and rules.cards[id].tribe == tribe).size() >= int(rules.bonds["need"][0]))


## In one line; the ways with most units are bright
static func paint(on: CanvasItem, r: Rect2, cards: Array, rules: Rules) -> void:
	var all := count(cards, rules)
	var most: int = all.values().max()
	var bond := bonded(cards, rules)
	var last := "시너지 켜짐" if bond else "시너지 꺼짐"
	var part := r.size.x * 0.185
	var y := r.get_center().y
	var x := r.position.x
	for way: String in all:
		var ink: Color = Style.CREAM if all[way] == most and most else Style.SOFT
		var text := "%s %d" % [Words.of(NAMES[way][1]), all[way]]
		Style.icon(on, NAMES[way][0], Vector2(x + 9, y), 17, Goth.PALE if all[way] == most and most else Color("8d8674"))
		Style.write(on, text, Vector2(x + 21, y), Style.fit(text, 14, part - 25), ink, 0)
		x += part
	Style.write(on, last, Vector2(r.end.x, y), Style.fit(last, 14, r.end.x - x - 4), Style.MINT if bond else Style.CORAL, 1)
