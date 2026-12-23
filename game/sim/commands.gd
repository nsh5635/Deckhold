extends RefCounted
## Validates one player command and builds the units it deploys. A spell
## deploys nothing: its hits are queued at once.
## Command: {tick, team, card_id, tile_x, tile_y} with 0-based tile indices.
## Rejections are reported as `command_rejected` events with a reason.

const SimConfig = preload("sim_config.gd")
const Entity = preload("sim_entity.gd")
const Arena = preload("arena.gd")
const AttackPatterns = preload("attack_patterns.gd")
const CardRules = preload("card_rules.gd")
const CardEffects = preload("card_effects.gd")

## No building within BRIDGE_MOUTH tiles in front of a bridge up to NARROW_BRIDGE wide.
const NARROW_BRIDGE := 3
const BRIDGE_MOUTH := 2

var config: Dictionary
var arena
var mana


func _init(cfg: Dictionary, p_arena, p_mana) -> void:
	config = cfg
	arena = p_arena
	mana = p_mana


## Why `team` cannot play the card on this tile now ("" = it can). The UI may
## ask before it queues a command. `entities` = everything on the field.
func problem(team: int, card_id: String, tx: int, ty: int, entities: Array) -> String:
	var cards: Dictionary = config["cards"]
	if team < 0 or team > 1 or not cards.has(card_id):
		return "unknown_card_or_team"
	var def: Dictionary = cards[card_id]
	var bad := _def_problem(def)
	if bad != "":
		return bad
	if def["kind"] == "spell":
		if not arena.tile_in_bounds(tx, ty):
			return "bad_tile"
	elif not arena.is_deploy_tile(team, tx, ty) \
			and not (def["kind"] == "unit" and open_lane(team, tx, ty, entities) >= 0):
		return "bad_tile"
	if def["kind"] == "building" and _blocks_bridge(arena.tile_center(tx, ty), def["radius"]):
		return "bridge"
	if def["kind"] == "building" and _building_in_the_way(arena.tile_center(tx, ty), def["radius"], entities):
		return "occupied"
	return "" if mana.can_spend(team, def.get("cost", 0)) else "no_mana"


## Lane of the fallen enemy side tower that opened this tile of the enemy half to
## the units of `team`, or -1 while that tower stands. Buildings stay at home.
func open_lane(team: int, tx: int, ty: int, entities: Array) -> int:
	var lane: int = arena.opened_by(team, tx, ty)
	for e in entities:
		if lane >= 0 and e.kind == Entity.Kind.TOWER and e.team != team and e.lane == lane \
				and e.tower_kind == "side" and e.hp > 0:
			return -1
	return lane


## Plays one command: returns the new units (mana already spent, empty when
## rejected or for a spell, whose hits go to `hits`).
func play(c: Dictionary, next_id: int, entities: Array, tick: int, hits: Array, events: Array) -> Array:
	var team: int = c["team"]
	var reason := problem(team, c["card_id"], c["tile_x"], c["tile_y"], entities)
	if reason != "":
		_reject(c, tick, reason, events)
		return []
	var def: Dictionary = config["cards"][c["card_id"]]
	mana.spend(team, def.get("cost", 0))
	var at: Vector2i = arena.tile_center(c["tile_x"], c["tile_y"])
	if def["kind"] == "spell":
		events.append({"type": "spell", "tick": tick, "team": team, "card_id": c["card_id"],
				"x": at.x, "y": at.y, "radius": def["spell"]["radius"]})
		hits.append_array(CardEffects.spell_hits(def["spell"], team, at, entities, tick))
		return []
	var delay: int = def.get("spawn_delay_ticks", config["default_spawn_delay_ticks"])
	var lane := open_lane(team, c["tile_x"], c["tile_y"], entities)
	if lane < 0:
		lane = arena.lane_of(at.x)
	var out: Array = []
	for i in def["count"]:
		# Two bodies stand side by side (mirror-safe: x only).
		var pos := at + Vector2i((2 * i - def["count"] + 1) * def["radius"], 0)
		var u = Entity.make_unit(next_id + i, team, c["card_id"], def, pos, lane, delay)
		events.append({"type": "spawn", "tick": tick, "id": u.id, "team": team,
				"card_id": u.card_id, "x": pos.x, "y": pos.y})
		out.append(u)
	return out


static func _def_problem(def: Dictionary) -> String:
	var bad := ""
	if def["kind"] != "spell":
		bad = SimConfig.validate_unit_def(def)
		if bad == "":
			bad = AttackPatterns.validate(def)
	return bad if bad != "" else CardRules.validate(def)


## True when a building here would close a narrow bridge for its own team too.
func _blocks_bridge(at: Vector2i, radius: int) -> bool:
	for i in arena.bridge_count():
		var b: Rect2i = arena.bridge_rect(i)
		if b.size.x > NARROW_BRIDGE * arena.tile:
			continue
		var mouth := b.grow_individual(0, BRIDGE_MOUTH * arena.tile, 0, BRIDGE_MOUTH * arena.tile)
		if mouth.intersects(Rect2i(at - Vector2i(radius, radius), Vector2i(radius, radius) * 2)):
			return true
	return false


static func _building_in_the_way(at: Vector2i, radius: int, entities: Array) -> bool:
	for e in entities:
		if e.building and e.hp > 0 and Arena.dist2(e.pos, at) < (e.radius + radius) * (e.radius + radius):
			return true
	return false


func reject_late(c: Dictionary, tick: int, events: Array) -> void:
	_reject(c, tick, "late", events)


func _reject(c: Dictionary, tick: int, reason: String, events: Array):
	events.append({"type": "command_rejected", "tick": tick, "team": c["team"],
			"card_id": c["card_id"], "reason": reason})
	return null
