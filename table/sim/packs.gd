class_name Packs
extends RefCounted
## What lies in a pack of cards. Every number is in data/shop.json. Knows nothing of money or of the screen.

const FILE := "res://data/shop.json"
const ANY := "any" ## the pack with the cards of every people
const LEGEND := 3

var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
var grades: Array = data["grades"]
var size := int(data["size"])
var least := int(data["least"]) ## the last card is at least this good
var neutral := int(data["neutral"]) ## so many cards of a people's pack belong to no people
var _cards: Dictionary[String, CardDef]
var _grade: Dictionary[String, int] = {}


func _init(rules: Rules) -> void:
	_cards = rules.cards
	for id in _cards:
		_grade[id] = 0
	for row: Array in [["rare", 1], ["epic", 2], ["legend", LEGEND]]:
		for id: String in data[row[0]]:
			_grade[id] = row[1]


static var _known: Dictionary = {} ## the grade of every card that is not common


## Also for those who have no Packs at hand
static func grade_of(card: String) -> int:
	if not _known:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for row: Array in [["rare", 1], ["epic", 2], ["legend", LEGEND]]:
			for id: String in d[row[0]]:
				_known[id] = row[1]
	return _known.get(card, 0)


func name_of(card: String) -> String:
	return _cards[card].name


func grade(card: String) -> int:
	return _grade[card]


## tribe: a people, "" for the cards without one, or ANY
func pool(tribe: String, grade_: int) -> Array[String]:
	return _cards.keys().filter(func(id: String) -> bool: return _grade[id] == grade_ and (tribe == ANY or _cards[id].tribe == tribe))


## How likely each grade is, 0 to 1; last: for the card that is at least so good
func odds(last: bool = false) -> Array[float]:
	var all := 0.0
	var out: Array[float] = []
	for i in grades.size():
		out.append(0.0 if last and i < least else float(grades[i]["odds"]))
		all += out[i]
	for i in out.size():
		out[i] /= all
	return out


## How many cards of a pack are at least so good: in a people's pack also one of the cards without a people
func sure(key: String) -> int:
	return 1 if key == ANY else 2


func pack(key: String) -> Dictionary:
	return data["packs"].filter(func(p: Dictionary) -> bool: return p["key"] == key)[0]


## The pack after the lessons: the first deck, lands and magic before the units. One of the guests, taken by chance, comes
## last and in place of the unit in `seat`; nobody comes while there are no guests, or to who passed over the lessons
func first_pack(guest: bool = true) -> Array[String]:
	var s: Dictionary = data["starter"]
	var out: Array[String] = []
	out.assign(s["lands"] + s["cards"].filter(func(id: String) -> bool: return not _cards[id].is_unit()) + s["cards"].filter(func(id: String) -> bool: return _cards[id].is_unit()))
	if guest and s["guests"]:
		out.erase(s["seat"])
		out.append((s["guests"] as Array).pick_random())
	return out


## The cards of one pack, the best last. A card comes twice only when there is no other of its grade
func open(key: String, dice: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	for i in size:
		var last := i == size - 1 or key != ANY and i == neutral - 1
		var from := pool("" if key != ANY and i < neutral else key, _roll(odds(last), dice))
		var fresh := from.filter(func(id: String) -> bool: return id not in out)
		var some: Array = fresh if fresh else from
		out.append(some[dice.randi_range(0, some.size() - 1)])
	var order := range(size)
	order.sort_custom(func(a: int, b: int) -> bool: return a < b if _grade[out[a]] == _grade[out[b]] else _grade[out[a]] < _grade[out[b]])
	var sorted: Array[String] = []
	sorted.assign(order.map(func(i: int) -> String: return out[i]))
	return sorted


## So many packs for this person: the cards are owned at once, nothing is lost if the game is closed before they are torn open.
## Each pack is a list of card, grade and whether it is the first of its kind
func deal(me: Profile, key: String, many: int, dice: RandomNumberGenerator) -> Array:
	return hand_out(me, range(many).map(func(_i: int) -> Array: return open(key, dice)))


## The same for packs whose cards are known: lists of cards
func hand_out(me: Profile, lists: Array) -> Array:
	var out := []
	for list: Array in lists:
		var pack_: Array[Dictionary] = []
		for id: String in list:
			pack_.append({"card": id, "grade": grade(id), "fresh": not me.cards.has(id)})
			me.gain([id])
		out.append(pack_)
	me.opened += lists.size()
	me.keep()
	return out


## One card of any people, as likely as in a pack
func one(dice: RandomNumberGenerator) -> String:
	var from := pool(ANY, _roll(odds(), dice))
	return from[dice.randi_range(0, from.size() - 1)]


static func _roll(odds_: Array[float], dice: RandomNumberGenerator) -> int:
	var x := dice.randf()
	for i in odds_.size():
		x -= odds_[i]
		if x < 0 and odds_[i] > 0:
			return i
	return odds_.size() - 1 if odds_[-1] > 0 else 0
