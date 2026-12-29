class_name Tally
extends RefCounted
## Tells Google Analytics what happens in the game, on Android only (tools/android/google); elsewhere nothing is sent.
## Never a name, a mail address or anything that says who the person is. What is told: README "애널리틱스".

const PLUGIN := "DeckholdGoogle"

static var heard: Callable ## in a test: gets (event, facts) instead of Google


## event: small letters and _, at most 40; facts: numbers or short words
static func note(event: String, facts: Dictionary = {}) -> void:
	if Trial.on:
		facts["trial"] = 1 # so that endless gold does not spoil the numbers
	if heard.is_valid():
		heard.call(event, facts)
	elif Engine.has_singleton(PLUGIN):
		Engine.get_singleton(PLUGIN).call("count", event, facts)


## After every match that counts
static func match_end(g: MatchSim, stage: int, deck: String, level: int) -> void:
	note("match_end", {"result": ["win", "loss", "draw"][g.winner], "how": g.why, "stage": stage, "deck": deck, "seconds": g.tick / Rules.TPS, "lands": g.count(0), "level": level})
