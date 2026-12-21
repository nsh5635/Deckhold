extends RefCounted
## Core rules: determinism, attack timing, river, bridges, static scan.
## Arena: 28 rows; top bank rows 0..12, river 13..14, bottom bank 15..27.

const SIM_DIR := "res://game/sim"

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("replay determinism", _test_determinism)
	run_one.call("swordsman vs goblin windup", _test_windup_timing)
	run_one.call("windup cancelled when target dies", _test_windup_cancel)
	run_one.call("river only crossed on bridges", _test_river)
	run_one.call("bridge capture + mana bonus symmetric", _test_bridge_capture)
	run_one.call("contested bridge stays neutral", _test_bridge_contested)
	run_one.call("static scan of game/sim", _test_static_scan)
	run_one.call("integer sqrt exact", _test_isqrt)


func battle_cmds() -> Array:
	return [
		h.cmd(0, 0, "swordsman", 3, 18), h.cmd(0, 1, "goblin", 3, 10),
		h.cmd(10, 0, "goblin", 15, 25), h.cmd(12, 1, "swordsman", 12, 5),
		h.cmd(40, 0, "swordsman", 8, 15), h.cmd(41, 1, "goblin", 9, 12),
		h.cmd(120, 1, "goblin", 1, 2), h.cmd(200, 0, "goblin", 16, 27),
	]


func _test_determinism() -> void:
	var cfg: Dictionary = h.cfg()
	var cmds := battle_cmds()
	var base: int = h.run_sim(cfg, 1234, cmds, 600).state_hash()
	var all_same := true
	for i in 100:
		if h.run_sim(cfg, 1234, cmds, 600).state_hash() != base:
			all_same = false
	h.check(all_same, "100 replays produced differing hashes")
	h.check(h.run_sim(cfg, 1235, cmds, 600).state_hash() != base, "different seed gave same hash")
	var variants := [
		h.cmd(10, 0, "goblin", 14, 25), # other tile
		h.cmd(11, 0, "goblin", 15, 25), # other tick
		h.cmd(10, 0, "swordsman", 15, 25), # other card
	]
	for v in variants:
		var cmds2 := battle_cmds()
		cmds2[2] = v
		h.check(h.run_sim(cfg, 1234, cmds2, 600).state_hash() != base,
				"changed command %s gave the same hash" % [v])
	print("    final hash = 0x%08x" % base)


func _check_hit_timing(log: Array, windups: Dictionary) -> Dictionary:
	var start_tick := {}
	var hits := {}
	for ev in log:
		match ev["type"]:
			"attack_start":
				start_tick[ev["id"]] = ev["tick"]
			"attack_cancel":
				start_tick.erase(ev["id"])
			"hit":
				var a: int = ev["attacker"]
				hits[a] = hits.get(a, 0) + 1
				h.check(start_tick.has(a), "hit by %d without an attack start" % a)
				if start_tick.has(a):
					h.check(ev["tick"] - start_tick[a] == windups[a],
							"hit by %d at +%d ticks, windup %d" % [a, ev["tick"] - start_tick[a], windups[a]])
					start_tick.erase(a)
	return hits


func _test_windup_timing() -> void:
	var log: Array = []
	# No towers: this is about two units only. Ids start at 1.
	var sim = h.run_sim(h.cfg({"towers": []}), 7,
			[h.cmd(0, 0, "swordsman", 8, 16), h.cmd(0, 1, "goblin", 8, 11)], 400, h.collect(log))
	var hits := _check_hit_timing(log, {1: h.SWORDSMAN["windup_ticks"], 2: h.GOBLIN["windup_ticks"]})
	h.check(hits.get(1, 0) > 0 and hits.get(2, 0) > 0, "both units should land hits: %s" % hits)
	var deaths: Array = h.of_type(log, "death")
	h.check(deaths.size() == 1 and deaths[0]["id"] == 2, "goblin (id 2) should die: %s" % [deaths])
	var sw_hits := log.filter(func(e): return e["type"] == "hit" and e["attacker"] == 1)
	for i in range(1, sw_hits.size()):
		h.check(sw_hits[i]["tick"] - sw_hits[i - 1]["tick"] == h.SWORDSMAN["cycle_ticks"],
				"swordsman hit spacing %d" % (sw_hits[i]["tick"] - sw_hits[i - 1]["tick"]))
	h.check(sim.units().size() == 1, "one unit should remain")


func _test_windup_cancel() -> void:
	var dummy: Dictionary = h.SWORDSMAN.duplicate()
	dummy["hp"] = 60 # dies to one goblin hit
	dummy["speed"] = 0
	# A slow ranged attacker: in reach well before the goblin, still winding
	# up when the goblin kills (units in a bridge file cannot overtake).
	var archer: Dictionary = h.GOBLIN.duplicate()
	archer["range"] = 1100
	archer["windup_ticks"] = 120
	archer["cycle_ticks"] = 120
	var cfg: Dictionary = h.cfg({"towers": [], "cards": {"dummy": dummy, "goblin": h.GOBLIN,
			"archer": archer}})
	var log: Array = []
	var cmds := [h.cmd(0, 0, "dummy", 3, 16), h.cmd(0, 1, "goblin", 3, 11),
			h.cmd(0, 1, "archer", 2, 12)]
	h.run_sim(cfg, 7, cmds, 300, h.collect(log))
	var death := log.filter(func(e): return e["type"] == "death" and e["id"] == 1)
	h.check(death.size() == 1, "dummy should die once")
	var start3 := log.filter(func(e): return e["type"] == "attack_start" and e["id"] == 3)
	h.check(start3.size() >= 1 and death.size() == 1 and start3[0]["tick"] < death[0]["tick"],
			"archer should start winding up before the dummy dies: %s" % [start3])
	var cancel := log.filter(func(e): return e["type"] == "attack_cancel" and e["id"] == 3)
	h.check(cancel.size() == 1, "archer 3 attack should be cancelled once: %s" % [cancel])
	var hits3 := log.filter(func(e): return e["type"] == "hit" and e["attacker"] == 3 \
			and e["target"] == 1)
	h.check(hits3.is_empty(), "cancelled archer must not damage the dummy: %s" % [hits3])
	if death.size() == 1 and cancel.size() == 1:
		h.check(cancel[0]["tick"] == death[0]["tick"] + 1, "cancel should be the tick after death")


func _test_river() -> void:
	var bad: Array = []
	var seen_on_bridge := [false]
	var check := func(sim):
		for u in sim.units():
			if not sim.arena.is_walkable(u.pos.x, u.pos.y):
				bad.append([sim.tick, u.id, u.pos])
			if sim.arena.bridge_at(u.pos.x, u.pos.y) >= 0:
				seen_on_bridge[0] = true
	var cmds := battle_cmds()
	for tx in [0, 5, 9, 12, 17]:
		cmds.append(h.cmd(60, 0, "goblin", tx, 15))
		cmds.append(h.cmd(60, 1, "swordsman", tx, 12))
		cmds.append(h.cmd(300, 0, "swordsman", 17 - tx, 27))
		cmds.append(h.cmd(300, 1, "goblin", tx, 0))
	var cfg: Dictionary = h.cfg({"mana_start": 10000, "mana_regen_per_tick": 10000})
	h.run_sim(cfg, 99, cmds, 1200, check)
	h.check(bad.is_empty(), "units on river tiles: %s" % [bad.slice(0, 5)])
	h.check(seen_on_bridge[0], "no unit ever used a bridge (test is vacuous)")


func _bridge_cfg(walker_damage: int) -> Dictionary:
	var walker := {"hp": 5000, "damage": walker_damage, "cycle_ticks": 20,
			"windup_ticks": 5, "range": 64, "speed": 4, "radius": 64, "mass": 5,
			"spawn_delay_ticks": 20, "cost": 0}
	return h.cfg({"cards": {"walker": walker}, "mana_start": 0,
			"mana_regen_per_tick": 1, "mana_bonus_per_bridge_per_tick": 3})


func _capture_run(team: int, tile_y: int, ticks: int) -> Dictionary:
	var captured := [-1]
	var watch := func(sim):
		for ev in sim.last_events:
			if ev["type"] == "bridge_captured":
				captured[0] = ev["tick"]
	var sim = h.run_sim(_bridge_cfg(0), 5, [h.cmd(0, team, "walker", 2, tile_y)], ticks, watch)
	return {"tick": captured[0], "owner0": sim.bridge_owner(0), "owner1": sim.bridge_owner(1),
			"mine": sim.mana_of(team), "theirs": sim.mana_of(1 - team)}


func _test_bridge_capture() -> void:
	var n := 400
	var a := _capture_run(0, 16, n)
	var b := _capture_run(1, 11, n) # mirror of row 16 in 28 rows
	h.check(a["tick"] > 0, "team 0 never captured: %s" % a)
	h.check(a["tick"] == b["tick"], "capture tick asymmetric: %s vs %s" % [a, b])
	h.check(a["owner0"] == 0 and b["owner0"] == 1, "wrong owners: %s / %s" % [a, b])
	h.check(a["owner1"] == -1 and b["owner1"] == -1, "far bridge should stay neutral")
	h.check(a["theirs"] == n and b["theirs"] == n, "enemy regen should be base only")
	var bonus_ticks: int = n - 1 - a["tick"]
	h.check(a["mine"] == n + 3 * bonus_ticks, "owner mana %d, expected %d" % [a["mine"], n + 3 * bonus_ticks])
	h.check(a["mine"] == b["mine"], "mana asymmetric: %s vs %s" % [a, b])
	print("    captured at tick %d, owner mana %d vs %d" % [a["tick"], a["mine"], a["theirs"]])


func _test_bridge_contested() -> void:
	var both_on := [0]
	var watch := func(sim):
		var teams := 0
		for u in sim.units():
			if sim.arena.bridge_at(u.pos.x, u.pos.y) == 0:
				teams |= 1 << u.team
		if teams == 3:
			both_on[0] += 1
	var sim = h.run_sim(_bridge_cfg(0), 5,
			[h.cmd(0, 0, "walker", 2, 16), h.cmd(0, 1, "walker", 2, 11)], 400, watch)
	h.check(both_on[0] > 100, "walkers should stand on the bridge together (%d ticks)" % both_on[0])
	h.check(sim.bridge_owner(0) == -1, "contested bridge got owner %d" % sim.bridge_owner(0))


func _test_static_scan() -> void:
	var tokens := ["float(", "randf", "randi", "Node", "Time.", "Engine.", "Audio", "Rendering"]
	var decimal := RegEx.create_from_string("\\b\\d+\\.\\d+")
	var dir := DirAccess.open(SIM_DIR)
	h.check(dir != null, "cannot open " + SIM_DIR)
	if dir == null:
		return
	var files := 0
	for name in dir.get_files():
		if not name.ends_with(".gd"):
			continue
		files += 1
		var text := FileAccess.get_file_as_string(SIM_DIR + "/" + name)
		for t in tokens:
			h.check(not text.contains(t), "%s contains forbidden token '%s'" % [name, t])
		var m := decimal.search(text)
		h.check(m == null, "%s contains decimal literal '%s'" % [name, m.get_string() if m else ""])
		h.check(text.begins_with("extends RefCounted"), "%s must extend RefCounted" % name)
		h.check(text.split("\n").size() <= 251, "%s is over 250 lines" % name)
	h.check(files >= 10, "expected sim files, found %d" % files)


func _test_isqrt() -> void:
	var Arena = load("res://game/sim/arena.gd")
	var bad := 0
	for n in range(0, 70000):
		var r: int = Arena.isqrt(n)
		if r * r > n or (r + 1) * (r + 1) <= n:
			bad += 1
	for n in [1 << 40, (1 << 40) - 1, 999999999999]:
		var r: int = Arena.isqrt(n)
		if r * r > n or (r + 1) * (r + 1) <= n:
			bad += 1
	h.check(bad == 0, "isqrt wrong for %d inputs" % bad)
