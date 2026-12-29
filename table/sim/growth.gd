class_name Growth
extends RefCounted
## How a card grows: doubles and gold raise its level, and every second level gives it a star. Numbers: data/growth.json

const FILE := "res://data/growth.json"

var most: int
var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
var _packs: Packs


func _init(packs: Packs) -> void:
	_packs = packs
	most = int(_data["most"])


func stars(level: int) -> int:
	return level / int(_data["per_star"])


## Doubles for the next level; the last level asks for none
func copies(card: String, level: int) -> int:
	return int(_data["copies"][_packs.grade(card)][level - 1]) if level < most else 0


func gold(level: int) -> int:
	return int(_data["gold"][level - 1]) if level < most else 0


func can(me: Profile, card: String) -> bool:
	return enough(me, card) and me.purse("gold") >= gold(me.level_of(card))


## Whether there are doubles enough, whatever the gold
func enough(me: Profile, card: String) -> bool:
	var level := me.level_of(card)
	return level < most and me.count(card) - 1 >= copies(card, level)


func raise(me: Profile, card: String) -> bool:
	if not can(me, card):
		return false
	var level := me.level_of(card)
	me.pay("gold", gold(level))
	me.cards[card] = me.count(card) - copies(card, level)
	me.levels[card] = level + 1
	me.keep()
	return true
