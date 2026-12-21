extends RefCounted
## Builds sim unit defs (plain Dictionaries) from game/data/units/<id>.json
## plus the art package game/art/units/<art>/unit.json. Lives outside the
## sim; the sim only ever sees the merged Dictionary.
##
## All TIMING comes from the art, so art and sim cannot drift:
##   attack total_ticks = clip total_ticks x loops
##   attack hit_ticks   = the clip's hit_ticks, repeated for every loop
##   follow-up / knockback state ticks = clip total_ticks (+ hold_ticks)
##   walk_step = walk_step_every_ticks, step_fx from walk_speed_px_per_s
## A data file may not contain timing keys; if it does they must equal the
## art's or the unit is reported as an error. A clip missing from the art
## falls back to the data file's "prototype" block (reported as such), then
## to fallback_ticks (states) or the legacy speed (walk).
## Distances in the data are in screen px; converted with the tile scales
## the caller passes in (fx per tile from the sim, px per tile from the view).

const DATA_DIR := "res://game/data/units/"
const ART_DIR := "res://game/art/units/"
const TIMING_KEYS := ["total_ticks", "hit_ticks"]


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func art_path(art_id: String) -> String:
	return ART_DIR + art_id + "/unit.json"


## {"def": Dictionary, "errors": [String], "sources": {clip: "art"|"prototype"|"fallback"}}
static func load_unit(id: String, fx_per_tile: int, px_per_tile: int) -> Dictionary:
	var data := read_json(DATA_DIR + id + ".json")
	if data.is_empty():
		return {"def": {}, "errors": ["no data file for %s" % id], "sources": {}}
	return merge(data, read_json(art_path(data.get("art", id))), fx_per_tile, px_per_tile)


## Pure merge (tests feed it edited copies of the art).
static func merge(data: Dictionary, art: Dictionary, fx_per_tile: int, px_per_tile: int) -> Dictionary:
	var out := {"def": {}, "errors": [], "sources": {}}
	var ctx := {"data": data, "art": art, "out": out}
	var tps: int = art.get("ticks_per_second", 20)
	var d := {}
	for key in ["hp", "range", "size_class", "cost", "spawn_delay_ticks", "speed"]:
		if data.has(key):
			d[key] = int(data[key])
	d["size_class"] = str(data.get("size_class", "medium"))
	d["attack_cycle"] = data["attack_cycle"].duplicate()
	var art_cycle = art.get("attack_cycle")
	if art_cycle != null and art_cycle != data["attack_cycle"]:
		out["errors"].append("attack_cycle %s differs from the art's %s" % [data["attack_cycle"], art_cycle])
	d["attacks"] = {}
	for name in data["attacks"]:
		d["attacks"][name] = _attack(ctx, name, data["attacks"][name], fx_per_tile, px_per_tile)
	_walk(ctx, d, tps, fx_per_tile, px_per_tile)
	var kb: Dictionary = data.get("knockback", {})
	d["knockback"] = {"distance": _px_to_fx(kb.get("distance_px", 0), fx_per_tile, px_per_tile),
			"ticks": int(kb.get("ticks", 1))}
	var ks: Dictionary = data.get("states", {}).get("knockback", {})
	var kt := clip_timing(ctx, ks.get("clip", "knockback"))
	d["states"] = {"knockback": {"ticks": kt["total"] if not kt.is_empty() else int(ks.get("fallback_ticks", 10)),
			"then": _sequence(ctx, ks.get("then", []))}}
	out["def"] = d
	return out


## Timing of one clip: {durations, total, hit_ticks, loop}; {} when missing.
## Every facing of the art must agree; hit_ticks must match hit_frames.
static func clip_timing(ctx: Dictionary, clip: String) -> Dictionary:
	var out: Dictionary = ctx["out"]
	var entry = ctx["art"].get("clips", {}).get(clip)
	if typeof(entry) == TYPE_DICTIONARY:
		var first := {}
		for facing in entry:
			if typeof(entry[facing]) != TYPE_DICTIONARY:
				continue # e.g. "note"
			var t := _timing_of(entry[facing])
			if first.is_empty():
				first = t
			elif t != first:
				out["errors"].append("%s: facing %s timing differs from the other facing" % [clip, facing])
			var by_frames := _hit_ticks_from_frames(entry[facing])
			if by_frames != t["hit_ticks"]:
				out["errors"].append("%s/%s: hit_ticks %s do not match hit_frames (%s)" % [clip, facing,
						t["hit_ticks"], by_frames])
		if not first.is_empty():
			out["sources"][clip] = "art"
			return first
	var proto = ctx["data"].get("prototype", {}).get("clips", {}).get(clip)
	if typeof(proto) == TYPE_DICTIONARY:
		var p: Dictionary = proto.duplicate()
		p["hit_ticks"] = _hit_ticks_from_frames(p)
		out["sources"][clip] = "prototype"
		return _timing_of(p)
	out["sources"][clip] = "fallback"
	return {}


static func _timing_of(c: Dictionary) -> Dictionary:
	var durs: Array = []
	for v in c.get("durations_ticks", []):
		durs.append(int(v))
	var total := 0
	for v in durs:
		total += v
	var hits: Array = []
	for v in c.get("hit_ticks", []):
		hits.append(int(v))
	return {"durations": durs, "total": total, "hit_ticks": hits, "loop": bool(c.get("loop", false))}


static func _hit_ticks_from_frames(c: Dictionary) -> Array:
	var out: Array = []
	var durs: Array = c.get("durations_ticks", [])
	for f in c.get("hit_frames", []):
		var t := 0
		for i in int(f):
			t += int(durs[i])
		out.append(t)
	return out


static func _attack(ctx: Dictionary, name: String, a: Dictionary, fx_tile: int, px_tile: int) -> Dictionary:
	var clip: String = a.get("clip", name)
	var t := clip_timing(ctx, clip)
	var loops: int = int(a.get("loops", 1))
	var out := {"clip": clip, "loops": loops, "total_ticks": 0, "hit_ticks": [], "damage": [],
			"heavy_hits": [], "area_radius": _px_to_fx(a.get("area_radius_px", 0), fx_tile, px_tile),
			"drift": _px_to_fx(a.get("drift_px_per_tick", 0), fx_tile, px_tile),
			"follow_up": _sequence(ctx, a.get("follow_up", [])), "armor": bool(a.get("armor", false))}
	if t.is_empty():
		ctx["out"]["errors"].append("attack %s: clip %s has no timing (art or prototype)" % [name, clip])
		return out
	out["total_ticks"] = t["total"] * loops
	for k in loops:
		for h in t["hit_ticks"]:
			out["hit_ticks"].append(h + k * t["total"])
	for key in TIMING_KEYS: # data may restate timing only if it equals the art
		if a.has(key):
			var got = a[key].map(func(v): return int(v)) if typeof(a[key]) == TYPE_ARRAY else int(a[key])
			if got != out[key]:
				ctx["out"]["errors"].append("attack %s: data %s %s differs from the art's %s" % [name,
						key, got, out[key]])
	var n: int = out["hit_ticks"].size()
	var dmg = a.get("damage", 0)
	for i in n:
		out["damage"].append(int(dmg[i % dmg.size()]) if typeof(dmg) == TYPE_ARRAY else int(dmg))
	for i in a.get("heavy_hits", []):
		out["heavy_hits"].append(int(i))
	return out


static func _sequence(ctx: Dictionary, seq: Array) -> Array:
	var out: Array = []
	for s in seq:
		var t := clip_timing(ctx, s.get("clip", s["state"]))
		var ticks: int = (t["total"] if not t.is_empty() else int(s.get("fallback_ticks", 10)))
		var e := {"state": s["state"], "clip": s.get("clip", s["state"]),
				"ticks": ticks + int(s.get("hold_ticks", 0))}
		if s.has("damage_taken_pct"):
			e["damage_taken_pct"] = int(s["damage_taken_pct"])
		out.append(e)
	return out


static func _walk(ctx: Dictionary, d: Dictionary, tps: int, fx_tile: int, px_tile: int) -> void:
	var clip: String = ctx["data"].get("walk", {}).get("clip", "walk")
	var t := clip_timing(ctx, clip)
	var src: Dictionary = ctx["art"] if ctx["out"]["sources"].get(clip) == "art" \
			else ctx["data"].get("prototype", {})
	if t.is_empty() or not src.has("walk_speed_px_per_s"):
		d["walk_step"] = 1
		d["step_fx"] = d.get("speed", 0)
		return
	var step: int = int(src.get("walk_step_every_ticks", 1))
	for v in t["durations"]:
		if v != step:
			ctx["out"]["errors"].append("walk: frame of %d ticks but walk_step_every_ticks %d" % [v, step])
			break
	var px_per_s: float = float(src["walk_speed_px_per_s"])
	d["walk_step"] = step
	d["step_fx"] = roundi(px_per_s * fx_tile / px_tile * step / tps)
	d["speed"] = maxi(1, roundi(float(d["step_fx"]) / step))


static func _px_to_fx(px, fx_tile: int, px_tile: int) -> int:
	return roundi(float(px) * fx_tile / px_tile)
