class_name Castles
extends RefCounted
## The castles: which there are, and how they grow with doubles and gold. Numbers: data/castles.json

const FILE := "res://data/castles.json"

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))


static func keys() -> Array:
	return data["list"].keys()


static func name_of(key: String) -> String:
	return data["list"][key]["name"]


static func most() -> int:
	return int(data["most"])


## How many times stronger than at the first level
static func strong(level: int) -> float:
	return 1 + float(data["gain"]) * (level - 1)


## One more of it: the first one, or a double
static func gain(me: Profile, key: String) -> void:
	me.castles[key] = int(me.castles.get(key, 0)) + 1


static func copies(level: int) -> int:
	return int(data["copies"][level - 1]) if level < most() else 0


static func gold(level: int) -> int:
	return int(data["gold"][level - 1]) if level < most() else 0


static func can_raise(me: Profile, key: String) -> bool:
	var level := me.castle_level(key)
	return me.has_castle(key) and level < most() and me.castles.get(key, 0) - 1 >= copies(level) and me.purse("gold") >= gold(level)


static func raise(me: Profile, key: String) -> bool:
	if not can_raise(me, key):
		return false
	var level := me.castle_level(key)
	me.pay("gold", gold(level))
	me.castles[key] -= copies(level)
	me.castle_levels[key] = level + 1
	me.keep()
	return true
