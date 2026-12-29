class_name Choice
extends RefCounted
## What is chosen before a match: the deck, kept for the next time, and the opponent that was found for it. Only cards that are owned can
## be played: a ready deck opens when all of its cards are there, the person's own deck is made card by card.

signal changed

const FILE := "user://choice.json"
const OWN := "own" ## the deck the person puts together
const CHANCE := "chance" ## a new deck of chance for every match

var deck := OWN ## OWN, a key of rules.ready, or CHANCE
var foe: Foe ## who was found last
var foes: Foes
var growth: Growth
var _dice := RandomNumberGenerator.new()
var _rules: Rules
var _me: Profile
var _file: String


func _init(rules: Rules, me: Profile, packs: Packs, file: String = FILE) -> void:
	var starter: Dictionary = packs.data["starter"] # the cards and lands everyone begins with
	foes = Foes.new(rules, packs)
	growth = Growth.new(packs)
	_dice.randomize()
	_file = file
	_rules = rules
	_me = me
	var old: Variant = Keeper.read(file)
	if old is Dictionary:
		var key := str((old as Dictionary).get("deck", deck))
		if key in decks():
			deck = key
	if not me.cards:
		_welcome(starter)
	if not _whole(me.own_cards, me.own_lands):
		_mend(starter)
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


## Puts an own deck right, one of an older version with other numbers of cards too: what can stay stays, then come
## cards that are owned, and at last the first cards, which are given if they are not there
func _mend(starter: Dictionary) -> void:
	var sort := func(id: Variant) -> int:
		if not id is String or not _rules.cards.has(id):
			return -1
		var c := _rules.cards[id]
		return 2 if c.land else 1 if c.aura else 0
	var out: Array[Array] = [[], [], []]
	var most := [_rules.hand, _rules.charms, _rules.grounds]
	var given: Array = starter["cards"] + starter["lands"]
	for list: Array in [_me.own_cards + _me.own_lands, given.filter(func(id: String) -> bool: return _me.count(id) > 0), _me.cards.keys(), given]:
		for id: Variant in list:
			var i: int = sort.call(id)
			if i >= 0 and out[i].size() < most[i] and id not in out[i] and (_me.count(id) or list == given):
				out[i].append(id)
	_me.gain((out[0] + out[1] + out[2]).filter(func(id: String) -> bool: return not _me.count(id)))
	_me.own_cards = out[0] + out[1]
	_me.own_lands = out[2]
	_me.keep()


## A deck that can be played: every card known, owned, only once and in its place
func _whole(cards: Array, grounds: Array) -> bool:
	var all := cards + grounds
	return cards.size() == _rules.hand + _rules.charms and grounds.size() == _rules.grounds \
		and all.all(func(id: Variant) -> bool: return id is String and _rules.cards.has(id) and _me.count(id) > 0 and all.count(id) == 1) \
		and range(all.size()).all(func(i: int) -> bool:
			var c := _rules.cards[all[i]]
			return c.land != "" if i >= cards.size() else c.aura > 0 if i >= _rules.hand else c.is_unit() or c.spell and not c.aura)


func decks() -> Array:
	return _rules.ready.keys() + [CHANCE]


func size_of_deck() -> int:
	return _rules.hand + _rules.charms + _rules.grounds


## The cards a deck still needs
func missing(key: String) -> Array:
	return [] if key in [OWN, CHANCE] else (_list(key, "cards") + _list(key, "lands")).filter(func(id: String) -> bool: return not _me.count(id))


func can(key: String) -> bool:
	return _rules.can_chance(_me.cards.keys()) if key == CHANCE else not missing(key)


func take_deck(key: String) -> void:
	deck = key
	_keep()


## Looks for an opponent who fits the deck
func seek() -> Foe:
	foe = foes.find(dealt(), _me.levels, _me.met, _me.level, _me.trophies, _dice)
	return foe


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


## The units and spells of the hand; none for a deck of chance, nobody knows them yet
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


func _keep() -> void:
	Keeper.write(_file, {"deck": deck})
	changed.emit()
