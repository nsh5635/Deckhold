class_name Trial
extends RefCounted
## The one switch of the trial version: gold and gems without end, and every card and castle is there. What a person really
## has gathered stays untouched below it. data/trial.json must say false before the game goes to a shop.

const FILE := "res://data/trial.json"

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
static var on: bool = data["on"]


## Dust and copies of a few cards, once, so that raising and grinding can be tried at once
static func give(me: Profile) -> void:
	if not me.has_all() or me.tried: # nothing for who plays like a new player
		return
	me.tried = true
	me.dust += int(data["dust"])
	for id: String in data["copies"]:
		me.cards[id] = me.count(id) + int(data["copies"][id])
	me.keep()
