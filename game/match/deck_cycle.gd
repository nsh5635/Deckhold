extends RefCounted
## Card cycling for one player: the first HAND_SIZE cards of the deck are the
## hand, the rest wait in order; waiting[0] is the "next" card. Playing a
## hand slot sends that card to the back of the waiting line and the next
## card takes the freed slot. Pure data, deterministic, no Node.

const HAND_SIZE := 4

var hand: Array[String] = []
var waiting: Array[String] = []
var plays: int = 0 # bumps on every play (views watch it to animate)
var last_slot: int = -1 # slot refilled by the last play


func _init(deck: Array) -> void:
	assert(deck.size() > HAND_SIZE, "deck must be larger than the hand")
	for i in deck.size():
		if i < HAND_SIZE:
			hand.append(deck[i])
		else:
			waiting.append(deck[i])


func card_in(slot: int) -> String:
	return hand[slot] if slot >= 0 and slot < hand.size() else ""


func next_card() -> String:
	return waiting[0]


## Plays hand slot `slot`. Returns the card played, or "" for a bad slot.
func play(slot: int) -> String:
	if slot < 0 or slot >= hand.size():
		return ""
	var played: String = hand[slot]
	hand[slot] = waiting.pop_front()
	waiting.push_back(played)
	plays += 1
	last_slot = slot
	return played


## Every card in cycle order: hand slots, then the waiting line.
func all_cards() -> Array[String]:
	var out: Array[String] = hand.duplicate()
	out.append_array(waiting)
	return out
