extends RefCounted
## Bridge capture rule: a bridge becomes owned by a team once that team is
## the only one with living ground units on the bridge's tiles for
## `bridge_capture_ticks` consecutive ticks. Ownership persists until the
## other team captures it. Contested or empty bridges reset the streak.

const NO_OWNER := -1

var capture_ticks: int
var owner: Array[int] = []
var streak_team: Array[int] = []
var streak: Array[int] = []


func _init(cfg: Dictionary, bridge_count: int) -> void:
	capture_ticks = cfg["bridge_capture_ticks"]
	for i in bridge_count:
		owner.append(NO_OWNER)
		streak_team.append(NO_OWNER)
		streak.append(0)


## `presence[i]` = bitmask of teams on bridge i this tick (bit 0 = team 0).
func update(presence: Array[int], tick: int, events: Array) -> void:
	for i in owner.size():
		var team := _sole_team(presence[i])
		if team == NO_OWNER:
			streak_team[i] = NO_OWNER
			streak[i] = 0
			continue
		if streak_team[i] == team:
			streak[i] += 1
		else:
			streak_team[i] = team
			streak[i] = 1
		if streak[i] >= capture_ticks and owner[i] != team:
			owner[i] = team
			events.append({"type": "bridge_captured", "tick": tick, "bridge": i,
					"team": team})


func owned_count(team: int) -> int:
	var n := 0
	for o in owner:
		if o == team:
			n += 1
	return n


func hash_words() -> Array[int]:
	var words: Array[int] = []
	for i in owner.size():
		words.append(owner[i])
		words.append(streak_team[i])
		words.append(streak[i])
	return words


static func _sole_team(mask: int) -> int:
	if mask == 1:
		return 0
	if mask == 2:
		return 1
	return NO_OWNER
