extends RefCounted
## DeckCycle (game/match): hand of 4, next card, 8-card cycle.

const DeckCycle = preload("res://game/match/deck_cycle.gd")
const DECK := ["a", "b", "c", "d", "e", "f", "g", "h"]

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("deck cycle: hand, next, play order", _test_cycle)


func _test_cycle() -> void:
	var d = DeckCycle.new(DECK)
	h.check(Array(d.hand) == ["a", "b", "c", "d"], "start hand %s" % [d.hand])
	h.check(d.next_card() == "e", "next should be e")
	h.check(d.play(1) == "b", "slot 1 holds b")
	h.check(Array(d.hand) == ["a", "e", "c", "d"], "e fills slot 1: %s" % [d.hand])
	h.check(d.next_card() == "f" and d.waiting.back() == "b", "b goes to the back: %s" % [d.waiting])
	h.check(d.plays == 1 and d.last_slot == 1, "play counter/slot")
	h.check(d.play(4) == "" and d.play(-1) == "" and d.plays == 1, "bad slots are ignored")
	# Always playing slot 0 walks the whole deck in order.
	var d2 = DeckCycle.new(DECK)
	var seen: Array = []
	for i in 16:
		seen.append(d2.play(0))
	h.check(seen.slice(0, 5) == ["a", "e", "f", "g", "h"], "slot-0 order %s" % [seen.slice(0, 5)])
	var sorted: Array = Array(d2.all_cards())
	sorted.sort()
	h.check(sorted == DECK, "cards lost or duplicated: %s" % [sorted])
	h.check(d2.all_cards().size() == 8 and d2.hand.size() == 4, "sizes changed")
