extends RefCounted
## Validates one player command and builds the unit it deploys.
## Command: {tick, team, card_id, tile_x, tile_y} with 0-based tile indices.
## Rejections are reported as `command_rejected` events with a reason.

const SimConfig = preload("sim_config.gd")
const Entity = preload("sim_entity.gd")
const AttackPatterns = preload("attack_patterns.gd")

var config: Dictionary
var arena
var mana


func _init(cfg: Dictionary, p_arena, p_mana) -> void:
	config = cfg
	arena = p_arena
	mana = p_mana


## Returns the new unit (mana already spent) or null when rejected.
func try_spawn(c: Dictionary, id: int, tick: int, events: Array):
	var team: int = c["team"]
	var cards: Dictionary = config["cards"]
	if team < 0 or team > 1 or not cards.has(c["card_id"]):
		return _reject(c, tick, "unknown_card_or_team", events)
	var def: Dictionary = cards[c["card_id"]]
	var problem: String = SimConfig.validate_unit_def(def)
	if problem == "":
		problem = AttackPatterns.validate(def)
	if problem != "":
		return _reject(c, tick, problem, events)
	if not arena.is_deploy_tile(team, c["tile_x"], c["tile_y"]):
		return _reject(c, tick, "bad_tile", events)
	var cost: int = def.get("cost", 0)
	if not mana.can_spend(team, cost):
		return _reject(c, tick, "no_mana", events)
	mana.spend(team, cost)
	var pos: Vector2i = arena.tile_center(c["tile_x"], c["tile_y"])
	var delay: int = def.get("spawn_delay_ticks", config["default_spawn_delay_ticks"])
	var u = Entity.make_unit(id, team, c["card_id"], def, pos, arena.lane_of(pos.x), delay)
	events.append({"type": "spawn", "tick": tick, "id": u.id, "team": team,
			"card_id": u.card_id, "x": pos.x, "y": pos.y})
	return u


func reject_late(c: Dictionary, tick: int, events: Array) -> void:
	_reject(c, tick, "late", events)


func _reject(c: Dictionary, tick: int, reason: String, events: Array):
	events.append({"type": "command_rejected", "tick": tick, "team": c["team"],
			"card_id": c["card_id"], "reason": reason})
	return null
