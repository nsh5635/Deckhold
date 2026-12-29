class_name Fresh
extends RefCounted
## Effects on trial, from data/fresh.json: they are in the game but asleep until they have been approved.

static var _all: Dictionary = {}


static func on(what: String) -> bool:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh.json"))
	return _all[what]


static func turn(what: String, to: bool) -> void:
	on(what)
	_all[what] = to
