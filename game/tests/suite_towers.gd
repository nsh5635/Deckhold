extends RefCounted
## Towers, lanes, win conditions, match clock, arena accessors.
## Tower ids (default config): 1 = team 0 side lane 0, 2 = team 0 side lane 1,
## 3 = team 0 keep, 4/5 = team 1 sides, 6 = team 1 keep. Units start at 7.

const SimConfig = preload("res://game/sim/sim_config.gd")
const MatchRules = preload("res://game/sim/match_rules.gd")
const Arena = preload("res://game/sim/arena.gd")

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("arena accessors + tower layout", _test_layout)
	run_one.call("tower shoots nearest unit in range on its cycle", _test_tower_fire)
	run_one.call("lane: side tower first, then keep; keep ends match", _test_lane_and_keep)
	run_one.call("match clock: time win, overtime, sudden death, hp, draw", _test_clock)


func _titan(damage: int) -> Dictionary:
	return SimConfig.with_size({"hp": 1000000, "damage": damage, "cycle_ticks": 20,
			"windup_ticks": 5, "range": 128, "speed": 16, "spawn_delay_ticks": 1, "cost": 0}, "medium")


func _titan_cfg(damage: int, extra: Dictionary = {}) -> Dictionary:
	var o := {"cards": {"titan": _titan(damage)}, "mana_start": 0}
	for k in extra:
		o[k] = extra[k]
	return h.cfg(o)


func _test_layout() -> void:
	var cfg: Dictionary = h.cfg()
	var a = Arena.new(cfg)
	var t: int = cfg["tile"]
	h.check(a.rows == 28 and a.cols == 18, "arena should be 18x28, is %dx%d" % [a.cols, a.rows])
	h.check(a.river_rect() == Rect2i(0, 13 * t, 18 * t, 2 * t), "river rect %s" % a.river_rect())
	h.check(a.bridge_rect(0) == Rect2i(1 * t, 13 * t, 3 * t, 2 * t), "bridge 0 rect %s" % a.bridge_rect(0))
	h.check(a.bridge_rect(1) == Rect2i(14 * t, 13 * t, 3 * t, 2 * t), "bridge 1 rect %s" % a.bridge_rect(1))
	var slots: Array = a.tower_slots()
	h.check(slots.size() == 6, "6 towers expected, got %d" % slots.size())
	var kinds := []
	for s in slots:
		kinds.append("%d%s%d" % [s["team"], s["kind"], s["lane"]])
		var r: Rect2i = s["rect"]
		h.check(r.size.x == (3 if s["kind"] == "side" else 4) * t and r.size.x == r.size.y,
				"bad footprint size %s" % s)
		h.check(Rect2i(0, 0, a.width(), a.height()).encloses(r), "tower outside arena %s" % s)
		h.check(not r.intersects(a.river_rect()), "tower in river %s" % s)
		if s["kind"] == "side":
			h.check(r.position.x + r.size.x / 2 == a.bridge_center_x(s["lane"]), "side tower off its bridge %s" % s)
		else:
			h.check(r.position.x + r.size.x / 2 == a.width() / 2, "keep not centred %s" % s)
		var m: Rect2i = Rect2i(r.position.x, a.height() - r.end.y, r.size.x, r.size.y)
		var found := false
		for o in slots:
			found = found or (o["team"] == 1 - s["team"] and o["kind"] == s["kind"] \
					and o["lane"] == s["lane"] and o["rect"] == m)
		h.check(found, "no mirrored partner for %s" % s)
	h.check(kinds == ["0side0", "0side1", "0keep-1", "1side0", "1side1", "1keep-1"], "order %s" % [kinds])
	for ty in a.rows:
		for tx in a.cols:
			for s in slots:
				if s["rect"].has_point(a.tile_center(tx, ty)):
					h.check(not a.is_deploy_tile(s["team"], tx, ty), "deploy allowed on tower (%d,%d)" % [tx, ty])
	var sim = h.Sim.new(cfg, 1)
	for i in 6:
		h.check(sim.entity(i + 1).rect == slots[i]["rect"], "tower %d entity rect differs" % (i + 1))
	var tall: Dictionary = SimConfig.make({"arena_rows": 32, "river_rows": [16, 17]})
	h.check(tall["towers"][0]["y"] == 32 * t - 1920 and tall["towers"][3]["y"] == 1920,
			"towers not rebuilt for a 32-row config")


func _test_tower_fire() -> void:
	var log: Array = []
	var bad_range: Array = []
	var watch := func(sim):
		for ev in sim.last_events:
			log.append(ev)
			if ev["type"] == "attack_start" and ev["id"] <= 6:
				var tw = sim.entity(ev["id"])
				var u = sim.entity(ev["target"])
				var reach: int = tw.def["range"] + u.radius
				if Arena.dist2(u.pos, tw.contact_point(u.pos)) > reach * reach:
					bad_range.append(ev)
	# One goblin walks lane 0 into team 0's side tower (id 1).
	h.run_sim(h.cfg({"mana_start": 10000}), 2, [h.cmd(0, 1, "goblin", 3, 10)], 600, watch)
	var starts := log.filter(func(e): return e["type"] == "attack_start" and e["id"] == 1)
	var hits := log.filter(func(e): return e["type"] == "hit" and e["attacker"] == 1)
	h.check(not starts.is_empty() and starts[0]["target"] == 7, "tower 1 should target goblin 7")
	h.check(bad_range.is_empty(), "tower fired out of range: %s" % [bad_range])
	h.check(hits.size() >= 2, "tower 1 should hit repeatedly (%d)" % hits.size())
	var stats: Dictionary = h.cfg()["tower_stats"]["side"]
	if not starts.is_empty() and not hits.is_empty():
		h.check(hits[0]["tick"] - starts[0]["tick"] == stats["windup_ticks"], "tower windup off")
	for i in range(1, hits.size()):
		h.check(hits[i]["tick"] - hits[i - 1]["tick"] == stats["cycle_ticks"], "tower cycle off")
		h.check(hits[i]["damage"] == stats["damage"], "tower damage off")
	var died := log.filter(func(e): return e["type"] == "death" and e["id"] == 7)
	h.check(died.size() == 1, "goblin should die to the tower")
	h.check(log.filter(func(e): return e["type"] == "attack_start" and e["id"] in [2, 3, 4, 5, 6]).is_empty(),
			"only tower 1 is in range of lane 0 here")


## Returns {first_target, side_down, keep_target, over_tick, winner, reason}.
func _titan_run(team: int, extra: Dictionary, ticks: int, damage: int = 400) -> Dictionary:
	var out := {"targets": [], "side_down": -1, "over": -1, "winner": -1, "reason": "",
			"overtime": -1}
	var watch := func(sim):
		for ev in sim.last_events:
			match ev["type"]:
				"attack_start":
					if ev["id"] == 7 and not out["targets"].has(ev["target"]):
						out["targets"].append(ev["target"])
				"tower_destroyed":
					if ev["kind"] == "side" and out["side_down"] < 0:
						out["side_down"] = ev["tick"]
				"overtime_start":
					out["overtime"] = ev["tick"]
				"match_over":
					out["over"] = ev["tick"]
					out["winner"] = ev["winner"]
					out["reason"] = ev["reason"]
	var row := 16 if team == 0 else 11
	var sim = h.run_sim(_titan_cfg(damage, extra), 4, [h.cmd(0, team, "titan", 15, row)], ticks, watch)
	out["sim"] = sim
	return out


func _test_lane_and_keep() -> void:
	var r := _titan_run(0, {}, 2000)
	h.check(r["targets"] == [5, 6], "titan on lane 1 should hit tower 5 then keep 6: %s" % [r["targets"]])
	h.check(r["side_down"] > 0 and r["over"] > r["side_down"], "side tower then keep: %s" % r)
	h.check(r["winner"] == 0 and r["reason"] == "keep", "team 0 should win by keep: %s" % r)
	var sim = r["sim"]
	h.check(sim.winner() == 0, "sim.winner() = %d" % sim.winner())
	var hash_before: int = sim.state_hash()
	var tick_before: int = sim.tick
	for i in 50:
		sim.step()
	h.check(sim.tick == tick_before and sim.state_hash() == hash_before, "step() ran after match over")
	var m := _titan_run(1, {}, 2000)
	h.check(m["targets"] == [2, 3], "mirrored titan should hit 2 then 3: %s" % [m["targets"]])
	h.check(m["winner"] == 1 and m["over"] == r["over"], "mirror result differs: %s vs %s" % [m["over"], r["over"]])
	print("    side tower down at %d, keep down at %d" % [r["side_down"], r["over"]])


func _test_clock() -> void:
	var base := _titan_run(0, {}, 2000)
	var side: int = base["side_down"]
	# Nothing destroyed: overtime, then a draw on equal hp.
	var calm := _titan_run(0, {"match_ticks": 100, "overtime_ticks": 50}, 300, 0)
	h.check(calm["overtime"] == 99 and calm["over"] == 149 and calm["winner"] == 2 \
			and calm["reason"] == "overtime_end", "calm match should draw after overtime: %s" % calm)
	# A side tower down before time: win on time.
	var t := _titan_run(0, {"match_ticks": side + 10, "overtime_ticks": 500}, 2000)
	h.check(t["winner"] == 0 and t["reason"] == "time" and t["over"] == side + 9 and t["overtime"] < 0,
			"time win expected: %s" % t)
	# Regular time ends first: sudden death on the first tower.
	var sd := _titan_run(0, {"match_ticks": side - 50, "overtime_ticks": 500}, 2000)
	h.check(sd["overtime"] == side - 51 and sd["winner"] == 0 and sd["reason"] == "overtime_tower" \
			and sd["over"] == side, "sudden death expected: %s" % sd)
	# Chip damage only: lower enemy hp at the end of overtime wins.
	var chip := _titan_run(1, {"match_ticks": 200, "overtime_ticks": 300}, 800, 10)
	h.check(chip["winner"] == 1 and chip["reason"] == "overtime_end" and chip["over"] == 499,
			"hp tiebreak expected: %s" % chip)
	# Both keeps on one tick: draw (rules checked directly).
	var rules = MatchRules.new(h.cfg())
	var ev: Array = []
	rules.update(10, [], [0, 1], ev)
	h.check(rules.winner == MatchRules.DRAW and ev.size() == 1 and ev[0]["reason"] == "keep",
			"double keep loss should draw: %s" % [ev])
