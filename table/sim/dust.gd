class_name Dust
extends RefCounted
## Spare cards are ground to dust, and much dust brings one card by chance, with the odds of the packs. Numbers: data/dust.json

const FILE := "res://data/dust.json"

var price: int
var _gives: Array
var _packs: Packs


func _init(packs: Packs) -> void:
	_packs = packs
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	price = int(d["price"])
	_gives = d["gives"]


## What one of these cards brings
func gives(card: String) -> int:
	return int(_gives[_packs.grade(card)])


## So many can be ground: the last one always stays
static func spare(me: Profile, card: String) -> int:
	return maxi(0, me.count(card) - 1)


## Gives back how much dust it brought
func grind(me: Profile, card: String, n: int) -> int:
	if n < 1 or n > spare(me, card):
		return 0
	me.cards[card] = me.count(card) - n
	me.dust += n * gives(card)
	me.keep()
	return n * gives(card)


## One card by chance, "" when there is not dust enough
func draw(me: Profile, dice: RandomNumberGenerator) -> String:
	if me.dust < price:
		return ""
	me.dust -= price
	var card := _packs.one(dice)
	me.gain([card])
	me.keep()
	return card
