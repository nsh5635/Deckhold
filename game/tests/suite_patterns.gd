extends RefCounted
## Data-driven attack patterns (game/data/units + art timing): attack
## cycles, multi-hit timing, area spin, fall/getup follow-up, damage taken
## while down, heavy-hit knockback, stepped walking, mirror symmetry.

const SimConfig = preload("res://game/sim/sim_config.gd")
const Entity = preload("res://game/sim/sim_entity.gd")

var h
var cards: Dictionary


func run(p_h, run_one: Callable) -> void:
	h = p_h
	cards = h.data_cards()
	run_one.call("attack cycle + hit ticks follow the data (both units)", _test_cycles)
	run_one.call("spin hits every enemy in its area", _test_spin_area)
	run_one.call("fallen unit takes damage x1.5", _test_fall_damage)
	run_one.call("heavy hit knocks back same size, not larger", _test_knockback)
	run_one.call("stepped walk moves only on step ticks", _test_stepped_walk)
	run_one.call("pattern battle mirrored for both teams", _test_mirror)
	run_one.call("bad attack data rejected", _test_validation)


## Passive target (does no damage). Teams deploy on their own half, so
## fights below happen at the left bridge (tile column 3 is on its deck).
func _dummy(size_class: String, speed: int = 0) -> Dictionary:
	return SimConfig.with_size({"hp": 100000, "damage": 0, "cycle_ticks": 20, "windup_ticks": 5,
			"range": 0, "speed": speed, "spawn_delay_ticks": 1, "cost": 0}, size_class)


func _cfg(extra_cards: Dictionary) -> Dictionary:
	var c := cards.duplicate(true)
	for k in extra_cards:
		c[k] = extra_cards[k]
	return h.cfg({"towers": [], "cards": c, "mana_start": 10000, "mana_regen_per_tick": 10000})


func _with(id: String, changes: Dictionary) -> Dictionary:
	var d: Dictionary = cards[id].duplicate(true)
	for k in changes:
		d[k] = changes[k]
	return d


## The unit (id 1) attacks a passive dummy (id 2); every attack must follow
## attack_cycle, land its hits on exactly the data's hit ticks with the
## right index, and (goblin) fall then get up after the spin.
func _test_cycles() -> void:
	for id in ["swordsman", "goblin_warrior"]:
		var def: Dictionary = cards[id]
		var log: Array = []
		h.run_sim(_cfg({"dummy": _dummy("large")}), 3,
				[h.cmd(0, 0, id, 3, 16), h.cmd(0, 1, "dummy", 3, 12)], 600, h.collect(log))
		var starts := log.filter(func(e): return e["type"] == "attack_start" and e["id"] == 1)
		h.check(starts.size() >= 6, "%s: only %d attacks" % [id, starts.size()])
		var cyc: Array = def["attack_cycle"]
		for i in starts.size():
			var s: Dictionary = starts[i]
			var name: String = cyc[i % cyc.size()]
			h.check(s["attack"] == name, "%s attack %d is %s, want %s" % [id, i, s["attack"], name])
			var a: Dictionary = def["attacks"][name]
			var hits := log.filter(func(e): return e["type"] == "hit" and e["attacker"] == 1 \
					and e["tick"] >= s["tick"] and e["tick"] < s["tick"] + a["total_ticks"])
			if i == starts.size() - 1 and hits.size() < a["hit_ticks"].size():
				continue # cut off by the end of the run
			var got: Array = hits.map(func(e): return [e["tick"] - s["tick"], e["index"]])
			var want: Array = []
			for k in a["hit_ticks"].size():
				want.append([a["hit_ticks"][k], k])
			h.check(got == want, "%s %s hits at %s, want %s" % [id, name, got, want])
			var gap: int = a["total_ticks"]
			for f in a["follow_up"]:
				gap += f["ticks"]
			if i + 1 < starts.size():
				h.check(starts[i + 1]["tick"] - s["tick"] == gap, "%s: next attack after %d ticks, want %d" % [
						id, starts[i + 1]["tick"] - s["tick"], gap])
			if not a["follow_up"].is_empty() and s["tick"] + gap < 590:
				_check_follow_up(id, log, s["tick"] + a["total_ticks"], a["follow_up"])
		print("    %s: %d attacks checked, cycle %s" % [id, starts.size(), cyc])


func _check_follow_up(id: String, log: Array, from: int, seq: Array) -> void:
	var changes := log.filter(func(e): return e["type"] == "state_change" and e["id"] == 1 \
			and e["tick"] >= from and e["tick"] <= from + 200)
	var t := from
	for k in seq.size():
		var want := {"tick": t, "state": seq[k]["state"]}
		var ok: bool = k < changes.size() and changes[k]["tick"] == t and changes[k]["state"] == seq[k]["state"]
		h.check(ok, "%s follow-up %d: want %s, got %s" % [id, k, want, changes.slice(k, k + 1)])
		t += seq[k]["ticks"]
	h.check(changes.size() > seq.size() and changes[seq.size()]["state"] == "none" \
			and changes[seq.size()]["tick"] == t, "%s should be free again at %d" % [id, t])


func _test_spin_area() -> void:
	var spinner := _with("goblin_warrior", {"attack_cycle": ["spin"]})
	var log: Array = []
	var cmds := [h.cmd(0, 0, "spinner", 3, 16)]
	for t in [Vector2i(1, 12), Vector2i(2, 12), Vector2i(3, 12), Vector2i(4, 12)]:
		cmds.append(h.cmd(0, 1, "dummy", t.x, t.y))
	h.run_sim(_cfg({"spinner": spinner, "dummy": _dummy("medium")}), 3, cmds, 160, h.collect(log))
	var per_tick := {}
	for e in log:
		if e["type"] == "hit" and e["attacker"] == 1 and e["attack"] == "spin":
			per_tick[e["tick"]] = per_tick.get(e["tick"], []) + [e["target"]]
	var best := 0
	for t in per_tick:
		best = maxi(best, per_tick[t].size())
	h.check(best >= 3, "spin should strike 3+ dummies on one hit tick, best %d (%s)" % [best, per_tick])
	h.check(per_tick.size() >= 12, "spin hit ticks: %d" % per_tick.size())


func _test_fall_damage() -> void:
	var spinner := _with("goblin_warrior", {"attack_cycle": ["spin"], "hp": 100000})
	var hitter := SimConfig.with_size({"hp": 100000, "damage": 40, "cycle_ticks": 6, "windup_ticks": 2,
			"range": 128, "speed": 0, "spawn_delay_ticks": 1, "cost": 0}, "large")
	var log: Array = []
	var down := {} # ticks during which the spinner was fallen
	var watch := func(sim):
		log.append_array(sim.last_events)
		var g = sim.entity(1)
		if g != null and g.status == Entity.Status.FALL:
			down[sim.tick - 1] = true # sim.tick already counts the finished tick
	h.run_sim(_cfg({"spinner": spinner, "hitter": hitter}), 3,
			[h.cmd(0, 1, "spinner", 3, 12), h.cmd(0, 0, "hitter", 3, 15)], 200, watch)
	var normal := 0
	var boosted := 0
	for e in log:
		if e["type"] != "hit" or e["attacker"] != 2:
			continue
		# Hits are applied after units act, so they see that tick's state.
		if down.has(e["tick"]):
			boosted += 1
			h.check(e["damage"] == 60, "fallen: damage %d, want 60" % e["damage"])
		else:
			normal += 1
			h.check(e["damage"] == 40, "standing: damage %d, want 40" % e["damage"])
	h.check(boosted >= 3 and normal >= 3, "too few hits checked (%d down, %d up)" % [boosted, normal])


func _test_knockback() -> void:
	var slasher := _with("swordsman", {"attack_cycle": ["special"], "speed": 0, "step_fx": 0})
	var kb: Dictionary = slasher["knockback"]
	for size in ["medium", "large"]:
		var log: Array = []
		var pos := []
		var watch := func(sim):
			log.append_array(sim.last_events)
			if sim.entity(2) != null:
				pos.append(sim.entity(2).pos)
		h.run_sim(_cfg({"slasher": slasher, "dummy": _dummy(size, 20)}), 3,
				[h.cmd(0, 0, "slasher", 3, 15), h.cmd(0, 1, "dummy", 3, 12)], 120, watch)
		var heavy := log.filter(func(e): return e["type"] == "hit" and e.get("heavy", false))
		var kbs := log.filter(func(e): return e["type"] == "state_change" and e["id"] == 2 \
				and e["state"] == "knockback")
		h.check(heavy.size() >= 1, "%s: no heavy hit" % size)
		if size == "medium":
			h.check(kbs.size() >= 1 and heavy.size() >= 1 and kbs[0]["tick"] == heavy[0]["tick"],
					"medium dummy should be knocked back on the heavy hit: %s" % [kbs])
			if kbs.size() >= 1:
				var t0: int = kbs[0]["tick"]
				var d: Vector2i = pos[t0 + kb["ticks"]] - pos[t0]
				var moved := sqrt(d.x * d.x + d.y * d.y)
				# The push may lose its sideways part against the bridge rails.
				h.check(d.y < 0 and moved >= kb["distance"] * 0.7 and moved <= kb["distance"] + kb["ticks"],
						"pushed %s (%.0f), want ~%d" % [d, moved, kb["distance"]])
				print("    knockback moved the dummy %s = %.0f fx (data %d)" % [d, moved, kb["distance"]])
				h.check(pos[t0 + kb["ticks"] + 2] == pos[t0 + kb["ticks"]], "push should stop after %d ticks" % kb["ticks"])
		else:
			h.check(kbs.is_empty(), "a larger unit must not be knocked back: %s" % [kbs])


func _test_stepped_walk() -> void:
	var def: Dictionary = cards["swordsman"]
	h.check(def["walk_step"] == 2, "swordsman walk_step %d" % def["walk_step"])
	var bad: Array = []
	var moves := [0]
	var prev := [Vector2i.ZERO]
	var watch := func(sim):
		var u = sim.entity(7) # first unit after the 6 towers
		if u == null:
			return
		if u.walk_elapsed > 0 and prev[0] != Vector2i.ZERO:
			var d: Vector2i = u.pos - prev[0]
			var step_tick: bool = (u.walk_elapsed - 1) % def["walk_step"] == 0
			if d != Vector2i.ZERO:
				moves[0] += 1
				var len2: int = d.x * d.x + d.y * d.y
				if not step_tick or len2 > def["step_fx"] * def["step_fx"] + 2 * def["step_fx"]:
					bad.append([sim.tick, u.walk_elapsed, d])
		prev[0] = u.pos
	h.run_sim(h.cfg({"cards": cards}), 3, [h.cmd(0, 0, "swordsman", 3, 24)], 200, watch)
	h.check(moves[0] > 50, "too few steps seen (%d)" % moves[0])
	h.check(bad.is_empty(), "moved off a step tick or too far: %s" % [bad.slice(0, 4)])


func _test_mirror() -> void:
	var cfg: Dictionary = h.cfg({"cards": cards, "mana_start": 10000, "mana_regen_per_tick": 10000})
	var rows: int = cfg["arena_rows"]
	var cmds_a := [h.cmd(0, 0, "swordsman", 3, 16), h.cmd(0, 0, "goblin_warrior", 4, 17),
			h.cmd(0, 1, "goblin_warrior", 3, 11), h.cmd(5, 1, "goblin_warrior", 4, 10),
			h.cmd(10, 1, "swordsman", 2, 12), h.cmd(30, 0, "swordsman", 14, 17),
			h.cmd(30, 1, "goblin_warrior", 15, 10), h.cmd(31, 1, "goblin_warrior", 14, 11)]
	var cmds_b: Array = cmds_a.map(func(c): return h.mirror_cmd(c, rows))
	var sim_a = h.Sim.new(cfg, 5)
	var sim_b = h.Sim.new(cfg, 5)
	sim_a.queue_commands(cmds_a)
	sim_b.queue_commands(cmds_b)
	var height: int = sim_a.arena.height()
	var bad: Array = []
	var seen := {}
	for t in 700:
		sim_a.step()
		sim_b.step()
		for ev in sim_a.last_events:
			if ev["type"] in ["state_change", "attack_start"] and ev["id"] > 6:
				seen[ev.get("state", ev.get("attack"))] = true
		var ua: Array = sim_a.units()
		var ub: Array = sim_b.units()
		if ua.size() != ub.size():
			bad.append([t, "count"])
			break
		for i in ua.size():
			var a = ua[i]
			var b = ub[i]
			if a.hp != b.hp or a.pos.x != b.pos.x or a.pos.y != height - b.pos.y or a.status != b.status:
				bad.append([t, a.id, a.pos, a.hp, b.pos, b.hp])
		if not bad.is_empty():
			break
	h.check(bad.is_empty(), "pattern mirror diverged: %s" % [bad.slice(0, 3)])
	for k in ["special", "spin", "fall", "getup", "knockback", "dead"]:
		h.check(seen.has(k), "mirror scenario never showed %s (%s)" % [k, seen.keys()])
	print("    seen: %s" % [seen.keys()])


func _test_validation() -> void:
	var broken := {
		"hit_after_end": ["swordsman", "attack", {"hit_ticks": [99]}],
		"damage_count": ["swordsman", "special", {"damage": [1]}],
		"bad_state": ["goblin_warrior", "spin", {"follow_up": [{"state": "nap", "ticks": 3}]}],
	}
	for key in broken:
		var spec: Array = broken[key]
		var d: Dictionary = cards[spec[0]].duplicate(true)
		for k in spec[2]:
			d["attacks"][spec[1]][k] = spec[2][k]
		var log: Array = []
		h.run_sim(_cfg({"bad": d}), 1, [h.cmd(0, 0, "bad", 8, 16)], 2, h.collect(log))
		var rej: Array = h.of_type(log, "command_rejected")
		h.check(rej.size() == 1, "%s should be rejected: %s" % [key, rej])
	var cyc: Dictionary = cards["swordsman"].duplicate(true)
	cyc["attack_cycle"] = ["attack", "nope"]
	var log2: Array = []
	h.run_sim(_cfg({"bad": cyc}), 1, [h.cmd(0, 0, "bad", 8, 16)], 2, h.collect(log2))
	h.check(h.of_type(log2, "command_rejected").size() == 1, "unknown cycle name accepted")
