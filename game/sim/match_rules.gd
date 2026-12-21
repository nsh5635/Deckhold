extends RefCounted
## Win conditions and the match clock.
## - A keep destroyed: its owner loses at once (both keeps on one tick = draw).
## - End of regular time (match_ticks): more enemy towers destroyed wins,
##   otherwise overtime starts.
## - Overtime is sudden death: the first tick on which one team has
##   destroyed more towers than the other ends it.
## - End of overtime: lower total enemy tower hp remaining wins, else draw.
## winner: -1 none yet, 0 / 1 team, DRAW (2).

const DRAW := 2
const NONE := -1

var match_ticks: int
var overtime_ticks: int
var winner: int = NONE
var overtime: bool = false
var _initial: Array[int] = [0, 0] # towers per team at the start


func _init(cfg: Dictionary) -> void:
	match_ticks = cfg["match_ticks"]
	overtime_ticks = cfg["overtime_ticks"]
	for t in cfg["towers"]:
		_initial[t["team"]] += 1


func is_over() -> bool:
	return winner != NONE


## Call once per tick after deaths. `towers` = living tower entities.
## `keeps_lost` = teams whose keep fell this tick.
func update(tick: int, towers: Array, keeps_lost: Array, events: Array) -> void:
	if is_over():
		return
	if not keeps_lost.is_empty():
		_finish(DRAW if keeps_lost.size() > 1 else 1 - keeps_lost[0], "keep", tick, events)
		return
	var lead := _destroyed_lead(towers)
	var ticks_done := tick + 1
	if overtime and lead != NONE:
		_finish(lead, "overtime_tower", tick, events)
	elif not overtime and ticks_done >= match_ticks:
		if lead != NONE:
			_finish(lead, "time", tick, events)
		else:
			overtime = true
			events.append({"type": "overtime_start", "tick": tick})
	elif overtime and ticks_done >= match_ticks + overtime_ticks:
		_finish(_hp_lead(towers), "overtime_end", tick, events)


## Enemy towers destroyed by `team` so far.
func destroyed_by(team: int, towers: Array) -> int:
	var alive := 0
	for t in towers:
		if t.team == 1 - team:
			alive += 1
	return _initial[1 - team] - alive


func hash_words() -> Array[int]:
	return [winner, int(overtime)]


func _destroyed_lead(towers: Array) -> int:
	var a := destroyed_by(0, towers)
	var b := destroyed_by(1, towers)
	if a == b:
		return NONE
	return 0 if a > b else 1


func _hp_lead(towers: Array) -> int:
	var hp: Array[int] = [0, 0] # remaining hp per owning team
	for t in towers:
		hp[t.team] += t.hp
	if hp[1] == hp[0]:
		return DRAW
	return 0 if hp[1] < hp[0] else 1 # lower ENEMY hp wins


func _finish(w: int, reason: String, tick: int, events: Array) -> void:
	winner = w
	events.append({"type": "match_over", "tick": tick, "winner": w, "reason": reason})
