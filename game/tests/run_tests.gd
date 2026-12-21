extends SceneTree
## Headless sim tests. Exit code 0 = all pass, 1 = any failure.
## godot --headless --path /home/claude/deckhold --script res://game/tests/run_tests.gd

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Entity = preload("res://game/sim/sim_entity.gd")
const SIM_DIR := "res://game/sim"

const SWORDSMAN := {"hp": 600, "damage": 80, "cycle_ticks": 24, "windup_ticks": 8,
		"range": 128, "speed": 13, "radius": 96, "mass": 6, "spawn_delay_ticks": 20,
		"cost": 3000}
const GOBLIN := {"hp": 300, "damage": 60, "cycle_ticks": 22, "windup_ticks": 6,
		"range": 96, "speed": 18, "radius": 80, "mass": 3, "spawn_delay_ticks": 20,
		"cost": 2000}

var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	_run("replay determinism", _test_determinism)
	_run("swordsman vs goblin windup", _test_windup_timing)
	_run("windup cancelled when target dies", _test_windup_cancel)
	_run("river only crossed on bridges", _test_river)
	_run("bridge capture + mana bonus symmetric", _test_bridge_capture)
	_run("contested bridge stays neutral", _test_bridge_contested)
	_run("static scan of game/sim", _test_static_scan)
	print("checks: %d, failures: %d" % [_checks, _failures.size()])
	for f in _failures:
		print("  FAIL: " + f)
	print("RESULT: " + ("PASS" if _failures.is_empty() else "FAIL"))
	quit(0 if _failures.is_empty() else 1)


func _run(name: String, fn: Callable) -> void:
	var before := _failures.size()
	fn.call()
	print("[%s] %s" % ["ok" if _failures.size() == before else "FAIL", name])


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _cfg(extra: Dictionary = {}) -> Dictionary:
	var cards := {"swordsman": SWORDSMAN, "goblin": GOBLIN}
	var o := {"cards": cards}
	for k in extra:
		o[k] = extra[k]
	return SimConfig.make(o)


func _cmd(t: int, team: int, card: String, tx: int, ty: int) -> Dictionary:
	return {"tick": t, "team": team, "card_id": card, "tile_x": tx, "tile_y": ty}


func _run_sim(cfg: Dictionary, seed_value: int, cmds: Array, ticks: int,
		per_tick: Callable = Callable()):
	var sim = Sim.new(cfg, seed_value)
	sim.queue_commands(cmds)
	for i in ticks:
		sim.step()
		if per_tick.is_valid():
			per_tick.call(sim)
	return sim


func _battle_cmds() -> Array:
	return [
		_cmd(0, 0, "swordsman", 3, 20), _cmd(0, 1, "goblin", 3, 11),
		_cmd(10, 0, "goblin", 15, 25), _cmd(12, 1, "swordsman", 14, 6),
		_cmd(40, 0, "swordsman", 8, 17), _cmd(41, 1, "goblin", 9, 14),
		_cmd(120, 1, "goblin", 1, 2), _cmd(200, 0, "goblin", 16, 30),
	]


# --- 1 ------------------------------------------------------------------------

func _test_determinism() -> void:
	var cfg := _cfg()
	var cmds := _battle_cmds()
	var base: int = _run_sim(cfg, 1234, cmds, 600).state_hash()
	var all_same := true
	for i in 100:
		if _run_sim(cfg, 1234, cmds, 600).state_hash() != base:
			all_same = false
	_check(all_same, "100 replays produced differing hashes")
	_check(_run_sim(cfg, 1235, cmds, 600).state_hash() != base,
			"different seed gave same hash")
	var variants := [
		_cmd(10, 0, "goblin", 14, 25), # other tile
		_cmd(11, 0, "goblin", 15, 25), # other tick
		_cmd(10, 0, "swordsman", 15, 25), # other card
	]
	for v in variants:
		var cmds2 := _battle_cmds()
		cmds2[2] = v
		var h2: int = _run_sim(cfg, 1234, cmds2, 600).state_hash()
		_check(h2 != base, "changed command %s gave the same hash" % [v])
	print("    final hash = 0x%08x" % base)


# --- 2 ------------------------------------------------------------------------

func _check_hit_timing(events_log: Array, sim) -> Dictionary:
	var start_tick := {} # attacker -> start tick of current attack
	var hits := {}
	for ev in events_log:
		match ev["type"]:
			"attack_start":
				start_tick[ev["id"]] = ev["tick"]
			"attack_cancel":
				start_tick.erase(ev["id"])
			"hit":
				var a: int = ev["attacker"]
				hits[a] = hits.get(a, 0) + 1
				_check(start_tick.has(a), "hit by %d without an attack start" % a)
				if start_tick.has(a):
					var windup: int = _windup_of(sim, a, events_log)
					_check(ev["tick"] - start_tick[a] == windup,
							"hit by %d at +%d ticks, windup %d" % [a, ev["tick"] - start_tick[a], windup])
					start_tick.erase(a)
	return hits


func _windup_of(_sim, id: int, events_log: Array) -> int:
	for ev in events_log:
		if ev["type"] == "spawn" and ev["id"] == id:
			return SWORDSMAN["windup_ticks"] if ev["card_id"] == "swordsman" else GOBLIN["windup_ticks"]
	return -1


func _collect(log: Array) -> Callable:
	return func(sim): log.append_array(sim.last_events)


func _test_windup_timing() -> void:
	var log: Array = []
	var sim = _run_sim(_cfg(), 7, [_cmd(0, 0, "swordsman", 8, 18), _cmd(0, 1, "goblin", 8, 13)],
			400, _collect(log))
	var hits := _check_hit_timing(log, sim)
	_check(hits.get(3, 0) > 0 and hits.get(4, 0) > 0, "both units should land hits: %s" % hits)
	var deaths := log.filter(func(e): return e["type"] == "death")
	_check(deaths.size() == 1 and deaths[0]["id"] == 4, "goblin (id 4) should die: %s" % [deaths])
	# Swordsman hits are exactly cycle_ticks apart.
	var sw_hits := log.filter(func(e): return e["type"] == "hit" and e["attacker"] == 3)
	for i in range(1, sw_hits.size()):
		_check(sw_hits[i]["tick"] - sw_hits[i - 1]["tick"] == SWORDSMAN["cycle_ticks"],
				"swordsman hit spacing %d" % (sw_hits[i]["tick"] - sw_hits[i - 1]["tick"]))


func _test_windup_cancel() -> void:
	var dummy := SWORDSMAN.duplicate()
	dummy["hp"] = 60 # dies to one goblin hit
	dummy["speed"] = 0
	var cfg := _cfg({"cards": {"dummy": dummy, "goblin": GOBLIN}})
	var log: Array = []
	# Goblin 5 starts 3 ticks after goblin 4, so it is mid-windup when 4 kills.
	var cmds := [_cmd(0, 0, "dummy", 3, 18), _cmd(0, 1, "goblin", 3, 13),
			_cmd(3, 1, "goblin", 3, 13)]
	_run_sim(cfg, 7, cmds, 300, _collect(log))
	var death := log.filter(func(e): return e["type"] == "death" and e["id"] == 3)
	_check(death.size() == 1, "dummy should die once")
	var cancel := log.filter(func(e): return e["type"] == "attack_cancel" and e["id"] == 5)
	_check(cancel.size() == 1, "goblin 5 attack should be cancelled once: %s" % [cancel])
	var hits5 := log.filter(func(e): return e["type"] == "hit" and e["attacker"] == 5 \
			and e["target"] == 3)
	_check(hits5.is_empty(), "cancelled goblin must not damage the dummy: %s" % [hits5])
	if death.size() == 1 and cancel.size() == 1:
		_check(cancel[0]["tick"] == death[0]["tick"] + 1, "cancel should be the tick after death")


# --- 3 ------------------------------------------------------------------------

func _test_river() -> void:
	var bad: Array = []
	var seen_on_bridge := [false]
	var check := func(sim):
		for u in sim.units():
			if not sim.arena.is_walkable(u.pos.x, u.pos.y):
				bad.append([sim.tick, u.id, u.pos])
			if sim.arena.bridge_at(u.pos.x, u.pos.y) >= 0:
				seen_on_bridge[0] = true
	var cmds := _battle_cmds()
	for tx in [0, 5, 9, 12, 17]:
		cmds.append(_cmd(60, 0, "goblin", tx, 17))
		cmds.append(_cmd(60, 1, "swordsman", tx, 14))
		cmds.append(_cmd(300, 0, "swordsman", 17 - tx, 31))
		cmds.append(_cmd(300, 1, "goblin", tx, 0))
	var cfg := _cfg({"mana_start": 10000, "mana_regen_per_tick": 10000})
	_run_sim(cfg, 99, cmds, 1200, check)
	_check(bad.is_empty(), "units on river tiles: %s" % [bad.slice(0, 5)])
	_check(seen_on_bridge[0], "no unit ever used a bridge (test is vacuous)")


# --- 4 ------------------------------------------------------------------------

func _bridge_cfg(walker_damage: int) -> Dictionary:
	var walker := {"hp": 5000, "damage": walker_damage, "cycle_ticks": 20,
			"windup_ticks": 5, "range": 64, "speed": 4, "radius": 64, "mass": 5,
			"spawn_delay_ticks": 20, "cost": 0}
	return _cfg({"cards": {"walker": walker}, "mana_start": 0,
			"mana_regen_per_tick": 1, "mana_bonus_per_bridge_per_tick": 3})


func _capture_run(team: int, tile_y: int, ticks: int) -> Dictionary:
	var captured := [-1]
	var watch := func(sim):
		for ev in sim.last_events:
			if ev["type"] == "bridge_captured":
				captured[0] = ev["tick"]
	var sim = _run_sim(_bridge_cfg(0), 5, [_cmd(0, team, "walker", 2, tile_y)], ticks, watch)
	return {"tick": captured[0], "owner0": sim.bridge_owner(0), "owner1": sim.bridge_owner(1),
			"mine": sim.mana_of(team), "theirs": sim.mana_of(1 - team)}


func _test_bridge_capture() -> void:
	var n := 400
	var a := _capture_run(0, 18, n)
	var b := _capture_run(1, 13, n) # mirror of row 18
	_check(a["tick"] > 0, "team 0 never captured: %s" % a)
	_check(a["tick"] == b["tick"], "capture tick asymmetric: %s vs %s" % [a, b])
	_check(a["owner0"] == 0 and b["owner0"] == 1, "wrong owners: %s / %s" % [a, b])
	_check(a["owner1"] == -1 and b["owner1"] == -1, "far bridge should stay neutral")
	_check(a["theirs"] == n and b["theirs"] == n, "enemy regen should be base only")
	var bonus_ticks: int = n - 1 - a["tick"]
	_check(a["mine"] == n + 3 * bonus_ticks, "owner mana %d, expected %d" % [a["mine"], n + 3 * bonus_ticks])
	_check(a["mine"] == b["mine"], "mana asymmetric: %s vs %s" % [a, b])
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
	var sim = _run_sim(_bridge_cfg(0), 5,
			[_cmd(0, 0, "walker", 2, 18), _cmd(0, 1, "walker", 2, 13)], 400, watch)
	_check(both_on[0] > 100, "walkers should stand on the bridge together (%d ticks)" % both_on[0])
	_check(sim.bridge_owner(0) == -1, "contested bridge got owner %d" % sim.bridge_owner(0))


# --- 5 ------------------------------------------------------------------------

func _test_static_scan() -> void:
	var tokens := ["float(", "randf", "randi", "Node", "Time."]
	var decimal := RegEx.create_from_string("\\b\\d+\\.\\d+")
	var dir := DirAccess.open(SIM_DIR)
	_check(dir != null, "cannot open " + SIM_DIR)
	if dir == null:
		return
	var files := 0
	for name in dir.get_files():
		if not name.ends_with(".gd"):
			continue
		files += 1
		var text := FileAccess.get_file_as_string(SIM_DIR + "/" + name)
		for t in tokens:
			_check(not text.contains(t), "%s contains forbidden token '%s'" % [name, t])
		var m := decimal.search(text)
		_check(m == null, "%s contains decimal literal '%s'" % [name, m.get_string() if m else ""])
		_check(text.begins_with("extends RefCounted"), "%s must extend RefCounted" % name)
	_check(files >= 5, "expected sim files, found %d" % files)
