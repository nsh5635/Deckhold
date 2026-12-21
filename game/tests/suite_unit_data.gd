extends RefCounted
## Art <-> sim timing lock. Recomputes every timing straight from
## game/art/units/<art>/unit.json (independently of the loader) and fails
## if any def the game uses (loader output and the demo's config) has hit
## ticks, totals, state lengths or walk steps that differ from the art.
## Also proves the loader reports drift instead of hiding it.

const Loader = preload("res://game/data/units/unit_def_loader.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const IDS := ["swordsman", "goblin_warrior"]

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("unit defs use the art's hit ticks and lengths", _test_sync)
	run_one.call("loader reports art/data timing drift", _test_drift_detected)
	run_one.call("bad attack data rejected by the sim", _test_validation)


static func _cum_hits(c: Dictionary) -> Array:
	var out: Array = []
	for f in c["hit_frames"]:
		var t := 0
		for i in int(f):
			t += int(c["durations_ticks"][i])
		out.append(t)
	return out


static func _total(c: Dictionary) -> int:
	var t := 0
	for d in c["durations_ticks"]:
		t += int(d)
	return t


func _test_sync() -> void:
	var demo: Dictionary = DemoUnits.cards()
	for id in IDS:
		var data := Loader.read_json(Loader.DATA_DIR + id + ".json")
		var art := Loader.read_json(Loader.art_path(data.get("art", id)))
		h.check(not art.is_empty(), "%s: no art unit.json" % id)
		for def in [h.data_cards([id])[id], demo[id]]:
			for name in data["attacks"]:
				var a: Dictionary = data["attacks"][name]
				var clips: Dictionary = art.get("clips", {}).get(a.get("clip", name), {})
				var checked := 0
				for facing in clips:
					if typeof(clips[facing]) != TYPE_DICTIONARY:
						continue
					var c: Dictionary = clips[facing]
					var loops: int = int(a.get("loops", 1))
					var want_hits: Array = []
					for k in loops:
						for t in _cum_hits(c):
							want_hits.append(t + k * _total(c))
					var art_hits: Array = c["hit_ticks"].map(func(v): return int(v))
					h.check(art_hits == _cum_hits(c), "%s %s/%s: art hit_ticks %s vs frames %s" % [id, name,
							facing, art_hits, _cum_hits(c)])
					var got: Dictionary = def["attacks"][name]
					h.check(got["hit_ticks"] == want_hits, "%s %s/%s: def hit ticks %s, art %s" % [id, name,
							facing, got["hit_ticks"], want_hits])
					h.check(got["total_ticks"] == _total(c) * loops, "%s %s/%s: total %d, art %d" % [id, name,
							facing, got["total_ticks"], _total(c) * loops])
					checked += 1
				if checked == 0:
					print("    UNVERIFIED: %s %s has no art clip (prototype timing)" % [id, name])
				for k in a.get("follow_up", []).size():
					_check_state(id, art, a["follow_up"][k], def["attacks"][name]["follow_up"][k])
			_check_walk(id, art, def)
			var ks: Dictionary = data.get("states", {}).get("knockback", {})
			var kc: Dictionary = art.get("clips", {}).get(ks.get("clip", "knockback"), {})
			for facing in kc:
				if typeof(kc[facing]) == TYPE_DICTIONARY:
					h.check(def["states"]["knockback"]["ticks"] == _total(kc[facing]),
							"%s knockback ticks %d, art %d" % [id, def["states"]["knockback"]["ticks"], _total(kc[facing])])
			if kc.is_empty():
				print("    UNVERIFIED: %s has no knockback clip (fallback %d ticks)" % [id,
						def["states"]["knockback"]["ticks"]])


func _check_state(id: String, art: Dictionary, spec: Dictionary, got: Dictionary) -> void:
	var clips: Dictionary = art.get("clips", {}).get(spec.get("clip", spec["state"]), {})
	for facing in clips:
		if typeof(clips[facing]) == TYPE_DICTIONARY:
			var want: int = _total(clips[facing]) + int(spec.get("hold_ticks", 0))
			h.check(got["ticks"] == want, "%s %s/%s ticks %d, art %d" % [id, spec["state"], facing,
					got["ticks"], want])


func _check_walk(id: String, art: Dictionary, def: Dictionary) -> void:
	var clips: Dictionary = art.get("clips", {}).get("walk", {})
	if clips.is_empty():
		h.check(def["walk_step"] == 1, "%s has no walk clip but walk_step %d" % [id, def["walk_step"]])
		print("    UNVERIFIED: %s has no walk clip (moves every tick, feet slide)" % id)
		return
	var step: int = int(art["walk_step_every_ticks"])
	h.check(def["walk_step"] == step, "%s walk_step %d, art %d" % [id, def["walk_step"], step])
	for facing in clips:
		if typeof(clips[facing]) == TYPE_DICTIONARY:
			for d in clips[facing]["durations_ticks"]:
				h.check(int(d) == step, "%s walk/%s frame of %d ticks, step %d" % [id, facing, d, step])
	var px_per_tick: float = def["step_fx"] * 24.0 / 256.0 / step
	var art_px: float = float(art["walk_speed_px_per_s"]) / int(art.get("ticks_per_second", 20))
	h.check(absf(px_per_tick - art_px) * step < 0.1, "%s walks %.3f px/tick, art %.3f" % [id, px_per_tick, art_px])


func _test_drift_detected() -> void:
	var data := Loader.read_json(Loader.DATA_DIR + "goblin_warrior.json")
	var art := Loader.read_json(Loader.art_path("goblin_warrior"))
	var clean := Loader.merge(data, art, 256, 24)
	h.check(clean["errors"].is_empty(), "clean merge has errors: %s" % [clean["errors"]])
	var art2 := art.duplicate(true)
	art2["clips"]["attack"]["ne"]["hit_ticks"] = [8.0]
	h.check(not Loader.merge(data, art2, 256, 24)["errors"].is_empty(), "edited art hit tick not reported")
	var art3 := art.duplicate(true)
	art3["clips"]["spin"]["sw"]["durations_ticks"][0] = 2.0
	h.check(not Loader.merge(data, art3, 256, 24)["errors"].is_empty(), "facing timing mismatch not reported")
	var data2 := data.duplicate(true)
	data2["attacks"]["attack"]["hit_ticks"] = [6]
	h.check(not Loader.merge(data2, art, 256, 24)["errors"].is_empty(), "data restating a wrong hit tick not reported")
	var data3 := data.duplicate(true)
	data3["attacks"]["attack"]["hit_ticks"] = [9]
	h.check(Loader.merge(data3, art, 256, 24)["errors"].is_empty(), "data restating the right hit tick reported")
	var sw_data := Loader.read_json(Loader.DATA_DIR + "swordsman.json")
	var sw_art := Loader.read_json(Loader.art_path("swordsman"))
	if not sw_art.is_empty():
		sw_art["attack_cycle"] = ["attack", "special"]
		h.check(not Loader.merge(sw_data, sw_art, 256, 24)["errors"].is_empty(), "attack_cycle drift not reported")

func _test_validation() -> void:
	var broken := {
		"hit_after_end": ["swordsman", "attack", {"hit_ticks": [99]}],
		"damage_count": ["swordsman", "special", {"damage": [1]}],
		"bad_state": ["goblin_warrior", "spin", {"follow_up": [{"state": "nap", "ticks": 3}]}],
	}
	for key in broken:
		var spec: Array = broken[key]
		var d: Dictionary = h.data_cards()[spec[0]].duplicate(true)
		for k in spec[2]:
			d["attacks"][spec[1]][k] = spec[2][k]
		var log: Array = []
		h.run_sim(h.cfg({"towers": [], "cards": {"bad": d}}), 1, [h.cmd(0, 0, "bad", 8, 16)], 2, h.collect(log))
		var rej: Array = h.of_type(log, "command_rejected")
		h.check(rej.size() == 1, "%s should be rejected: %s" % [key, rej])
	var cyc: Dictionary = h.data_cards()["swordsman"].duplicate(true)
	cyc["attack_cycle"] = ["attack", "nope"]
	var log2: Array = []
	h.run_sim(h.cfg({"towers": [], "cards": {"bad": cyc}}), 1, [h.cmd(0, 0, "bad", 8, 16)], 2, h.collect(log2))
	h.check(h.of_type(log2, "command_rejected").size() == 1, "unknown cycle name accepted")
