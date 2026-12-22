extends RefCounted
## Collision / separation: stacking, bridge funnel, determinism, mirror.

const SimConfig = preload("res://game/sim/sim_config.gd")
const Separation = preload("res://game/sim/separation.gd")

const TOLERANCE := 8 # fixed-point units (1/32 tile) of leftover overlap
const SETTLE_TICKS := 20
const CROWD_TICKS := 200 # the densest part of the crowd scenario (GDScript is slow)

var h


func run(p_h, run_one: Callable) -> void:
	h = p_h
	run_one.call("stacked units separate within %d ticks" % SETTLE_TICKS, _test_stack)
	run_one.call("anchored attacker not pushed by allies", _test_anchor)
	run_one.call("8 units funnel over a 3-tile bridge, no water", _test_funnel)
	run_one.call("crowded replays identical x100", _test_crowd_determinism)
	run_one.call("mirrored battle symmetric for both teams", _test_mirror)


func _sized(base: Dictionary, size_class: String, extra: Dictionary = {}) -> Dictionary:
	var d := SimConfig.with_size(base, size_class)
	for k in extra:
		d[k] = extra[k]
	return d


func _stack_cards() -> Dictionary:
	var still := {"spawn_delay_ticks": 1000, "cost": 0} # never leaves deploying
	return {
		"s": _sized(h.GOBLIN, "small", still), "m": _sized(h.SWORDSMAN, "medium", still),
		"l": _sized(h.SWORDSMAN, "large", still), "x": _sized(h.SWORDSMAN, "huge", still)}


func _test_stack() -> void:
	var kinds := ["s", "s", "m", "m", "m", "l", "x", "s", "s", "m"]
	for tile in [Vector2i(9, 18), Vector2i(0, 27), Vector2i(8, 15)]: # open, corner, river bank
		var cmds: Array = []
		for k in kinds:
			cmds.append(h.cmd(0, 0, k, tile.x, tile.y))
		var settled := [-1]
		var bad_ground: Array = []
		var watch := func(sim):
			for u in sim.units():
				if not sim.arena.is_walkable(u.pos.x, u.pos.y):
					bad_ground.append(u.id)
			if settled[0] < 0 and Separation.max_overlap(sim.units()) <= TOLERANCE:
				settled[0] = sim.tick
		var sim = h.run_sim(h.cfg({"cards": _stack_cards(), "mana_start": 0}), 3, cmds, 60, watch)
		h.check(sim.units().size() == kinds.size(), "all %d units should spawn" % kinds.size())
		h.check(settled[0] >= 0 and settled[0] <= SETTLE_TICKS,
				"stack at %s settled at tick %d" % [tile, settled[0]])
		h.check(Separation.max_overlap(sim.units()) <= TOLERANCE,
				"overlap %d after 60 ticks at %s" % [Separation.max_overlap(sim.units()), tile])
		h.check(bad_ground.is_empty(), "units pushed off walkable ground at %s" % tile)
		print("    %s: %d units settled by tick %d" % [tile, kinds.size(), settled[0]])


## A unit winding up an attack is not shoved by a heavier ally, but an
## equal-mass enemy still moves it.
func _test_anchor() -> void:
	var post: Dictionary = _sized(h.SWORDSMAN, "small", {"speed": 0, "spawn_delay_ticks": 1,
			"range": 2000, "windup_ticks": 200, "cycle_ticks": 200, "cost": 0})
	var bully: Dictionary = _sized(h.SWORDSMAN, "huge", {"speed": 0, "spawn_delay_ticks": 1,
			"damage": 0, "cost": 0})
	var cfg: Dictionary = h.cfg({"towers": [], "cards": {"post": post, "bully": bully}})
	# post (id 1) attacks the enemy post far away; the bully lands on it.
	var cmds := [h.cmd(0, 0, "post", 9, 16), h.cmd(0, 1, "post", 9, 12), h.cmd(5, 0, "bully", 9, 16)]
	var sim = h.run_sim(cfg, 1, cmds, 30)
	var post_u = sim.entity(1)
	h.check(post_u.phase != 0, "post should be mid-attack")
	h.check(post_u.pos == sim.arena.tile_center(9, 16), "anchored post moved to %s" % post_u.pos)
	h.check(Separation.max_overlap(sim.units()) <= TOLERANCE, "bully should step off the post")


func _test_funnel() -> void:
	# Clear the far tower so its queue cannot block the 3-tile bridge.
	var walker: Dictionary = _sized(h.SWORDSMAN, "medium", {"hp": 100000, "damage": 100,
			"cost": 0, "spawn_delay_ticks": 1})
	var cfg: Dictionary = h.cfg({"cards": {"w": walker}, "mana_start": 0})
	var cmds: Array = []
	for i in 8: # a 4x2 block on the bottom bank, all on lane 0
		cmds.append(h.cmd(i / 2, 0, "w", 1 + i % 4, 16 + i / 4))
	var wet: Array = []
	var crossed := {}
	var a = null
	var watch := func(sim):
		for u in sim.units():
			if not sim.arena.is_walkable(u.pos.x, u.pos.y):
				wet.append([sim.tick, u.id, u.pos])
			var b: int = sim.arena.bridge_at(u.pos.x, u.pos.y)
			if b >= 0 and (u.pos.x - u.radius < sim.arena.bridge_x0[b] - 64 \
					or u.pos.x + u.radius > sim.arena.bridge_x1[b] + 64):
				wet.append([sim.tick, u.id, "body over water", u.pos])
			if u.pos.y < sim.arena.river_top and not crossed.has(u.id):
				crossed[u.id] = sim.tick
	var sim = h.run_sim(cfg, 11, cmds, 500, watch)
	h.check(sim.units().size() == 8, "8 walkers expected, got %d" % sim.units().size())
	h.check(wet.is_empty(), "walkers in the water: %s" % [wet.slice(0, 4)])
	h.check(crossed.size() == 8, "only %d of 8 crossed the bridge" % crossed.size())
	print("    crossed: %s" % [crossed.values()])


func _crowd_cmds() -> Array:
	var cmds: Array = []
	for i in 10:
		cmds.append(h.cmd(i * 7, 0, "swordsman" if i % 3 == 0 else "goblin", 2 + i % 3, 16 + i % 2))
		cmds.append(h.cmd(i * 7 + 3, 1, "goblin" if i % 3 == 0 else "swordsman", 3 + i % 3, 11 - i % 2))
	return cmds


func _test_crowd_determinism() -> void:
	var cfg: Dictionary = h.cfg({"mana_start": 10000, "mana_regen_per_tick": 10000})
	var cmds := _crowd_cmds()
	var base: int = h.run_sim(cfg, 77, cmds, CROWD_TICKS).state_hash()
	var same := 0
	for i in 100:
		if h.run_sim(cfg, 77, cmds, CROWD_TICKS).state_hash() == base:
			same += 1
	h.check(same == 100, "crowded replay hash differed in %d of 100 runs" % (100 - same))


## Scenario B = scenario A with teams swapped and rows reflected. Every tick,
## unit i of A must be unit i of B reflected (same hp, x, H - y).
func _test_mirror() -> void:
	var cfg: Dictionary = h.cfg({"mana_start": 10000, "mana_regen_per_tick": 10000})
	var rows: int = cfg["arena_rows"]
	var cmds_a := _crowd_cmds()
	var cmds_b: Array = []
	for c in cmds_a:
		cmds_b.append(h.mirror_cmd(c, rows))
	var sim_a = h.Sim.new(cfg, 5)
	var sim_b = h.Sim.new(cfg, 5)
	sim_a.queue_commands(cmds_a)
	sim_b.queue_commands(cmds_b)
	var height: int = sim_a.arena.height()
	var bad: Array = []
	var max_units := 0
	for t in 900:
		sim_a.step()
		sim_b.step()
		var ua: Array = sim_a.units()
		var ub: Array = sim_b.units()
		max_units = maxi(max_units, ua.size())
		if ua.size() != ub.size():
			bad.append([t, "count", ua.size(), ub.size()])
			break
		for i in ua.size():
			var a = ua[i]
			var b = ub[i]
			if a.id != b.id or a.team != 1 - b.team or a.hp != b.hp \
					or a.pos.x != b.pos.x or a.pos.y != height - b.pos.y:
				bad.append([t, a.id, a.pos, a.hp, b.pos, b.hp])
		if not bad.is_empty():
			break
	h.check(bad.is_empty(), "mirror diverged: %s" % [bad.slice(0, 3)])
	h.check(max_units >= 8, "mirror scenario too small (%d units)" % max_units)
	var ta: Array = sim_a.towers()
	var tb: Array = sim_b.towers()
	var hp_a := [0, 0]
	var hp_b := [0, 0]
	for e in ta:
		hp_a[e.team] += e.hp
	for e in tb:
		hp_b[e.team] += e.hp
	h.check(hp_a[0] == hp_b[1] and hp_a[1] == hp_b[0], "tower hp not mirrored: %s vs %s" % [hp_a, hp_b])
	print("    mirrored 900 ticks, up to %d units, tower hp %s" % [max_units, hp_a])
