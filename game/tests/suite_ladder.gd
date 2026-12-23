extends RefCounted
## game/match/ladder.gd and arena_opponent.gd.

const Ladder = preload("res://game/match/ladder.gd")
const ArenaOpponent = preload("res://game/match/arena_opponent.gd")
const MapPool = preload("res://game/match/map_pool.gd")
const Sim = preload("res://game/sim/sim.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")

const FILE := "user://ladder_test.cfg"

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("ladder: up on a win, stay otherwise", _test_steps)
	run_one.call("ladder: save file", _test_file)
	for arena in range(1, Ladder.top() + 1):
		run_one.call("ladder: opponent of arena %d" % arena, _test_opponent.bind(arena))


func _test_steps() -> void:
	h.check(Ladder.after(1, true) == 2 and Ladder.after(3, false) == 3, "one up or stay")
	h.check(Ladder.after(Ladder.top(), true) == Ladder.top(), "stays at the top")
	var maps := []
	for a in Ladder.ARENAS:
		maps.append(a["map"])
	for id in MapPool.IDS:
		h.check(maps.count(id) == 1, "every map has one arena")
	for i in range(1, Ladder.top()):
		h.check(Ladder.ARENAS[i]["pause"] < Ladder.ARENAS[i - 1]["pause"], "opponents get quicker")


func _test_file() -> void:
	DirAccess.remove_absolute(FILE)
	h.check(Ladder.load_arena(FILE) == 1, "starts at arena 1")
	Ladder.save_arena(4, FILE)
	h.check(Ladder.load_arena(FILE) == 4, "remembers")
	Ladder.save_arena(99, FILE)
	h.check(Ladder.load_arena(FILE) == Ladder.top(), "bad number is limited")
	DirAccess.remove_absolute(FILE)


func _test_opponent(arena: int) -> void:
	var hashes := []
	for again in 2:
		var skill := Ladder.info(arena)
		var sim = Sim.new(DemoUnits.config(MapPool.overrides(skill["map"])), DemoUnits.SEED)
		var foe = ArenaOpponent.new(sim, skill, 5)
		var refused := 0
		var spawned := 0
		while sim.winner() == -1 and sim.tick < 5000:
			foe.before_step(sim.tick)
			sim.step()
			for ev in sim.last_events:
				refused += int("reject" in ev["type"])
				spawned += int("spawn" in ev["type"] or "deploy" in ev["type"])
		h.check(sim.winner() == 1, "beats a player who does nothing")
		h.check(refused == 0 and spawned > 0, "plays by the rules")
		hashes.append(sim.state_hash())
	h.check(hashes[0] == hashes[1], "same seed, same match")
