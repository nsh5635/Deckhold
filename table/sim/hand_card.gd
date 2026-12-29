class_name HandCard
extends RefCounted
## A card of the hand: usable from tick `ready` on, after a rest of `rest` ticks.

var card: String
var ready: int
var rest: int = 1
var spent: bool ## a legend that has come: not again in this match
var gift: int ## drawn from the middle land: this much mana cheaper, once


func _init(id: String) -> void:
	card = id
