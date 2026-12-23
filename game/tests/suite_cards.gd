extends RefCounted
## The cards in the game: data against the approved numbers (docs/cards_draft.md)
## and every card rule of card_rules.gd in a running sim. Fights use an empty
## field without castles; the maps differ in bridges, never in card rules.

const Entity = preload("res://game/sim/sim_entity.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const CardDefLoader = preload("res://game/data/cards/card_def_loader.gd")
const MapPool = preload("res://game/match/map_pool.gd")
const UnitDefLoader = preload("res://game/data/units/unit_def_loader.gd")

## id: [cost, health, damage of the first attack]; approved 2026-12-23.
const APPROVED := {"swordsman": [3000, 600, 80], "wall_archer": [3000, 300, 60],
		"mace_knight": [5000, 1050, 100], "goblin_knifer": [2000, 160, 40],
		"goblin_warrior": [2000, 360, 60], "bone_ogre": [6000, 1160, 240],
		"watch_post": [4000, 0, 0], "firestorm": [2000, 0, 0], "pikeman": [2000, 340, 60]} # 0 = not printed

var h
var cards: Dictionary


func run(p_h, run_one: Callable) -> void:
	h = p_h
	cards = {}
	for id in CardDefLoader.ids():
		var r: Dictionary = CardDefLoader.load_card(id, SimConfig.TILE, Layout.TILE_PX)
		h.check(r["errors"].is_empty(), "%s: %s" % [id, r["errors"]])
		cards[id] = r["def"]
	run_one.call("card data matches the approved numbers", _test_data)
	run_one.call("bad card data is rejected", _test_bad_data)
	run_one.call("archer: 5 tiles, two arrows on every third attack", _test_archer)
	run_one.call("knight: taunt pulls enemies within 3 tiles", _test_taunt)
	run_one.call("knight: a fighting enemy turns after its attack", _test_taunt_mid_fight)
	run_one.call("knight: slam every third, with two humans every second", _test_rally)
	run_one.call("knight: slam reaches one tile around", _test_slam_area)
	run_one.call("knifer: two bodies, quick deploy", _test_knifer)
	run_one.call("ogre: damage left over hits the enemy behind", _test_pierce)
	run_one.call("post: stands still, shoots, gone after 35 s", _test_post)
	run_one.call("post: +20 for humans within 2 tiles only", _test_aura)
	run_one.call("pikeman: +30 next to another human", _test_formation)
	run_one.call("post: walked around, not stacked", _test_post_obstacle)
	run_one.call("firestorm: enemy units only, anywhere", _test_firestorm)
	run_one.call("card battle mirrored for both teams, same seed same result", _test_mirror)
	run_one.call("all cards work on every map", _test_maps)
	run_one.call("own units cross past any post at a bridge", _test_post_at_bridge)


func _cfg(extra: Dictionary = {}, over: Dictionary = {}) -> Dictionary:
	var c := cards.duplicate(true)
	for k in extra:
		c[k] = extra[k]
	var o := {"towers": [], "cards": c, "mana_start": 10000, "mana_regen_per_tick": 10000}
	for k in over:
		o[k] = over[k]
	return h.cfg(o)


func _with(id: String, changes: Dictionary) -> Dictionary:
	var d: Dictionary = cards[id].duplicate(true)
	for k in changes:
		d[k] = changes[k]
	return d


## Target that does nothing and stands still.
func _dummy(size: String = "medium", hp: int = 100000) -> Dictionary:
	return SimConfig.with_size({"hp": hp, "damage": 0, "cycle_ticks": 20, "windup_ticks": 5, "range": 0,
			"speed": 0, "spawn_delay_ticks": 1, "cost": 0}, size)


func _still(id: String) -> Dictionary:
	return _with(id, {"speed": 0, "step_fx": 0})


func _hits(log: Array, attacker: int) -> Array:
	return log.filter(func(e): return e["type"] == "hit" and e["attacker"] == attacker)


func _attacks(log: Array, id: int) -> Array:
	return log.filter(func(e): return e["type"] == "attack_start" and e["id"] == id) \
			.map(func(e): return e["attack"])


func _test_data() -> void:
	h.check(cards.size() == APPROVED.size(), "%d cards" % cards.size())
	for id in APPROVED:
		var d: Dictionary = cards[id]
		h.check(d["cost"] == APPROVED[id][0], "%s cost %s" % [id, d["cost"]])
		if APPROVED[id][1] > 0:
			h.check(d["hp"] == APPROVED[id][1], "%s hp %s" % [id, d["hp"]])
			var first: Dictionary = d["attacks"][d["attack_cycle"][0]]
			h.check(first["damage"][0] == APPROVED[id][2], "%s damage %s" % [id, first["damage"]])
	# The two units already in the game fight exactly as before.
	for id in ["swordsman", "goblin_warrior"]:
		var u: Dictionary = UnitDefLoader.load_unit(id, SimConfig.TILE, Layout.TILE_PX)["def"]
		for key in u:
			h.check(cards[id][key] == u[key], "%s: card changes %s" % [id, key])


func _test_bad_data() -> void:
	var bad := {"kind": {"kind": "trap"}, "keyword": {"keywords": ["flying"]}, "count": {"count": 3},
			"aura": {"aura": {"tribe": "human", "radius": 512}}, "tribe": {"aura": {"radius": 1, "damage": 1}},
			"rally": {"rally": {"tribe": "human", "count": 2, "radius": 512, "skip": 9}},
			"formation": {"formation": {"tribe": "human", "radius": 512}}, "no one": {"formation": {"radius": 1, "damage": 1}}, "spell": {"kind": "spell"}}
	for name in bad:
		var log: Array = []
		var sim = h.run_sim(_cfg({"bad": _with("swordsman", bad[name])}), 1, [h.cmd(0, 0, "bad", 3, 20)], 2, h.collect(log))
		h.check(h.of_type(log, "command_rejected").size() == 1 and sim.units().is_empty(), "%s accepted" % name)


## Deploys `units` [[team, card, x, y]] (ids 1, 2, ... in that order; a card
## with two bodies takes two ids), moves the first body of each to tile (x, y)
## while it is still deploying, then runs `ticks` more ticks into `log`.
func _fight(extra: Dictionary, units: Array, ticks: int, log: Array):
	var c := _cfg(extra)
	for id in c["cards"]:
		c["cards"][id]["cost"] = 0
	var sim = h.Sim.new(c, 1)
	for i in units.size():
		sim.queue_command(h.cmd(0, units[i][0], units[i][1], i * 2, 26 if units[i][0] == 0 else 1))
	sim.step()
	h.check(h.of_type(sim.last_events, "command_rejected").is_empty(), "fight setup: %s" % [sim.last_events])
	var id := 1
	for u in units:
		var e = sim.entity(id)
		e.pos = Vector2i(roundi(u[2] * SimConfig.TILE), roundi(u[3] * SimConfig.TILE))
		if e.building:
			e.rect = Rect2i(e.pos - Vector2i(e.radius, e.radius), Vector2i(e.radius, e.radius) * 2)
		id += e.def["count"]
	for i in ticks:
		sim.step()
		log.append_array(sim.last_events)
	return sim


func _test_archer() -> void:
	var log: Array = []
	_fight({"archer": _still("wall_archer"), "dummy": _dummy()},
			[[0, "archer", 3, 24], [1, "dummy", 3, 19]], 200, log)
	h.check(_attacks(log, 1).slice(0, 6) == ["attack", "attack", "double", "attack", "attack", "double"],
			"cycle %s" % [_attacks(log, 1)])
	var per := {"attack": 0, "double": 0}
	for e in _hits(log, 1).slice(0, 8):
		per[e["attack"]] += 1
		h.check(e["damage"] == 60, "arrow damage %d" % e["damage"])
	h.check(per == {"attack": 4, "double": 4}, "arrows %s" % per)
	log = []
	_fight({"archer": _still("wall_archer"), "dummy": _dummy()},
			[[0, "archer", 3, 24], [1, "dummy", 3, 18]], 100, log)
	h.check(_hits(log, 1).is_empty(), "shot at 6 tiles")


## The archer sees a dummy at 1.5 tiles and a knight farther off.
func _test_taunt() -> void:
	for case in [[2.9, 3], [3.2, 2]]: # knight's distance in tiles, expected target id
		var log: Array = []
		_fight({"archer": _still("wall_archer"), "dummy": _dummy(), "knight": _still("mace_knight")},
				[[0, "archer", 5, 22], [1, "dummy", 5, 20.4], [1, "knight", 5 + case[0], 22]], 60, log)
		var s: Array = log.filter(func(e): return e["type"] == "attack_start" and e["id"] == 1)
		h.check(not s.is_empty() and s[0]["target"] == case[1], "knight at %s: %s" % [case[0], s.slice(0, 1)])


## The knight walks up while the archer already shoots at a dummy.
func _test_taunt_mid_fight() -> void:
	var log: Array = []
	_fight({"archer": _still("wall_archer"), "dummy": _dummy()},
			[[0, "archer", 5, 22], [1, "dummy", 5, 20.4], [1, "mace_knight", 8.5, 18]], 200, log)
	var targets: Array = log.filter(func(e): return e["type"] == "attack_start" and e["id"] == 1) \
			.map(func(e): return e["target"])
	h.check(targets.size() > 3 and targets[0] == 2 and targets[-1] == 3, "targets %s" % [targets])
	var turn: int = targets.find(3)
	h.check(not targets.slice(turn).has(2), "went back to the dummy: %s" % [targets])
	h.check(log.filter(func(e): return e["type"] == "attack_cancel" and e["id"] == 1).is_empty(),
			"the running attack was cut off")


func _test_rally() -> void:
	var knight := _still("mace_knight")
	var third := ["attack", "attack", "slam", "attack", "attack", "slam"]
	var second := ["attack", "slam", "attack", "slam", "attack", "slam"]
	# allies next to the knight, expected cycle
	for case in [[["mate", 7, 24], ["mate", 3, 24], second], [["mate", 7, 24], ["mate", 2.9, 24], third],
			[["mate", 7, 24], ["other", 3, 24], third], [["mate", 7, 24], ["post", 3, 24], third]]:
		var log: Array = []
		_fight({"knight": knight, "dummy": _dummy(), "mate": _with("swordsman", {"speed": 0, "step_fx": 0, "attack_cycle": ["attack"], "range": 0}),
				"other": _still("goblin_knifer"), "post": cards["watch_post"]},
				[[0, "knight", 5, 24], [1, "dummy", 5, 22.3], [0] + case[0], [0] + case[1]], 230, log)
		h.check(_attacks(log, 1).slice(0, 6) == case[2], "%s: %s" % [case.slice(0, 2), _attacks(log, 1)])


func _test_slam_area() -> void:
	var knight := _still("mace_knight")
	knight["attack_cycle"] = ["slam"]
	knight.erase("rally")
	var log: Array = []
	_fight({"knight": knight, "dummy": _dummy()}, [[0, "knight", 8, 22], [1, "dummy", 8, 20.3],
			[1, "dummy", 10.4, 22], [1, "dummy", 5.4, 22]], 40, log)
	var struck: Array = _hits(log, 1).map(func(e): return e["target"])
	h.check(struck == [2, 3], "one tile from body to body is hit, more is not: %s" % [struck])


func _test_knifer() -> void:
	var log: Array = []
	var sim = h.run_sim(_cfg(), 1, [h.cmd(0, 0, "goblin_knifer", 3, 20)], 7, h.collect(log))
	var up: Array = h.of_type(log, "deployed")
	h.check(sim.units().size() == 2, "%d bodies" % sim.units().size())
	h.check(up.size() == 2 and up[0]["tick"] == 6 and up[1]["tick"] == 6, "deployed %s" % [up])
	h.check(sim.units()[0].pos.y == sim.units()[1].pos.y and sim.units()[0].lane == sim.units()[1].lane, "side by side")
	h.check(sim.mana_of(0) == 10000, "mana is paid once and refilled")
	var paid = h.run_sim(_cfg({}, {"mana_regen_per_tick": 0}), 1, [h.cmd(0, 0, "goblin_knifer", 3, 20)], 1)
	h.check(paid.mana_of(0) == 8000, "two bodies cost %d" % (10000 - paid.mana_of(0)))


func _test_pierce() -> void:
	var u := {"ogre": _still("bone_ogre"), "weak": _dummy("small", 100), "tough": _dummy("medium", 240), "back": _dummy("medium", 1000)}
	# front card, back position, damage the back one takes
	for case in [["weak", 5, 18.7, 140], ["weak", 5, 17.8, 0], ["weak", 5, 22.6, 0], ["tough", 5, 18.5, 0]]:
		var log: Array = []
		_fight(u, [[0, "ogre", 5, 21.8], [1, case[0], 5, 20.2], [1, "back", case[1], case[2]]], 40, log)
		var first: Array = _hits(log, 1).filter(func(e): return e.has("pierce"))
		var got: int = 0 if first.is_empty() else first[0]["damage"]
		h.check(got == case[3] and first.size() <= 1, "%s: left over %d" % [case, got])
	# Without the keyword nothing goes through.
	var plain: Dictionary = u["ogre"].duplicate(true)
	plain["keywords"] = []
	u["ogre"] = plain
	var log2: Array = []
	_fight(u, [[0, "ogre", 5, 21.8], [1, "weak", 5, 20.2], [1, "back", 5, 18.7]], 40, log2)
	h.check(_hits(log2, 1).filter(func(e): return e.has("pierce")).is_empty(), "pierce without the keyword")


func _test_post() -> void:
	var log: Array = []
	var sim = _fight({"dummy": _dummy()}, [[0, "watch_post", 5, 24], [1, "dummy", 5, 20]], 300, log)
	var shots := _hits(log, 1)
	h.check(shots.size() > 10 and shots[1]["tick"] - shots[0]["tick"] == 20, "one shot a second: %d" % shots.size())
	h.check(sim.entity(1).pos == Vector2i(5, 24) * SimConfig.TILE, "the post moved")
	log = []
	# Pushed by an enemy ogre and struck by knockback: stays where it is.
	sim = _fight({"slasher": _with("swordsman", {"attack_cycle": ["special"]})},
			[[0, "watch_post", 5, 24], [1, "slasher", 5, 22.5], [1, "bone_ogre", 6, 23]], 60, log)
	h.check(sim.entity(1) == null or sim.entity(1).pos == Vector2i(5, 24) * SimConfig.TILE, "the post was pushed")
	h.check(h.of_type(log, "state_change").filter(func(e): return e["id"] == 1 and e["state"] == "knockback").is_empty(),
			"the post was knocked back")
	log = []
	h.run_sim(_cfg(), 1, [h.cmd(0, 0, "watch_post", 5, 22)], 800, h.collect(log))
	var up: int = h.of_type(log, "deployed")[0]["tick"]
	var gone: Array = h.of_type(log, "death")
	h.check(gone.size() == 1 and gone[0]["tick"] - up == 700, "lifetime %s, up at %d" % [gone, up])
	h.check(h.of_type(log, "expired").size() == 1, "expired event")


func _test_aura() -> void:
	var foe := _dummy("large")
	var sword := _still("swordsman")
	# post position, own card, first hit
	for case in [[7, "sword", 100], [7.1, "sword", 80], [7, "gob", 40]]:
		var log: Array = []
		_fight({"sword": sword, "gob": _still("goblin_knifer"), "foe": foe},
				[[0, "watch_post", case[0], 24], [0, case[1], 5, 24], [1, "foe", 5, 22.1]], 40, log)
		var got := _hits(log, 2)
		h.check(not got.is_empty() and got[0]["damage"] == case[2], "%s: %s" % [case, got.slice(0, 1)])
	var log2: Array = []
	_fight({"sword": sword, "foe": foe}, [[0, "watch_post", 7, 24], [0, "sword", 5, 24], [1, "foe", 5, 22.1],
			[0, "watch_post", 3, 24]], 40, log2)
	h.check(_hits(log2, 2)[0]["damage"] == 100, "two posts add up")


## The bonus needs another own human within 2 tiles at the moment of the hit.
func _test_formation() -> void:
	var u := {"pike": _still("pikeman"), "mate": _with("swordsman", {"speed": 0, "step_fx": 0, "range": 0}),
			"gob": _still("goblin_knifer"), "foe": _dummy("large")}
	# neighbour: team, card, x; damage of every hit
	for case in [[[], 60], [[[0, "mate", 7]], 90], [[[0, "mate", 7.1]], 60], [[[0, "pike", 7]], 90],
			[[[0, "mate", 7], [0, "mate", 3]], 90], [[[0, "gob", 7]], 60], [[[1, "mate", 7]], 60],
			[[[0, "watch_post", 3]], 80], [[[0, "watch_post", 3], [0, "mate", 7]], 110]]:
		var log: Array = []
		var units: Array = [[0, "pike", 5, 24], [1, "foe", 5, 22.1]]
		for n in case[0]:
			units.append(n + [24])
		_fight(u, units, 80, log)
		var got: Array = _hits(log, 1).map(func(e): return e["damage"])
		h.check(got.size() >= 2 and got.all(func(d): return d == case[1]), "%s: %s" % [case, got])
	# The neighbour falls: the bonus ends with it.
	u["mate"] = _with("swordsman", {"speed": 0, "step_fx": 0, "range": 0, "hp": 100})
	var log2: Array = []
	_fight(u, [[0, "pike", 5, 24], [1, "foe", 5, 22.1], [0, "mate", 7, 24], [1, "bone_ogre", 7, 22]], 120, log2)
	var fell: Array = h.of_type(log2, "death").filter(func(e): return e["id"] == 3)
	var hits := _hits(log2, 1)
	h.check(fell.size() == 1 and hits.any(func(e): return e["tick"] > fell[0]["tick"]), "the neighbour falls mid-fight")
	for e in hits:
		h.check(e["damage"] == (90 if fell.is_empty() or e["tick"] <= fell[0]["tick"] else 60), "hit %s, neighbour fell %s" % [e, fell])


func _test_post_obstacle() -> void:
	# A swordsman whose straight way leads through its own post still gets by.
	var log: Array = []
	var sim = h.run_sim(_cfg(), 1, [], 1)
	h.check(sim.play_problem(0, "watch_post", 3, 20) == "", "free tile")
	sim.queue_command(h.cmd(1, 0, "watch_post", 3, 20))
	sim.step()
	h.check(sim.play_problem(0, "watch_post", 4, 20) == "occupied", "stacked posts")
	h.check(sim.play_problem(0, "watch_post", 5, 20) == "", "next to the post")
	h.check(sim.play_problem(0, "swordsman", 3, 20) == "", "units may stand up anywhere")
	h.check(sim.play_problem(0, "watch_post", 3, 5) == "bad_tile", "post on the enemy half")
	var c: Dictionary = h.cfg({"cards": cards, "mana_start": 10000, "mana_regen_per_tick": 10000})
	sim = h.Sim.new(c, 1)
	var x: int = sim.arena.bridge_center_x(0) / SimConfig.TILE
	sim.queue_commands([h.cmd(0, 0, "watch_post", x, 19), h.cmd(0, 0, "swordsman", x, 21)])
	for i in 400:
		sim.step()
		log.append_array(sim.last_events)
	var u = sim.entity(sim.config["towers"].size() + 2)
	h.check(u == null or u.pos.y < 16 * SimConfig.TILE, "stuck behind the post at %s" % [u.pos if u != null else "-"])


func _test_firestorm() -> void:
	var log: Array = []
	var c: Dictionary = h.cfg({"cards": _cfg({"dummy": _dummy()})["cards"], "mana_start": 10000, "mana_regen_per_tick": 10000})
	var sim = h.Sim.new(c, 1)
	var n: int = c["towers"].size()
	# Enemy half: on the circle, inside, too far; an enemy post; an own unit is far away.
	sim.queue_commands([h.cmd(0, 1, "dummy", 9, 8), h.cmd(0, 1, "dummy", 10, 9), h.cmd(0, 1, "dummy", 12, 9),
			h.cmd(0, 1, "watch_post", 9, 11), h.cmd(30, 0, "firestorm", 9, 10)])
	for i in 31:
		sim.step()
		log.append_array(sim.last_events)
	h.check(sim.config["cards"]["firestorm"]["spell"]["radius"] == 2 * SimConfig.TILE, "two tiles wide each way")
	var struck: Array = _hits(log, 0)
	h.check(struck.map(func(e): return e["target"] - n) == [1, 2], "struck %s" % [struck])
	h.check(struck.all(func(e): return e["damage"] == 100 and e["tick"] == 30), "damage %s" % [struck])
	h.check(h.of_type(log, "spell").size() == 1 and sim.units().size() == 4, "a spell leaves no body")
	# On top of an enemy castle: the castle is not hit.
	var keep = sim.towers().filter(func(t): return t.team == 1)[0]
	var hp: int = keep.hp
	sim.queue_command(h.cmd(sim.tick, 0, "firestorm", keep.pos.x / SimConfig.TILE, keep.pos.y / SimConfig.TILE))
	sim.step()
	h.check(h.of_type(sim.last_events, "spell").size() == 1 and keep.hp == hp, "castle hit by a spell")
	# Own units are safe.
	log = []
	h.run_sim(_cfg({"dummy": _dummy()}), 1, [h.cmd(0, 0, "dummy", 3, 20), h.cmd(5, 0, "firestorm", 3, 20)], 8, h.collect(log))
	h.check(_hits(log, 0).is_empty(), "own unit hit")


## Both decks play all 8 cards at once on maps with 1, 2 and 3 bridges.
func _test_mirror() -> void:
	for bridges in [[[8, 11]], [[2, 4], [15, 17]], [[2, 4], [8, 10], [15, 17]]]:
		var c: Dictionary = h.cfg({"cards": cards, "bridge_cols": bridges, "mana_start": 10000, "mana_regen_per_tick": 10000})
		var rows: int = c["arena_rows"]
		var mine: Array = []
		var ids: Array = APPROVED.keys()
		for i in ids.size():
			var spell: bool = ids[i] == "firestorm"
			mine.append(h.cmd(i * 25, 0, ids[i], 2 + (i * 5) % 14, 10 if spell else 19 if ids[i] == "watch_post" else 15 + i % 4))
		var hashes: Array = []
		var results: Array = []
		for swap in [false, false, true]:
			var cmds: Array = []
			for k in mine:
				cmds.append(h.mirror_cmd(k, rows) if swap else k)
			var log: Array = []
			var sim = h.run_sim(c, 5, cmds, 900, h.collect(log))
			hashes.append(sim.state_hash())
			results.append(log.filter(func(e): return e["type"] in ["hit", "death", "spawn"]) \
					.map(func(e): return [e["tick"], e["type"], e.get("damage", 0), e.get("card_id", "")]))
			h.check(h.of_type(log, "command_rejected").is_empty(), "rejected %s" % [h.of_type(log, "command_rejected")])
		h.check(hashes[0] == hashes[1], "%d bridges: same seed, different result" % bridges.size())
		h.check(results[0] == results[2] and results[0].size() > 20, "%d bridges: not mirrored (%d, %d events)" % [
				bridges.size(), results[0].size(), results[2].size()])


## Both teams keep playing the whole deck on each map of the game.
func _test_maps() -> void:
	for map in MapPool.IDS:
		var o: Dictionary = MapPool.overrides(map)
		o["cards"] = cards
		o["mana_regen_per_tick"] = 10000
		var c: Dictionary = h.cfg(o)
		var hashes: Array = []
		for k in 2:
			var sim = h.Sim.new(c, 9)
			var spots: Array = [[], []]
			for team in 2:
				for ty in c["arena_rows"]:
					for tx in c["arena_cols"]:
						if sim.arena.is_deploy_tile(team, tx, ty):
							spots[team].append(Vector2i(tx, ty))
			var refused := 0
			for t in 1200:
				if t % 40 == 0:
					for team in 2:
						var id: String = APPROVED.keys()[(t / 40 + team * 3) % APPROVED.size()]
						var at: Vector2i = spots[team][(t * 7 + team * 31) % spots[team].size()]
						if id == "firestorm":
							at = spots[1 - team][(t * 5) % spots[1 - team].size()]
						for k2 in spots[team].size(): # not in front of a narrow bridge
							if sim.play_problem(team, id, at.x, at.y) != "bridge":
								break
							at = spots[team][(spots[team].find(at) + 1) % spots[team].size()]
						if sim.play_problem(team, id, at.x, at.y) == "":
							sim.queue_command(h.cmd(t, team, id, at.x, at.y))
						elif sim.winner() == -1:
							refused += 1
				sim.step()
				for u in sim.units():
					if not sim.arena.is_walkable(u.pos.x, u.pos.y):
						h.check(false, "%s: %s in the river at tick %d" % [map, u.card_id, t])
			hashes.append(sim.state_hash())
			h.check(refused <= 1, "%s: %d plays refused" % [map, refused])
		h.check(hashes[0] == hashes[1], "%s: same seed, different result" % map)


## Wherever a post may stand near a bridge, its own units still cross, dry.
func _test_post_at_bridge() -> void:
	for map in MapPool.IDS:
		var o: Dictionary = MapPool.overrides(map)
		o["cards"] = cards
		o["mana_regen_per_tick"] = 10000
		var c: Dictionary = h.cfg(o)
		var arena = h.Sim.new(c, 9).arena
		var row: int = arena.river_bottom / arena.tile
		for lane in arena.bridge_count():
			var x: int = arena.bridge_center_x(lane) / arena.tile
			if arena.bridge_rect(lane).size.x <= 3 * arena.tile:
				h.check(h.Sim.new(c, 9).play_problem(0, "watch_post", x, row) == "bridge", "%s: bridge %d kept free" % [map, lane])
			for dx in [-2, -1, 0, 1, 2]:
				for y in [row, row + 1, row + 2]:
					for id in ["swordsman", "bone_ogre"]:
						_cross(c, map, lane, Vector2i(x + dx, y), id)


func _cross(c: Dictionary, map: String, lane: int, post: Vector2i, id: String) -> void:
	var sim = h.Sim.new(c, 9)
	if sim.play_problem(0, "watch_post", post.x, post.y) != "":
		return
	var start := Vector2i(-1, -1) # nearest free tile further back on the same road
	for y in range(post.y + 2, sim.arena.rows):
		if start.x < 0 and sim.arena.is_deploy_tile(0, post.x, y):
			start = Vector2i(post.x, y)
	if start.x < 0 or sim.arena.lane_of(sim.arena.tile_center(start.x, 0).x) != lane:
		return
	sim.queue_command(h.cmd(0, 0, "watch_post", post.x, post.y))
	sim.queue_command(h.cmd(1, 0, id, start.x, start.y))
	var top: int = sim.arena.height()
	for t in 600:
		sim.step()
		for u in sim.units():
			if u.card_id == id:
				top = mini(top, u.pos.y)
				if not sim.arena.is_walkable(u.pos.x, u.pos.y):
					h.check(false, "%s: %s in the river" % [map, id])
		if top <= sim.arena.river_top:
			break
	if top > sim.arena.river_top and not _way_exists(c, lane, post, start, id):
		return # shut in between post, tower and arena edge: too wide a body for any gap
	h.check(top <= sim.arena.river_top, "%s: %s from %s crosses bridge %d past a post at %s (got to %d)" % [map, id, start, lane, post, top])


## Flood fill on a 32-unit grid: can a body of this size get across
## on the bridge of its own lane at all?
func _way_exists(c: Dictionary, lane: int, post: Vector2i, start: Vector2i, id: String) -> bool:
	var sim = h.Sim.new(c, 9)
	sim.queue_command(h.cmd(0, 0, "watch_post", post.x, post.y))
	sim.step()
	var radius: int = sim.config["cards"][id]["radius"]
	var zones: Array = []
	for e in sim.entities:
		if e.is_tower() or e.building:
			zones.append(e.rect.grow(radius - 1))
	var from: Vector2i = sim.arena.tile_center(start.x, start.y)
	var seen := {}
	var open: Array = []
	# A wide body is placed partly inside a wall and pushed out first: begin at
	# the free spots nearest to its tile.
	for ring in range(0, 13):
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				var q := from + Vector2i(dx, dy) * 32
				if maxi(absi(dx), absi(dy)) == ring and q.x >= radius and q.x <= sim.arena.width() - radius \
						and sim.arena.is_walkable(q.x, q.y) and not zones.any(func(z): return z.has_point(q)):
					seen[q] = true
					open.append(q)
		if not open.is_empty():
			break
	while not open.is_empty():
		var p: Vector2i = open.pop_back()
		if p.y <= sim.arena.river_top:
			return true
		for d in [Vector2i(0, -32), Vector2i(32, 0), Vector2i(-32, 0), Vector2i(0, 32)]:
			var q: Vector2i = p + d
			if seen.has(q) or q.x < radius or q.x > sim.arena.width() - radius \
					or q.y > sim.arena.height() - radius or not sim.arena.is_walkable(q.x, q.y) \
					or not sim.arena.bridge_at(q.x, q.y) in [-1, lane]:
				continue
			seen[q] = true
			if not zones.any(func(z): return z.has_point(q)):
				open.append(q)
	return false
