extends RefCounted
## Deterministic battle simulation. 20 Hz fixed tick; step() = one tick.
## Integer-only state. Never touches the scene tree, rendering or clocks:
## a view reads `last_events` or connects to `tick_finished`.
##
## Commands: {tick, team, card_id, tile_x, tile_y} with 0-based tile indices.
## A command is applied at the start of its tick, in the order it was queued.
##
## Tick order: deploy timers -> commands -> mana regen -> units act in id
## order (combat, else move) -> queued hits applied -> deaths -> bridges.

signal tick_finished(tick: int, events: Array)

const SimConfig = preload("sim_config.gd")
const SimRng = preload("sim_rng.gd")
const Arena = preload("arena.gd")
const Entity = preload("sim_entity.gd")
const Combat = preload("combat.gd")
const BridgeControl = preload("bridge_control.gd")
const ManaPool = preload("mana_pool.gd")
const StateHasher = preload("state_hasher.gd")

var config: Dictionary
var tick: int = 0
var rng
var arena
var combat
var bridges
var mana
var entities: Array = [] # towers then units, ascending id, dead removed
var by_id: Dictionary = {}
var next_id: int = 1
var last_events: Array = []
var history_hash: int = StateHasher.OFFSET # rolling digest of every event so far
var _pending: Array = [] # queued commands, insertion order


func _init(p_config: Dictionary, seed_value: int) -> void:
	config = p_config.duplicate(true)
	rng = SimRng.new(seed_value)
	arena = Arena.new(config)
	combat = Combat.new(config)
	bridges = BridgeControl.new(config, arena.bridge_count())
	mana = ManaPool.new(config)
	for data in config["towers"]:
		_add(Entity.make_tower(next_id, data))


# --- public API -------------------------------------------------------------

func queue_command(cmd: Dictionary) -> void:
	_pending.append(cmd.duplicate())


func queue_commands(cmds: Array) -> void:
	for c in cmds:
		queue_command(c)


func step() -> void:
	var events: Array = []
	_tick_deploys(events) # before commands: a unit spawned on tick T acts on T + delay
	_apply_commands(events)
	for team in 2:
		mana.regen_tick(team, bridges.owned_count(team))
	var hits: Array = []
	for e in entities.duplicate():
		if e.kind == Entity.Kind.UNIT and e.is_active():
			if combat.tick_unit(e, entities, by_id, tick, hits, events):
				_move(e)
	_apply_hits(hits, events)
	_remove_dead(events)
	bridges.update(_bridge_presence(), tick, events)
	last_events = events
	var hh = StateHasher.new(history_hash)
	hh.add_int(tick)
	for ev in events:
		hh.add_event(ev)
	history_hash = hh.value
	tick_finished.emit(tick, events)
	tick += 1


func bridge_owner(i: int) -> int:
	return bridges.owner[i]


func mana_of(team: int) -> int:
	return mana.mana[team]


func units() -> Array:
	return entities.filter(func(e): return e.kind == Entity.Kind.UNIT)


func towers() -> Array:
	return entities.filter(func(e): return e.kind == Entity.Kind.TOWER)


func entity(id: int):
	return by_id.get(id)


## Deterministic 32-bit hash of the full match state, including the rolling
## event digest, so two matches whose boards converge still hash differently
## if anything happened differently on the way.
func state_hash() -> int:
	var h = StateHasher.new()
	h.add_int(tick)
	h.add_int(history_hash)
	h.add_int(next_id)
	h.add_int(rng.state)
	h.add_ints(mana.mana)
	h.add_ints(bridges.hash_words())
	h.add_int(entities.size())
	for e in entities:
		h.add_ints(e.hash_words())
		h.add_string(e.card_id)
	h.add_int(_pending.size())
	for c in _pending:
		h.add_ints([c["tick"], c["team"], c["tile_x"], c["tile_y"]])
		h.add_string(c["card_id"])
	return h.value


# --- tick phases --------------------------------------------------------------

func _apply_commands(events: Array) -> void:
	var keep: Array = []
	for c in _pending:
		if c["tick"] > tick:
			keep.append(c)
		elif c["tick"] < tick:
			_reject(c, "late", events)
		else:
			_apply_command(c, events)
	_pending = keep


func _apply_command(c: Dictionary, events: Array) -> void:
	var team: int = c["team"]
	var cards: Dictionary = config["cards"]
	if team < 0 or team > 1 or not cards.has(c["card_id"]):
		_reject(c, "unknown_card_or_team", events)
		return
	var def: Dictionary = cards[c["card_id"]]
	var problem: String = SimConfig.validate_unit_def(def)
	if problem != "":
		_reject(c, problem, events)
		return
	if not arena.is_deploy_tile(team, c["tile_x"], c["tile_y"]):
		_reject(c, "bad_tile", events)
		return
	var cost: int = def.get("cost", 0)
	if not mana.can_spend(team, cost):
		_reject(c, "no_mana", events)
		return
	mana.spend(team, cost)
	var pos: Vector2i = arena.tile_center(c["tile_x"], c["tile_y"])
	var delay: int = def.get("spawn_delay_ticks", config["default_spawn_delay_ticks"])
	var u = Entity.make_unit(next_id, team, c["card_id"], def, pos,
			arena.lane_of(pos.x), delay)
	_add(u)
	events.append({"type": "spawn", "tick": tick, "id": u.id, "team": team,
			"card_id": u.card_id, "x": pos.x, "y": pos.y})


func _reject(c: Dictionary, reason: String, events: Array) -> void:
	events.append({"type": "command_rejected", "tick": tick, "team": c["team"],
			"card_id": c["card_id"], "reason": reason})


func _tick_deploys(events: Array) -> void:
	for e in entities:
		if e.state == Entity.State.DEPLOYING:
			e.deploy_left -= 1
			if e.deploy_left <= 0:
				e.state = Entity.State.ACTIVE
				events.append({"type": "deployed", "tick": tick, "id": e.id})


func _move(u) -> void:
	var goal = null
	if u.target_id != 0:
		goal = by_id[u.target_id].pos
	else:
		var t = _nearest_enemy_tower(u)
		if t != null:
			goal = t.pos
	if goal == null:
		return
	var forward: int = Arena.SIDE_TOP if u.team == 0 else Arena.SIDE_BOTTOM
	var wp: Vector2i = arena.next_waypoint(u.pos, goal, u.lane, forward)
	# TODO(collision): separation / mass-based pushing is not implemented.
	u.pos = Arena.step_toward(u.pos, wp, u.def["speed"])


func _nearest_enemy_tower(u):
	var best = null
	var best_d2 := 0
	for e in entities:
		if e.kind != Entity.Kind.TOWER or e.team == u.team or not e.is_alive():
			continue
		var d2: int = Arena.dist2(u.pos, e.pos)
		if best == null or d2 < best_d2:
			best = e
			best_d2 = d2
	return best


func _apply_hits(hits: Array, events: Array) -> void:
	for h in hits:
		var t = by_id.get(h["target"])
		if t == null or not t.is_alive():
			continue
		t.hp -= h["damage"]
		events.append({"type": "hit", "tick": tick, "attacker": h["attacker"],
				"target": h["target"], "damage": h["damage"], "hp_left": t.hp})


func _remove_dead(events: Array) -> void:
	var alive: Array = []
	for e in entities:
		if e.hp > 0:
			alive.append(e)
			continue
		e.state = Entity.State.DEAD
		by_id.erase(e.id)
		if e.kind == Entity.Kind.TOWER:
			events.append({"type": "tower_destroyed", "tick": tick, "id": e.id,
					"team": e.team})
		else:
			events.append({"type": "death", "tick": tick, "id": e.id, "team": e.team})
	entities = alive


func _bridge_presence() -> Array[int]:
	var presence: Array[int] = []
	presence.resize(arena.bridge_count())
	presence.fill(0)
	for e in entities:
		if e.kind != Entity.Kind.UNIT or not e.is_active():
			continue
		# TODO(flying): only ground units count once a flying layer exists.
		var b: int = arena.bridge_at(e.pos.x, e.pos.y)
		if b >= 0:
			presence[b] |= 1 << e.team
	return presence


func _add(e) -> void:
	entities.append(e)
	by_id[e.id] = e
	next_id += 1
