class_name Ranks
extends RefCounted
## What the levels of the account bring: things to gather and to wear, nothing that makes stronger in a match.
## Which there are: data/ranks.json

const FILE := "res://data/ranks.json"
const WORN: Array[String] = ["back", "rim", "title"] ## also the names of what the Profile wears

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))


## The last level with a prize of its own
static func last() -> int:
	return data["list"].size() + 1


static func prize(level: int) -> Dictionary:
	return data["list"].get(str(level), data["beyond"] if level > last() else {})


## In the trial version every prize can be looked at
static func reached(me: Profile, level: int) -> bool:
	return me.level >= level or me.has_all() and level <= last()


static func taken(me: Profile, level: int) -> bool:
	return str(level) in me.prizes


static func ready(me: Profile, level: int) -> bool:
	return level > 1 and reached(me, level) and not taken(me, level)


static func any_ready(me: Profile) -> bool:
	return range(2, maxi(me.level, last() if me.has_all() else 1) + 1).any(func(n: int) -> bool: return ready(me, n))


## Everything but the packs, which the caller opens. What can be worn is put on at once. Empty when there is nothing to take
static func take(me: Profile, level: int) -> Dictionary:
	if not ready(me, level):
		return {}
	var p := prize(level)
	me.prizes.append(str(level))
	for what in WORN:
		if p.has(what):
			me.set(what, p[what])
	me.receive(p)
	return p


## The level that brings it; 1 for what everybody has
static func level_for(what: String, key: String) -> int:
	for level: String in data["list"]:
		if key and data["list"][level].get(what) == key:
			return int(level)
	return 1


static func has(me: Profile, what: String, key: String) -> bool:
	var level := level_for(what, key)
	return level == 1 or taken(me, level)


static func wear(me: Profile, what: String, key: String) -> void:
	if has(me, what, key):
		me.set(what, key)
		me.keep()


static func name_of(what: String, key: String) -> String:
	return data[what].get(key, "")


## The levels that bring one more own deck
static func slot_levels() -> Array:
	return data["list"].keys().filter(func(level: String) -> bool: return data["list"][level].has("slot")).map(func(level: String) -> int: return int(level))


static func slots(me: Profile) -> int:
	return 1 + slot_levels().filter(func(level: int) -> bool: return taken(me, level)).size()


static func lines(p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for q: Array in [["gold", "금화 %s"], ["gems", "보석 %s"], ["dust", "페어리 가루 %s"]]:
		if p.has(q[0]):
			out.append(Words.of(q[1]) % Profile.number(int(p[q[0]])))
	if p.has("pack"):
		out.append(Words.of("랜덤팩 %d개") % int(p["pack"]))
	if p.has("slot"):
		out.append(Words.of("내 덱 칸 +%d") % int(p["slot"]))
	for q: Array in [["title", "칭호 %s"], ["rim", "%s 테두리"], ["back", "%s 카드 뒷면"]]:
		if p.has(q[0]):
			out.append(Words.of(q[1]) % Words.of(name_of(q[0], p[q[0]])))
	return out
