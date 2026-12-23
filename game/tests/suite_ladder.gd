extends RefCounted
## game/match/ladder.gd and arena_opponent.gd.

const Ladder = preload("res://game/match/ladder.gd")
const ArenaOpponent = preload("res://game/match/arena_opponent.gd")
const MapPool = preload("res://game/match/map_pool.gd")
const Sim = preload("res://game/sim/sim.gd")
const CardDefLoader = preload("res://game/data/cards/card_def_loader.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")

const FILE := "user://ladder_test.cfg"

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("ladder: up on a win, stay otherwise", _test_steps)
	run_one.call("ladder: save file", _test_file)
	run_one.call("ladder: the top opponent uses all its cards", _test_all_cards)
	for arena in range(1, Ladder.top() + 1):
		run_one.call("ladder: opponent of arena %d" % arena, _test_opponent.bind(arena))


func _config(map: String) -> Dictionary:
	var o: Dictionary = MapPool.overrides(map)
	o["cards"] = CardDefLoader.load_all(SimConfig.TILE, Layout.TILE_PX)
	return DemoUnits.config(o)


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
		var sim = Sim.new(_config(skill["map"]), DemoUnits.SEED)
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


## The top opponent, against a player of the same kind, uses every card it has
## and nothing is refused.
func _test_all_cards() -> void:
	var skill := Ladder.info(Ladder.top())
	var played := {}
	for seed_value in 4:
		var sim = Sim.new(_config("classic"), DemoUnits.SEED)
		var foe = ArenaOpponent.new(sim, skill, seed_value)
		var me = ArenaOpponent.new(sim, skill, 50 + seed_value, 0)
		while sim.winner() == -1:
			me.before_step(sim.tick)
			foe.before_step(sim.tick)
			sim.step()
			for ev in sim.last_events:
				h.check(not "reject" in ev["type"], "refused %s" % [ev])
				if ev.get("team", -1) == 1 and ev.has("card_id"):
					played[ev["card_id"]] = true
	for card in skill["deck"]:
		h.check(played.has(card), "never plays %s" % card)
