extends RefCounted
## The maps a match can be played on. A map only changes where bridges and
## towers stand (sim config keys `bridge_cols` and `towers`); every other
## number stays the same. Coordinates are tiles, given for team 0 (bottom).
## `turn`: the top half is the bottom half turned by 180 degrees, otherwise
## it is mirrored top to bottom. "classic" is the sim's own default layout.
## In an online match both players must be given the same map id.

const SimConfig = preload("res://game/sim/sim_config.gd")

const IDS := ["classic", "diagonal", "front_keep", "three_roads"]
const NAMES := {"classic": "기본", "diagonal": "대각선", "front_keep": "앞에 선 본성",
		"three_roads": "세 갈래 길"}
const PLANS := {
	"diagonal": {"bridges": [[4, 6], [13, 15]], "turn": true, "keep": Vector2(3.5, 24),
			"sides": [Vector2(7.5, 18.5), Vector2(15, 22)]},
	"front_keep": {"bridges": [[2, 4], [15, 17]], "turn": false, "keep": Vector2(9, 19.5),
			"sides": [Vector2(3, 24), Vector2(15, 24)]},
	"three_roads": {"bridges": [[2, 4], [8, 11], [15, 17]], "turn": false, "keep": Vector2(9, 25),
			"sides": [Vector2(3, 21.5), Vector2(9, 18.5), Vector2(15, 21.5)]},
}


static func random_id() -> String:
	return IDS[randi() % IDS.size()]


## Sim config overrides for a map ({} for "classic").
static func overrides(id: String) -> Dictionary:
	if not PLANS.has(id):
		return {}
	var plan: Dictionary = PLANS[id]
	var cfg := SimConfig.defaults()
	var lanes: int = plan["bridges"].size()
	var out: Array = []
	for team in 2:
		for lane in lanes: # one side tower per bridge, in lane order
			var from: int = lanes - 1 - lane if team == 1 and plan["turn"] else lane
			out.append(_tower(cfg, team, "side", lane, plan["sides"][from], plan["turn"]))
		out.append(_tower(cfg, team, "keep", -1, plan["keep"], plan["turn"]))
	return {"bridge_cols": plan["bridges"].duplicate(true), "towers": out}


static func _tower(cfg: Dictionary, team: int, kind: String, lane: int, at: Vector2, turn: bool) -> Dictionary:
	var x := at.x
	var y := at.y
	if team == 1:
		y = cfg["arena_rows"] - y
		if turn:
			x = cfg["arena_cols"] - x
	var t: Dictionary = cfg["tower_stats"][kind].duplicate()
	t.merge({"team": team, "kind": kind, "lane": lane, "x": int(x * cfg["tile"]), "y": int(y * cfg["tile"])})
	return t


## `tiles` with every one that a tower blocks moved to the nearest free row.
static func free_tiles(arena, team: int, tiles: Array) -> Array:
	var out: Array = []
	for t in tiles:
		var best: Vector2i = t
		for d in arena.rows:
			if arena.is_deploy_tile(team, t.x, t.y + d):
				best = Vector2i(t.x, t.y + d)
				break
			if arena.is_deploy_tile(team, t.x, t.y - d):
				best = Vector2i(t.x, t.y - d)
				break
		out.append(best)
	return out
