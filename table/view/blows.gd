class_name Blows
extends RefCounted
## How blows feel, from data/blows.json: what each weapon sounds like, how far one is thrown, how bright he lights up.

enum {SMALL, PLAIN, HEAVY}
const FILE := "res://data/blows.json"
static var _all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))


## Which kind of weapon this unit has
static func weapon(card: String) -> String:
	return (_all["of"] as Dictionary).get(card, "blade")


static func kind(name_: String) -> Dictionary:
	return _all["kinds"][name_]


static func feel(what: String) -> float:
	return _all["feel"][what]


## The same for a small, a plain and a heavy blow
static func by_weight(what: String, weight: int) -> float:
	return _all["feel"][what][weight]


## share: how much of all his health a blow took
static func weight(share: float) -> int:
	return HEAVY if share > feel("heavy") else SMALL if share < feel("small") else PLAIN
