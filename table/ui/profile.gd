class_name Profile
extends RefCounted
## What a person has gathered: level, gold, gems, trophies and the record, kept on the phone. data/rewards.json says how
## much a match brings.

signal changed

const FILE := "user://profile.json"
const RULES := "res://data/rewards.json"
const NEWS := "res://data/news.json"

var name: String
var face := "mace_knight" ## the unit in the picture of the account
var level: int
var experience: int ## since the last level
var gold: int
var gems: int
var trophies: int
var best: int ## the most trophies ever
var wins: int
var losses: int
var draws: int
var streak: int ## wins in a row
var read: int ## how many of the news were seen
var buzz := true ## the phone trembles when a card turns
var _rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULES))
var _file: String


func _init(file: String = FILE) -> void:
	_file = file
	var start: Dictionary = _rules["start"]
	level = start["level"]
	experience = start["exp"]
	gold = start["gold"]
	gems = start["gems"]
	trophies = start["trophies"]
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if old is Dictionary:
		for key in _kept():
			var v: Variant = (old as Dictionary).get(key)
			if v is String and get(key) is String or v is bool and get(key) is bool:
				set(key, v)
			elif v is float and get(key) is int:
				set(key, maxi(0, int(v)))
		level = maxi(1, level)
	if not name:
		name = "용사%d" % randi_range(1000, 9999)
		keep()


static func _kept() -> Array[String]:
	return ["name", "face", "level", "experience", "gold", "gems", "trophies", "best", "wins", "losses", "draws", "streak", "read", "buzz"]


## Experience for the next level
func goal() -> int:
	var l: Dictionary = _rules["level"]
	return int(l["first"]) + int(l["more"]) * (level - 1)


## The match is over: winner 0 is the player, 2 is nobody; stage: which opponent, from 0.
## Gives back what it brought: gold, exp, gems, trophies, levels
func settle(winner: int, stage: int) -> Dictionary[String, int]:
	var got: Dictionary[String, int] = {}
	var row: Dictionary = _rules["win" if winner == 0 else "loss"]
	got["gold"] = int(row["gold"]) + int(row.get("gold_stage", 0)) * (stage + 1)
	got["exp"] = int(row["exp"]) + int(row.get("exp_stage", 0)) * (stage + 1)
	got["gems"] = int(row.get("gems", 0))
	var steps: Array = row["trophies"]
	got["trophies"] = 0 if winner == 2 else maxi(-trophies, int(steps[clampi(stage, 0, steps.size() - 1)]))
	gold += got["gold"]
	gems += got["gems"]
	trophies += got["trophies"]
	best = maxi(best, trophies)
	match winner:
		0:
			wins += 1
			streak += 1
		1:
			losses += 1
			streak = 0
		_:
			draws += 1
	experience += got["exp"]
	got["levels"] = 0
	while experience >= goal():
		experience -= goal()
		level += 1
		got["levels"] += 1
	keep()
	return got


static func news() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(NEWS))


func keep() -> void:
	var out := {}
	for key in _kept():
		out[key] = get(key)
	var f := FileAccess.open(_file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out))
	changed.emit()


## 1234567 as 1,234,567
static func number(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + s
