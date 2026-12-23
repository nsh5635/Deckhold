extends RefCounted
## game/match/map_pool.gd: every map is fair in shape, legal and playable.

const MapPool = preload("res://game/match/map_pool.gd")
const Sim = preload("res://game/sim/sim.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const DemoOpponent = preload("res://game/view/demo/demo_opponent.gd")

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	for id in MapPool.IDS:
		run_one.call("map %s: layout" % id, _test_layout.bind(id))
		run_one.call("map %s: a match ends" % id, _test_match.bind(id))


func _sim(id: String):
	return Sim.new(DemoUnits.config(MapPool.overrides(id)), DemoUnits.SEED)


func _test_layout(id: String) -> void:
	h.check(MapPool.NAMES.has(id), "has a name")
	var arena = _sim(id).arena
	var size := Vector2i(arena.width(), arena.height())
	var turn: bool = MapPool.PLANS.get(id, {}).get("turn", false)
	var slots: Array = arena.tower_slots()
	var bounds := Rect2i(Vector2i.ZERO, size)
	for i in slots.size():
		var s: Dictionary = slots[i]
		var r: Rect2i = s["rect"]
		h.check(bounds.encloses(r) and not r.intersects(arena.river_rect()), "tower on the field")
		h.check((r.position.y > arena.river_bottom) == (s["team"] == 0), "tower on its own half")
		for j in i:
			h.check(not r.grow(128).intersects(slots[j]["rect"]), "room to walk between towers")
		var twin := Rect2i(size.x - r.end.x if turn else r.position.x, size.y - r.end.y, r.size.x, r.size.y)
		var found := false
		for o in slots:
			found = found or (o["rect"] == twin and o["team"] != s["team"] and o["kind"] == s["kind"])
		h.check(found, "both teams have the same layout")
	for team in 2:
		for lane in arena.bridge_count():
			h.check(slots.filter(func(s): return s["team"] == team and s["lane"] == lane).size() == 1, "a tower per bridge")
		h.check(slots.filter(func(s): return s["team"] == team and s["kind"] == "keep").size() == 1, "one keep")
	for i in arena.bridge_count() if turn else 0: # a mirrored half shares its bridges anyway
		var a: Rect2i = arena.bridge_rect(i)
		var b: Rect2i = arena.bridge_rect(arena.bridge_count() - 1 - i)
		h.check(a.position.x == size.x - b.end.x, "bridges mirrored")
	var uneven := 0
	for y in arena.rows:
		for x in arena.cols:
			uneven += int(arena.is_deploy_tile(0, x, y) != arena.is_deploy_tile(1,
					arena.cols - 1 - x if turn else x, arena.rows - 1 - y))
	h.check(uneven == 0, "both teams may use the same tiles")
	for t in MapPool.free_tiles(arena, 1, DemoOpponent.PATTERN):
		h.check(arena.is_deploy_tile(1, t.x, t.y), "opponent tile is free")
	if id == "classic":
		h.check(MapPool.overrides(id).is_empty() and MapPool.free_tiles(arena, 1, DemoOpponent.PATTERN) == DemoOpponent.PATTERN,
				"classic is unchanged")


func _test_match(id: String) -> void:
	var sim = _sim(id)
	var foe = DemoOpponent.new(sim, DemoOpponent.PERIOD, MapPool.free_tiles(sim.arena, 1, DemoOpponent.PATTERN))
	var limit: int = sim.config["match_ticks"] + sim.config["overtime_ticks"]
	while sim.winner() == -1 and sim.tick <= limit:
		foe.before_step(sim.tick)
		sim.step()
	h.check(sim.winner() == 1, "attacking alone wins")
