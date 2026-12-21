extends RefCounted
## Per-team mana in integer milli-mana.
## Regen per tick = base + bonus * bridges owned, capped at max.

var max_mana: int
var regen: int
var bridge_bonus: int
var mana: Array[int] = []


func _init(cfg: Dictionary) -> void:
	max_mana = cfg["mana_max"]
	regen = cfg["mana_regen_per_tick"]
	bridge_bonus = cfg["mana_bonus_per_bridge_per_tick"]
	mana = [cfg["mana_start"], cfg["mana_start"]]


func regen_tick(team: int, bridges_owned: int) -> void:
	mana[team] = mini(max_mana, mana[team] + regen + bridge_bonus * bridges_owned)


func can_spend(team: int, amount: int) -> bool:
	return mana[team] >= amount


func spend(team: int, amount: int) -> void:
	mana[team] -= amount
