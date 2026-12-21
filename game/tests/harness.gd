extends RefCounted
## Shared helpers for the headless sim test suites (checks, configs, runs).

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const UnitDefLoader = preload("res://game/data/units/unit_def_loader.gd")
const Layout = preload("res://game/view/layout.gd")

const SWORDSMAN := {"hp": 600, "damage": 80, "cycle_ticks": 24, "windup_ticks": 8,
		"range": 128, "speed": 13, "radius": 128, "mass": 3, "spawn_delay_ticks": 20,
		"cost": 3000}
const GOBLIN := {"hp": 300, "damage": 60, "cycle_ticks": 22, "windup_ticks": 6,
		"range": 96, "speed": 18, "radius": 77, "mass": 1, "spawn_delay_ticks": 20,
		"cost": 2000}

var failures: Array[String] = []
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func cfg(extra: Dictionary = {}) -> Dictionary:
	var o := {"cards": {"swordsman": SWORDSMAN, "goblin": GOBLIN}}
	for k in extra:
		o[k] = extra[k]
	return SimConfig.make(o)


## Real unit defs from game/data/units + the art's timing (id -> def).
func data_cards(ids: Array = ["swordsman", "goblin_warrior"]) -> Dictionary:
	var out := {}
	for id in ids:
		var r: Dictionary = UnitDefLoader.load_unit(id, SimConfig.TILE, Layout.TILE_PX)
		check(r["errors"].is_empty(), "%s def errors: %s" % [id, r["errors"]])
		out[id] = r["def"]
	return out


func cmd(t: int, team: int, card: String, tx: int, ty: int) -> Dictionary:
	return {"tick": t, "team": team, "card_id": card, "tile_x": tx, "tile_y": ty}


## Same command for the other team, reflected top <-> bottom.
func mirror_cmd(c: Dictionary, rows: int) -> Dictionary:
	return cmd(c["tick"], 1 - c["team"], c["card_id"], c["tile_x"], rows - 1 - c["tile_y"])


func run_sim(config: Dictionary, seed_value: int, cmds: Array, ticks: int,
		per_tick: Callable = Callable()):
	var sim = Sim.new(config, seed_value)
	sim.queue_commands(cmds)
	for i in ticks:
		sim.step()
		if per_tick.is_valid():
			per_tick.call(sim)
	return sim


## Callable that appends every tick's events to `log`.
func collect(log: Array) -> Callable:
	return func(sim): log.append_array(sim.last_events)


static func of_type(log: Array, type: String) -> Array:
	return log.filter(func(e): return e["type"] == type)
