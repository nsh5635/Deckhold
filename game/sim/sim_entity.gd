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
var radius: int = 0 # units: collision circle; towers: 0 (they use `rect`)
var mass: int = 1
var rect := Rect2i() # towers only: static footprint (fixed-point)
var tower_kind: String = "" # towers only: "side" or "keep"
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
	e.mass = p_def["mass"]
	e.lane = p_lane
	e.deploy_left = spawn_delay
	e.state = State.DEPLOYING if spawn_delay > 0 else State.ACTIVE
	return e


## `data` = one entry of config["towers"]; `p_rect` = its arena footprint.
static func make_tower(p_id: int, data: Dictionary, p_rect: Rect2i):
	var e = new()
	e.id = p_id
	e.kind = Kind.TOWER
	e.team = data["team"]
	e.card_id = "tower"
	e.def = data
	e.tower_kind = data["kind"]
	e.lane = data["lane"]
	e.pos = Vector2i(data["x"], data["y"])
	e.hp = data["hp"]
	e.radius = 0
	e.rect = p_rect
	e.state = State.ACTIVE
	return e


func is_tower() -> bool:
	return kind == Kind.TOWER


## Point of this entity nearest to `from`: the centre for units, the
## closest footprint point for towers (so reach is measured to the wall).
func contact_point(from: Vector2i) -> Vector2i:
	if kind != Kind.TOWER:
		return pos
	return Vector2i(clampi(from.x, rect.position.x, rect.end.x),
			clampi(from.y, rect.position.y, rect.end.y))


func is_alive() -> bool:
	return state != State.DEAD


func is_active() -> bool:
	return state == State.ACTIVE


## Ints fed to the state hash, in a fixed order (card_id is hashed separately).
func hash_words() -> Array[int]:
	return [id, kind, team, pos.x, pos.y, hp, radius, mass, state, deploy_left, lane,
			target_id, int(locked), phase, phase_elapsed]
