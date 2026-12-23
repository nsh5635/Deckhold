extends RefCounted
## A fallen side tower opens part of its half to the units of the other team
## (arena.opened_by, commands.open_lane), on every map and for both teams.

const MapPool = preload("res://game/match/map_pool.gd")
const Sim = preload("res://game/sim/sim.gd")
const CardDefLoader = preload("res://game/data/cards/card_def_loader.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")

var h
var cards: Dictionary


func run(p_h, run_one: Callable) -> void:
	h = p_h
	cards = CardDefLoader.load_all(256, 24)
	for id in MapPool.IDS:
		run_one.call("open ground: %s" % id, _test_map.bind(id))


func _sim(id: String):
	var o: Dictionary = MapPool.overrides(id)
	o["cards"] = cards
	return Sim.new(DemoUnits.config(o), 7)


## Tiles of the enemy half where `team` may put a unit now.
func _enemy_tiles(sim, team: int, card := "swordsman") -> Array:
	var out := []
	for y in range(0, 14) if team == 0 else range(14, 28):
		for x in sim.arena.cols:
			if sim.play_problem(team, card, x, y) == "":
				out.append(Vector2i(x, y))
	return out


func _fall(sim, team: int, lane: int) -> void:
	for t in sim.towers():
		if t.team == team and t.tower_kind == "side" and t.lane == lane:
			t.hp = 0
	sim.step()


func _test_map(id: String) -> void:
	var turn: bool = MapPool.PLANS.get(id, {}).get("turn", false)
	var lanes: int = _sim(id).arena.bridge_count()
	var by_team := [{}, {}]
	for team in 2:
		var all := []
		for lane in lanes:
			var sim = _sim(id)
			h.check(_enemy_tiles(sim, team).is_empty(), "closed while the towers stand")
			_fall(sim, 1 - team, lane)
			var open := _enemy_tiles(sim, team)
			by_team[team][lane] = open
			h.check(open.size() >= 20, "lane %d opens %d tiles" % [lane, open.size()])
			h.check(_enemy_tiles(sim, 1 - team).is_empty(), "nothing for the team that lost the tower")
			h.check(_enemy_tiles(sim, team, "watch_post").is_empty(), "no buildings there")
			for t in open:
				var c: Vector2i = sim.arena.tile_center(t.x, t.y)
				var from_river: int = 12 - t.y if team == 0 else t.y - 15
				h.check(from_river >= 0 and from_river < sim.arena.OPEN_ROWS, "near the river %s" % t)
				h.check(not t in all, "a tile belongs to one tower")
				all.append(t)
				for tower in sim.towers():
					var r: Rect2i = sim.arena.tower_slot(tower.id - 1)["rect"]
					h.check(not r.has_point(c), "not on a standing tower")
			_test_attack(id, team, lane, open)
		var sim = _sim(id)
		for lane in lanes:
			_fall(sim, 1 - team, lane)
		h.check(_enemy_tiles(sim, team).size() == all.size(), "all fallen: the sum of the parts")
		print("  %s team %d: %s tiles" % [id, team, by_team[team].values().map(func(a): return a.size())])
	for lane in lanes: # the same ground for both teams
		var twin: Array = by_team[1][lanes - 1 - lane if turn else lane].map(func(t):
			return Vector2i(17 - t.x if turn else t.x, 27 - t.y))
		var same: bool = twin.size() == by_team[0][lane].size()
		for t in twin:
			same = same and t in by_team[0][lane]
		h.check(same, "lane %d is mirrored" % lane)


## Units put on the corners of the open ground reach and hit the keep.
func _test_attack(id: String, team: int, lane: int, open: Array) -> void:
	for card in ["swordsman", "bone_ogre", "goblin_knifer"]:
		for t in [open[0], open[-1]]:
			var sim = _sim(id)
			for tower in sim.towers():
				tower.def = tower.def.duplicate()
				tower.def["damage"] = 0
			_fall(sim, 1 - team, lane)
			sim.mana.mana[team] = 10000 # the match starts with too little for the ogre
			sim.queue_command({"tick": sim.tick, "team": team, "card_id": card, "tile_x": t.x, "tile_y": t.y})
			var hit := false
			while not hit and sim.tick < 900:
				sim.step()
				for ev in sim.last_events:
					h.check(not "reject" in ev["type"], "%s from %s accepted: %s" % [card, t, ev])
					hit = hit or (ev["type"] == "hit" and sim.by_id.has(ev["target"]) \
							and sim.by_id[ev["target"]].kind == sim.Entity.Kind.TOWER)
				for u in sim.units():
					h.check(sim.arena.is_walkable(u.pos.x, u.pos.y), "stays on dry ground")
			h.check(hit, "%s from %s attacks a tower" % [card, t])
