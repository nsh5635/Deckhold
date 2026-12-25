class_name Choice
extends RefCounted
## What is chosen before a match, the deck and the opponent, and kept for the next time.

signal changed

const FILE := "user://choice.json"
const CHANCE := "chance" ## a new deck of chance for every match

var deck := "own" ## a key of rules.ready, or CHANCE
var table: int
var _rules: Rules


func _init(rules: Rules) -> void:
	_rules = rules
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if old is Dictionary:
		var key := str((old as Dictionary).get("deck", deck))
		if key in decks():
			deck = key
		table = clampi(int((old as Dictionary).get("table", 0)), 0, rules.tables.size() - 1)


func decks() -> Array:
	return _rules.ready.keys() + [CHANCE]


func take_deck(key: String) -> void:
	deck = key
	_keep()


func take_table(n: int) -> void:
	table = posmod(n, _rules.tables.size())
	_keep()


func deck_name(key: String = deck) -> String:
	return "랜덤 덱" if key == CHANCE else str(_rules.ready[key]["name"])


## The eight cards of the hand; none for a deck of chance, nobody knows them yet
func hand() -> Array:
	return [] if deck == CHANCE else (_rules.ready[deck]["cards"] as Array).slice(0, _rules.hand)


## The enchantments that come after them
func charms() -> Array:
	return [] if deck == CHANCE else (_rules.ready[deck]["cards"] as Array).slice(_rules.hand)


func lands() -> Array:
	return [] if deck == CHANCE else _rules.ready[deck]["lands"]


## The people that sits at the other side
func foe() -> String:
	return _rules.tables[table]["ai"]["foe"]


func _keep() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"deck": deck, "table": table}))
	changed.emit()
