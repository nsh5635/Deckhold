extends RefCounted
## game/match: DeckCycle (hand of 4, next card) and DeckRing (all 8 turn, rest).

const DeckCycle = preload("res://game/match/deck_cycle.gd")
const DeckRing = preload("res://game/match/deck_ring.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")
const DECK := ["a", "b", "c", "d", "e", "f", "g", "h"]

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("deck cycle: hand, next, play order", _test_cycle)
	run_one.call("deck ring: all cards in hand, rest after a play", _test_ring)
	run_one.call("deck ring: opponent follows the same rest", _test_opponent)


func _test_ring() -> void:
	var d = DeckRing.new(DECK)
	h.check(Array(d.hand) == DECK, "all 8 cards in hand")
	h.check(d.play(2, 100, 3000) == "c", "slot 2 holds c")
	h.check(Array(d.hand) == DECK, "a played card keeps its place")
	h.check(d.rest_left(2, 100) == 180 and d.rest_part(2, 100) == 1.0, "3 mana rests 180 ticks (9 s)")
	h.check(d.rest_part(2, 190) == 0.5, "half way")
	h.check(d.play(2, 279, 3000) == "" and d.plays == 1, "resting card cannot be played")
	h.check(d.rest_left(1, 100) == 0 and d.play(1, 100, 2000) == "b", "other cards are free")
	h.check(d.rest_left(1, 219) == 1 and d.rest_left(1, 220) == 0, "2 mana rests 120 ticks")
	h.check(d.play(2, 280, 3000) == "c" and d.plays == 3 and d.last_slot == 2, "ready again after the rest")
	h.check(d.play(8, 0, 1000) == "" and d.play(-1, 0, 1000) == "" and d.plays == 3, "bad slots are ignored")
	h.check(d.ready_slot("c", 281) == -1 and d.ready_slot("a", 281) == 0, "ready_slot")


class FakeSim:
	var config := {"cards": {"a": {"cost": 2000}}}
	var mana := 9000
	var queued: Array[int] = []
	func mana_of(_team: int) -> int: return mana
	func queue_command(cmd: Dictionary) -> void: queued.append(cmd.tick)


func _test_opponent() -> void:
	var sim := FakeSim.new()
	var foe = DemoOpponent.new(sim, 20, DemoOpponent.PATTERN, ["a"], DeckRing.new(["a"]))
	for t in 300:
		foe.before_step(t)
	h.check(sim.queued == [40, 160, 280], "one card, 120-tick rest, tried every 20: %s" % [sim.queued])
	sim.queued.clear()
	sim.mana = 0
	for t in range(400, 460):
		foe.before_step(t)
	h.check(sim.queued == [400, 420, 440], "refused commands start no rest: %s" % [sim.queued])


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
