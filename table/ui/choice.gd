class_name Choice
extends RefCounted
## What is chosen before a match, the deck and the opponent, and kept for the next time. Only cards that are owned can
## be played: a ready deck opens when all of its cards are there, the person's own deck is made card by card.

signal changed

const FILE := "user://choice.json"
const OWN := "own" ## the deck the person puts together
const CHANCE := "chance" ## a new deck of chance for every match

var deck := OWN ## OWN, a key of rules.ready, or CHANCE
var table: int
var _rules: Rules
var _me: Profile
var _file: String


## starter: the cards and lands everyone begins with
func _init(rules: Rules, me: Profile, starter: Dictionary, file: String = FILE) -> void:
	_file = file
	_rules = rules
	_me = me
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if old is Dictionary:
		var key := str((old as Dictionary).get("deck", deck))
		if key in decks():
			deck = key
		table = clampi(int((old as Dictionary).get("table", 0)), 0, rules.tables.size() - 1)
	if not me.cards:
		_welcome(starter)
	if not _whole(me.own_cards, me.own_lands):
		me.own_cards = starter["cards"].duplicate()
		me.own_lands = starter["lands"].duplicate()
	if not can(deck):
		deck = OWN


## The first cards. Who already played when every card was free keeps the mixed deck and the deck chosen last
func _welcome(starter: Dictionary) -> void:
	var lists: Array[Dictionary] = [starter]
	if not _me.is_new:
		lists.append(_rules.ready[OWN])
		_me.own_cards = _rules.ready[OWN]["cards"].duplicate()
		_me.own_lands = _rules.ready[OWN]["lands"].duplicate()
		if _rules.tribes.has(deck):
			lists.append(_rules.ready[deck])
	for list in lists:
		_me.gain((list["cards"] + list["lands"]).filter(func(id: String) -> bool: return not _me.count(id)))
	_me.keep()


## A deck that can be played: every card known, owned, only once and in its place
func _whole(cards: Array, grounds: Array) -> bool:
	var all := cards + grounds
	return cards.size() == _rules.hand + 3 and grounds.size() == Rules.LANDS_OF_DECK \
		and all.all(func(id: Variant) -> bool: return id is String and _rules.cards.has(id) and _me.count(id) > 0 and all.count(id) == 1) \
		and range(all.size()).all(func(i: int) -> bool:
			var c := _rules.cards[all[i]]
			return c.land != "" if i >= cards.size() else c.aura > 0 if i >= _rules.hand else c.is_unit() or c.spell and not c.aura)


func decks() -> Array:
	return _rules.ready.keys() + [CHANCE]


## The cards a deck still needs
func missing(key: String) -> Array:
	return [] if key in [OWN, CHANCE] else (_list(key, "cards") + _list(key, "lands")).filter(func(id: String) -> bool: return not _me.count(id))


func can(key: String) -> bool:
	return _rules.can_chance(_me.cards.keys()) if key == CHANCE else not missing(key)


func take_deck(key: String) -> void:
	deck = key
	_keep()


func take_table(n: int) -> void:
	table = posmod(n, _rules.tables.size())
	_keep()


## Puts another card into the own deck
func swap(out: String, into: String) -> void:
	for list: Array in [_me.own_cards, _me.own_lands]:
		if out in list and into not in list:
			list[list.find(out)] = into
	_me.keep()
	changed.emit()


## Owned cards that could take the place of this one, the dearest last
func others(card: String) -> Array:
	var c := _rules.cards[card]
	var list: Array = _me.cards.keys().filter(func(id: String) -> bool:
		var d := _rules.cards[id]
		return id not in _me.own_cards and id not in _me.own_lands and [d.is_unit(), d.aura > 0, d.land != ""] == [c.is_unit(), c.aura > 0, c.land != ""])
	list.sort_custom(func(a: String, b: String) -> bool: return [_rules.cards[a].cost, a] < [_rules.cards[b].cost, b])
	return list


func deck_name(key: String = deck) -> String:
	return "랜덤 덱" if key == CHANCE else "내 덱" if key == OWN else str(_rules.ready[key]["name"])


func _list(key: String, what: String) -> Array:
	if key == OWN:
		return _me.own_cards if what == "cards" else _me.own_lands
	return _rules.ready[key][what]


## The eight cards of the hand; none for a deck of chance, nobody knows them yet
func hand() -> Array:
	return [] if deck == CHANCE else _list(deck, "cards").slice(0, _rules.hand)


## The enchantments that come after them
func charms() -> Array:
	return [] if deck == CHANCE else _list(deck, "cards").slice(_rules.hand)


func lands() -> Array:
	return [] if deck == CHANCE else _list(deck, "lands")


## Everything for the next match, in the order of the hand; the last one of a deck of chance is its bonus
func dealt() -> Array[String]:
	return _rules.random_deck(_me.cards.keys()) if deck == CHANCE else _rules.with_lands(_list(deck, "cards"), _list(deck, "lands"))


## The people that sits at the other side
func foe() -> String:
	return _rules.tables[table]["ai"]["foe"]


func _keep() -> void:
	var f := FileAccess.open(_file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"deck": deck, "table": table}))
	changed.emit()
