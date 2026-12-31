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
var _starter: Dictionary
var _packs: Packs


func _init(rules: Rules, me: Profile, packs: Packs, file: String = FILE) -> void:
	_packs = packs
	_starter = packs.data["starter"]
	var starter := _starter # the cards and lands everyone begins with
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
	check()


## After cards have come or gone: every deck holds only what is owned
func check() -> void:
	if not _whole(_me.own_cards, _me.own_lands):
		_mend(_starter)
	if not can(deck):
		deck = OWN
	changed.emit()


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


## The pack after the lessons is waiting from now on, and does not change any more. The guest in it joins the own deck
func welcome(with_guest: bool = true) -> void:
	_me.parcel = _packs.first_pack(with_guest)
	var guest: String = _me.parcel[-1]
	if guest not in _starter["cards"]:
		_me.gain([guest])
		if _starter["seat"] in _me.own_cards and guest not in _me.own_cards:
			_me.own_cards[_me.own_cards.find(_starter["seat"])] = guest
	_me.keep()
	changed.emit()


## The lessons were done after all: only the guest was still missing
func welcome_guest() -> void:
	welcome()
	var guest: String = _me.parcel[-1]
	_me.parcel = [] if guest in _starter["cards"] else [guest]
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
	var had: Array = _me.own_cards if _me.own_cards else starter["cards"]
	var magic := clampi(had.filter(func(id: Variant) -> bool: return sort.call(id) == 1).size(), _rules.charms_least, _rules.charms)
	var most := [_rules.hand + _rules.charms - magic, magic, _rules.grounds]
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


## A deck that can be played: every card known, owned, only once and in its place, the enchantments last
func _whole(cards: Array, grounds: Array) -> bool:
	var all := cards + grounds
	var magic := cards.filter(_is_charm).size()
	return cards.size() == _rules.hand + _rules.charms and grounds.size() == _rules.grounds and magic >= _rules.charms_least and magic <= _rules.charms \
		and all.all(func(id: Variant) -> bool: return id is String and _rules.cards.has(id) and _me.count(id) > 0 and all.count(id) == 1) \
		and range(all.size()).all(func(i: int) -> bool:
			var c := _rules.cards[all[i]]
			return c.land != "" if i >= cards.size() else c.aura > 0 if i >= cards.size() - magic else c.is_unit() or c.spell and not c.aura)


func _is_charm(id: Variant) -> bool:
	return id is String and _rules.cards.has(id) and _rules.cards[id].aura > 0


func decks() -> Array:
	return _rules.ready.keys() + [CHANCE]


func size_of_deck() -> int:
	return _rules.hand + _rules.charms + _rules.grounds


## The cards a deck still needs
func missing(key: String) -> Array:
	return [] if key in [OWN, CHANCE] else (_list(key, "cards") + _list(key, "lands")).filter(func(id: String) -> bool: return not _me.count(id))


func can(key: String) -> bool:
	return _rules.can_chance(_me.owned(_rules.cards.keys())) if key == CHANCE else not missing(key)


func take_deck(key: String) -> void:
	deck = key
	_keep()


## The maps for a match, narrow ones first; the trial opens all of them
func fields() -> Array:
	return _rules.maps.keys().filter(func(k: String) -> bool: return _rules.maps[k] is Dictionary and _rules.maps[k].has("level"))


func opens(map: String) -> bool:
	return Trial.on or _me.level >= int(_rules.maps[map]["level"])


## Whether there is anything to choose from yet
func many_fields() -> bool:
	return fields().filter(opens).size() > 1


## Where the next match is: as last time, or the widest that the level has opened. Who may not choose yet has the first
func field() -> String:
	var open := fields().filter(func(k: String) -> bool: return _me.level >= int(_rules.maps[k]["level"]))
	return _me.field if _me.field in fields() and opens(_me.field) else open[-1]


func take_field(map: String) -> void:
	_me.field = map
	_me.keep()


## Looks for an opponent who fits the deck
func seek() -> Foe:
	foe = foes.find(dealt(), _me.levels, _me.met, _me.level, _me.trophies, _dice, field())
	foe.castle_level = clampi(_me.castle_level(_me.castle) + int(foe.skill["levels"]), 1, Castles.most())
	return foe


## Lays another of the own decks out; one that was never used begins as a copy
func turn_to(slot: int) -> void:
	if slot == _me.slot or slot < 0 or slot >= Ranks.slots(_me):
		return
	while _me.stock.size() < Ranks.slots(_me):
		_me.stock.append([])
	_me.stock[_me.slot] = [_me.own_cards.duplicate(), _me.own_lands.duplicate()]
	var other: Variant = _me.stock[slot]
	if other is Array and other.size() == 2 and other[0] is Array and other[1] is Array:
		_me.own_cards = other[0].duplicate()
		_me.own_lands = other[1].duplicate()
	_me.slot = slot
	_me.keep()
	check()


## Puts another card into the own deck
func swap(out: String, into: String) -> void:
	for list: Array in [_me.own_cards, _me.own_lands]:
		if out in list and into not in list:
			list[list.find(out)] = into
	_me.own_cards = _me.own_cards.filter(func(id: String) -> bool: return not _is_charm(id)) + _me.own_cards.filter(_is_charm)
	_me.keep()
	changed.emit()


## Whether this card may lie at this place of the own deck, "" for a free place, the lands at the end: a land only among the
## lands, and not so many units and spells that the least number of enchantments has no room, or the other way round
func fits(table: Array, at: int, card: String) -> bool:
	if card in table:
		return false
	var cards := table.slice(0, table.size() - _rules.grounds)
	if (_rules.cards[card].land != "") != (at >= cards.size()):
		return false
	if at >= cards.size():
		return true
	cards[at] = card
	var magic := cards.filter(_is_charm).size()
	return magic <= _rules.charms and cards.size() - cards.count("") - magic <= cards.size() - _rules.charms_least


## Keeps the own deck as it lies on the table. False, and nothing happens, when it cannot be played like that
func settle(table: Array) -> bool:
	var cards := table.slice(0, table.size() - _rules.grounds)
	cards = cards.filter(func(id: Variant) -> bool: return not _is_charm(id)) + cards.filter(_is_charm)
	var grounds := table.slice(cards.size())
	if not _whole(cards, grounds):
		return false
	_me.own_cards.assign(cards)
	_me.own_lands.assign(grounds)
	_me.keep()
	changed.emit()
	return true


func deck_name(key: String = deck) -> String:
	return "랜덤 덱" if key == CHANCE else "내 덱" if key == OWN else str(_rules.ready[key]["name"])


## How strong the deck is in one number: attack and health of its units, and what the other cards cost, all with their
## levels. 0 for a deck of chance, nobody knows it before
func power() -> int:
	var sum := 0.0
	for id: String in hand() + charms() + lands():
		var c := _rules.cards[id]
		sum += ((c.hp / 10 + c.show / 10 * 3) * c.count if c.is_unit() else 60.0 + 20 * c.cost) * (1 + _rules.level_gain * (_me.level_of(id) - 1))
	return roundi(sum)


func _list(key: String, what: String) -> Array:
	if key == OWN:
		return _me.own_cards if what == "cards" else _me.own_lands
	return _rules.ready[key][what]


## The tribe that three of four units of the deck belong to, or "all"
func people() -> String:
	var tribes := hand().map(func(id: String) -> String: return _rules.cards[id].tribe if _rules.cards[id].is_unit() else "").filter(func(t: String) -> bool: return t != "")
	for t: String in _rules.tribes:
		if tribes and tribes.count(t) * 4 >= tribes.size() * 3:
			return t
	return "all"


## The units and spells of the hand; none for a deck of chance, nobody knows them yet
func hand() -> Array:
	return [] if deck == CHANCE else _list(deck, "cards").filter(func(id: String) -> bool: return not _is_charm(id))


## The enchantments that come after them
func charms() -> Array:
	return [] if deck == CHANCE else _list(deck, "cards").filter(_is_charm)


func lands() -> Array:
	return [] if deck == CHANCE else _list(deck, "lands")


## Everything for the next match, in the order of the hand; the last one of a deck of chance is its bonus
func dealt() -> Array[String]:
	return _rules.random_deck(_me.owned(_rules.cards.keys())) if deck == CHANCE else _rules.with_lands(_list(deck, "cards"), _list(deck, "lands"))


func _keep() -> void:
	Keeper.write(_file, {"deck": deck})
	changed.emit()
