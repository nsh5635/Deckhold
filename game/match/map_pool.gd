extends RefCounted
## The maps a match can be played on. A map only changes where bridges and
## towers stand (sim config keys `bridge_cols` and `towers`); every other
## number stays the same. Coordinates are tiles, given for team 0 (bottom).
## `turn`: the top half is the bottom half turned by 180 degrees, otherwise
## it is mirrored top to bottom. "classic" is the sim's own default layout.
## In an online match both players must be given the same map id.

const SimConfig = preload("res://game/sim/sim_config.gd")

## Towers stand so that no tile centre lies on the edge of a footprint: the edge
## counts on one side only and would give the two teams different tiles.
const IDS := ["classic", "open_field", "diagonal", "front_keep", "wide_narrow", "three_roads",
		"one_bridge"]
const NAMES := {"classic": "기본", "diagonal": "대각선", "front_keep": "앞에 선 본성",
		"three_roads": "세 갈래 길", "open_field": "강 없는 들판",
		"wide_narrow": "큰 다리 작은 다리", "one_bridge": "외다리"}
const PLANS := {
	"diagonal": {"bridges": [[4, 6], [13, 15]], "turn": true, "keep": Vector2(4, 24),
			"sides": [Vector2(7.5, 18.5), Vector2(14.5, 22.5)]},
	"front_keep": {"bridges": [[2, 4], [15, 17]], "turn": false, "keep": Vector2(9, 20),
			"sides": [Vector2(3, 24.5), Vector2(15, 24.5)]},
	"three_roads": {"bridges": [[2, 4], [8, 11], [15, 17]], "turn": false, "keep": Vector2(9, 25),
			"sides": [Vector2(3, 21.5), Vector2(9, 18.5), Vector2(15, 21.5)]},
	# Two crossings side by side cover the whole river: open ground, no water.
	"open_field": {"bridges": [[1, 9], [10, 18]], "turn": false, "keep": Vector2(9, 25),
			"sides": [Vector2(4.5, 19.5), Vector2(13.5, 19.5)]},
	"wide_narrow": {"bridges": [[2, 3], [10, 15]], "turn": false, "keep": Vector2(7, 25),
			"sides": [Vector2(2.5, 20.5), Vector2(12.5, 19.5)]},
	"one_bridge": {"bridges": [[7, 12]], "turn": false, "keep": Vector2(9, 25),
			"sides": [Vector2(9, 19.5)]},
}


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
