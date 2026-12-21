extends RefCounted
## Which clip a unit shows and how many sim ticks into it, read straight
## from the sim entity (never written). Frames therefore follow sim ticks:
## an attack's hit frame is on screen on exactly the sim's hit tick, and a
## stepped walker changes walk frame on exactly the tick it moves.
##   deploying        -> idle, 0 (drawn as a dithered ghost)
##   fall/getup/knockback -> that clip, status_elapsed
##   attacking        -> the attack's clip, phase_elapsed
##   walking          -> walk, walk_elapsed - 1
##   otherwise        -> idle, by the view tick (offset per unit)

const Entity = preload("res://game/sim/sim_entity.gd")

const STATUS_CLIPS := {Entity.Status.FALL: "fall", Entity.Status.GETUP: "getup",
		Entity.Status.KNOCKBACK: "knockback"}


## {"name": clip, "t": ticks into it, "spec": sim attack def or {}, "kind": pose kind}
static func pose(e, view_tick: int) -> Dictionary:
	if e.state == Entity.State.DEPLOYING:
		return {"name": "idle", "t": 0, "spec": {}, "kind": "deploy"}
	if e.status != Entity.Status.NONE:
		var name: String = STATUS_CLIPS[e.status]
		return {"name": name, "t": e.status_elapsed, "spec": {}, "kind": name}
	if e.phase != Entity.Phase.NONE and e.attack_idx >= 0:
		var a: Dictionary = e.def["attacks"][e.def["attack_cycle"][e.attack_idx]]
		return {"name": a.get("clip", "attack"), "t": e.phase_elapsed, "spec": a, "kind": "attack"}
	if e.walk_elapsed > 0:
		return {"name": "walk", "t": e.walk_elapsed - 1, "spec": {}, "kind": "walk"}
	return {"name": "idle", "t": view_tick + e.id * 7, "spec": {}, "kind": "idle"}


## True when the unit moves in whole steps (draw it without interpolation).
static func steps(e) -> bool:
	return e.def.get("walk_step", 1) > 1 and e.walk_elapsed > 0
