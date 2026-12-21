extends RefCounted
## Plain state for anything on the field: units and towers share one shape so
## targeting and damage do not need to care which one they hold.
## Behaviour lives in the systems (combat.gd, sim.gd), not here.

enum Kind { UNIT, TOWER }
enum State { DEPLOYING, ACTIVE, DEAD }
enum Phase { NONE, WINDUP, RECOVERY }

var id: int = 0
var kind: int = Kind.UNIT
var team: int = 0
var card_id: String = ""
var def: Dictionary = {}
var pos := Vector2i.ZERO
var hp: int = 0
var radius: int = 0
var state: int = State.DEPLOYING
var deploy_left: int = 0
var lane: int = 0
var target_id: int = 0
var locked: bool = false # true once an attack on target_id has started
var phase: int = Phase.NONE
var phase_elapsed: int = 0
# TODO(flying): ground/air layer flag; all units are ground for now.
# TODO(keywords): keyword list hook (e.g. splash, charge) — not implemented.


static func make_unit(p_id: int, p_team: int, p_card_id: String, p_def: Dictionary,
		p_pos: Vector2i, p_lane: int, spawn_delay: int):
	var e = new()
	e.id = p_id
	e.kind = Kind.UNIT
	e.team = p_team
	e.card_id = p_card_id
	e.def = p_def
	e.pos = p_pos
	e.hp = p_def["hp"]
	e.radius = p_def["radius"]
	e.lane = p_lane
	e.deploy_left = spawn_delay
	e.state = State.DEPLOYING if spawn_delay > 0 else State.ACTIVE
	return e


static func make_tower(p_id: int, data: Dictionary):
	var e = new()
	e.id = p_id
	e.kind = Kind.TOWER
	e.team = data["team"]
	e.card_id = "tower"
	e.pos = Vector2i(data["x"], data["y"])
	e.hp = data["hp"]
	e.radius = data["radius"]
	e.state = State.ACTIVE
	return e


func is_alive() -> bool:
	return state != State.DEAD


func is_active() -> bool:
	return state == State.ACTIVE


## Ints fed to the state hash, in a fixed order (card_id is hashed separately).
func hash_words() -> Array[int]:
	return [id, kind, team, pos.x, pos.y, hp, radius, state, deploy_left, lane,
			target_id, int(locked), phase, phase_elapsed]
