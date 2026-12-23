extends RefCounted
## Deterministic battle simulation. 20 Hz fixed tick; step() = one tick.
## Integer-only state. Never touches the scene tree, rendering or clocks:
## a view reads `last_events` or connects to `tick_finished`.
##
## Commands: {tick, team, card_id, tile_x, tile_y} with 0-based tile indices.
## A command is applied at the start of its tick, in the order it was queued.
##
## Tick order: deploy timers, lifetimes -> commands (a spell queues its hits)
## -> mana regen -> entities act in id order (towers attack; units: forced state, else fight, else walk) ->
## separation (collision) -> queued hits applied (damage x the target's
## damage_taken_pct; heavy hits knock back) -> deaths -> bridges -> rules.
## Unit defs are normalised once here (attack_patterns.gd).
## Once the match is over (winner() != -1) step() does nothing.

signal tick_finished(tick: int, events: Array)

const SimConfig = preload("sim_config.gd")
const SimRng = preload("sim_rng.gd")
const Arena = preload("arena.gd")
const Entity = preload("sim_entity.gd")
const Combat = preload("combat.gd")
const TowerCombat = preload("tower_combat.gd")
const Movement = preload("movement.gd")
const Separation = preload("separation.gd")
const Commands = preload("commands.gd")
const MatchRules = preload("match_rules.gd")
const BridgeControl = preload("bridge_control.gd")
const ManaPool = preload("mana_pool.gd")
const StateHasher = preload("state_hasher.gd")
const AttackPatterns = preload("attack_patterns.gd")

var config: Dictionary
var tick: int = 0
var rng
var arena
var combat
var tower_combat
var movement
var separation
var commands
var rules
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
	for card in config["cards"]:
		config["cards"][card] = AttackPatterns.normalized(config["cards"][card])
	rng = SimRng.new(seed_value)
	arena = Arena.new(config)
	separation = Separation.new(arena, config)
	combat = Combat.new(config, separation.legal_position)
	tower_combat = TowerCombat.new()
	movement = Movement.new(arena)
	mana = ManaPool.new(config)
	commands = Commands.new(config, arena, mana)
	rules = MatchRules.new(config)
	bridges = BridgeControl.new(config, arena.bridge_count())
	for i in config["towers"].size():
		_add(Entity.make_tower(next_id, config["towers"][i], arena.tower_slot(i)["rect"]))


# --- public API -------------------------------------------------------------

func queue_command(cmd: Dictionary) -> void:
	_pending.append(cmd.duplicate())


## Why `team` cannot play this card on this tile now ("" = it can).
func play_problem(team: int, card_id: String, tile_x: int, tile_y: int) -> String:
	return commands.problem(team, card_id, tile_x, tile_y, entities)


func queue_commands(cmds: Array) -> void:
	for c in cmds:
		queue_command(c)


func step() -> void:
	if rules.is_over():
		return
	var events: Array = []
	_tick_deploys(events) # before commands: a unit spawned on tick T acts on T + delay
	var hits: Array = []
	_apply_commands(hits, events)
	for team in 2:
		mana.regen_tick(team, bridges.owned_count(team))
	var tw := towers()
	separation.set_towers(tw)
	var obstacles := tw + entities.filter(func(e): return e.building)
	for e in entities.duplicate():
		if e.kind == Entity.Kind.TOWER:
			tower_combat.tick_tower(e, entities, by_id, tick, hits, events)
		elif e.is_active():
			if combat.tick_unit(e, entities, by_id, tick, hits, events):
				if not e.building:
					movement.move(e, by_id, entities, obstacles)
			else:
				e.walk_elapsed = 0
	separation.resolve(units(), tw)
	combat.apply_hits(hits, entities, by_id, tick, events)
	var keeps_lost := _remove_dead(events)
	bridges.update(_bridge_presence(), tick, events)
	rules.update(tick, towers(), keeps_lost, events)
	last_events = events
	var hh = StateHasher.new(history_hash)
	hh.add_int(tick)
	for ev in events:
		hh.add_event(ev)
	history_hash = hh.value
	tick_finished.emit(tick, events)
	tick += 1


## -1 while playing, 0 / 1 = winning team, 2 = draw.
func winner() -> int:
	return rules.winner


func is_overtime() -> bool:
	return rules.overtime


## Ticks left in the current period (regular time, then overtime).
func ticks_left() -> int:
	var end: int = rules.match_ticks + (rules.overtime_ticks if rules.overtime else 0)
	return maxi(0, end - tick)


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
	h.add_ints(rules.hash_words())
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

func _apply_commands(hits: Array, events: Array) -> void:
	var keep: Array = []
	for c in _pending:
		if c["tick"] > tick:
			keep.append(c)
		elif c["tick"] < tick:
			commands.reject_late(c, tick, events)
		else:
			for u in commands.play(c, next_id, entities, tick, hits, events):
				_add(u)
	_pending = keep


func _tick_deploys(events: Array) -> void:
	for e in entities:
		if e.life_left > 0 and e.state == Entity.State.ACTIVE:
			e.life_left -= 1
			if e.life_left == 0:
				e.hp = 0 # removed at the end of this tick
				events.append({"type": "expired", "tick": tick, "id": e.id})
		if e.state == Entity.State.DEPLOYING:
			e.deploy_left -= 1
			if e.deploy_left <= 0:
				e.state = Entity.State.ACTIVE
				events.append({"type": "deployed", "tick": tick, "id": e.id})


## Removes dead entities; returns the teams whose keep fell this tick.
func _remove_dead(events: Array) -> Array:
	var keeps_lost: Array = []
	var alive: Array = []
	for e in entities:
		if e.hp > 0:
			alive.append(e)
			continue
		e.state = Entity.State.DEAD
		by_id.erase(e.id)
		if e.kind == Entity.Kind.TOWER:
			events.append({"type": "tower_destroyed", "tick": tick, "id": e.id,
					"team": e.team, "kind": e.tower_kind})
			if e.tower_kind == "keep":
				keeps_lost.append(e.team)
		else:
			events.append({"type": "state_change", "tick": tick, "id": e.id, "state": "dead"})
			events.append({"type": "death", "tick": tick, "id": e.id, "team": e.team})
	entities = alive
	return keeps_lost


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
