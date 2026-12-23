extends RefCounted
## Rotating deck of one player: every card of the deck is in hand and keeps
## its place. A played card rests for TICKS_PER_MANA ticks per mana of its
## cost before it can be played again. Pure data, deterministic, no Node.
## Replaces DeckCycle (hand of 4 + next) in the 3D battle.

const TICKS_PER_MANA := 60 # 3 s; the only place to tune it (the first game used 1.2 s)
const MILLI := 1000

var hand: Array[String] = []
var plays: int = 0 # bumps on every play (views watch it to animate)
var last_slot: int = -1
var _ready_at: Array[int] = [] # tick from which the slot can be played
var _rest: Array[int] = [] # length of the last rest, for the display


func _init(deck: Array) -> void:
	assert(not deck.is_empty(), "deck must not be empty")
	hand.assign(deck)
	_ready_at.resize(hand.size())
	_rest.resize(hand.size())


func card_in(slot: int) -> String:
	return hand[slot] if slot >= 0 and slot < hand.size() else ""


## Ticks until the slot can be played again (0 = now).
func rest_left(slot: int, tick: int) -> int:
	return maxi(0, _ready_at[slot] - tick)


## 1.0 right after the play, 0.0 when ready.
func rest_part(slot: int, tick: int) -> float:
	return float(rest_left(slot, tick)) / maxi(1, _rest[slot])


## First playable slot holding `card`, or -1.
func ready_slot(card: String, tick: int) -> int:
	for i in hand.size():
		if hand[i] == card and rest_left(i, tick) == 0:
			return i
	return -1


## Plays a slot at `tick`. `cost` is milli-mana. Returns the card, or "" when
## the slot is bad or still resting.
func play(slot: int, tick: int, cost: int) -> String:
	if slot < 0 or slot >= hand.size() or rest_left(slot, tick) > 0:
		return ""
	_rest[slot] = cost * TICKS_PER_MANA / MILLI
	_ready_at[slot] = tick + _rest[slot]
	plays += 1
	last_slot = slot
	return hand[slot]
