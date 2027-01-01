class_name Rules
extends RefCounted
## Every number of the game, read from data/rules.json. A unit that has its own
## folder in units/ may bring its own blows, so that they fit its movements.

const TPS := 20
const FILE := "res://data/rules.json"
const OWN_DECK := 0 ## node of team 0's deck; lands are 1 to 5
const FOE_DECK := 6 ## node of team 1's deck
const USUAL := "five" ## the map of a match that names none

class Place:
	var x: float
	var y: float
	var w: float
	var h: float

class Step:
	var to: int
	var via: float ## x of the slow way round, 0 for the straight way
	var length: float

var cards: Dictionary[String, CardDef] = {}
var units: Array[String] = [] ## what the hand can hold
var spurs := {"tempo": [], "hurry": [], "cheer": [], "jolt": [], "sip": []} ## the cards that drive on their friends, by power
var lands: Dictionary = {}
var tribes: Dictionary = {}
var bonds: Dictionary = {}
var ready: Dictionary = {}
var tables: Array = []
var places: Array[Place] = []
var next: Array[Array] = [] ## node -> Array of Step
var edges: Array = []
var maps: Dictionary = {}
var map: Dictionary = {} ## the one that is played now

var capture: int
var match_length: int
var rest_per_mana: int
var land_rest: int
var land_first: int
var link_by: int
var rush_time: int
var rush_deck: float
var rush_mana: float ## mana fills so many times faster at the end
var land_mana: float ## every land makes the mana come so much faster
var flyers_take: bool ## a flyer takes a land on which nobody stands; else he hangs over it for ever when he is alone
var first_owns: bool ## the first card on the middle makes it one's own; else someone has to stay there
var overtime: int ## added when both hold as many lands. 0 = never: then health decides before lands, as in the web rules
var overtime_mana: float
var middle_needs: int
var middle_gift: float ## mana for whoever lays the middle; mana["gift"] is for the other lands
var middle_draw: int ## every so many ticks the owner of the middle draws a card; 0 = never. Only in this table, not in the web rules
var aura_cost: Array[int] = []
var cast: int ## so many ticks the card is seen going to pieces before its magic works
var whole: bool ## magic works on the whole battlefield, and every magic card only once
var hand: int ## units and spells of a deck
var charms: int ## its enchantments, at most
var charms_least: int ## an own deck may have fewer of them, and so many more units
var grounds: int ## its lands
var tempos: Array = [] ## how fast everything goes in a match, as the person chooses it: as made, a little slower, slower
var mana: Dictionary = {}
var deck: Dictionary = {}
var last: Dictionary = {}
var sight: float
var taunt: float
var pierce: float
var outer_speed: float
var area_more: float ## a blow all round reaches so much farther than the web rules say, as the arms of this table do
var spin_walks: bool ## who spins goes on towards his foe
var greet: int ## who meets his first foe stands still for so many ticks, everybody as long; 0 = never
var slide: float ## how far beside a place a card may fall and still go there
var level_gain: float ## a card is so much stronger with every level
var all_fall: bool ## who is killed by the end of another has his own end too


## `blows`: card id -> attacks of the unit's own folder. `later`: also the cards that wait for their 3D body; only the tests ask for them
static func open(blows: Dictionary = {}, later := false) -> Rules:
	var rules := Rules.new()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if later:
		(d["cards"] as Dictionary).merge(d["later"])
		(d["units"] as Array).append_array((d["later"] as Dictionary).keys())
	rules._read(d)
	for id: String in blows:
		if rules.cards.has(id):
			rules.cards[id].set_attacks(blows[id])
	return rules


func _read(d: Dictionary) -> void:
	for id: String in d["cards"]:
		cards[id] = CardDef.parse(id, d["cards"][id])
		for power: String in spurs:
			if cards[id].get(power) > 0:
				spurs[power].append(id)
	units.assign(d["units"])
	lands = d["lands"]
	tribes = d["tribes"]
	bonds = d["bonds"]
	ready = d["ready"]
	tables = d["tables"]
	maps = d["maps"]
	var n: Dictionary = d["numbers"]
	capture = int(n["capture"])
	match_length = int(n["match"])
	rest_per_mana = int(n["rest_per_mana"])
	land_rest = int(n["land_rest"])
	land_first = int(n["land_first"])
	link_by = int(n["link_by"])
	rush_time = int(n["rush"]["time"])
	rush_deck = float(n["rush"]["deck"])
	rush_mana = float(n["rush"]["mana"])
	overtime = int(n["overtime"]["time"])
	overtime_mana = float(n["overtime"]["mana"])
	middle_draw = int(n["middle_draw"])
	middle_gift = float(n["middle_gift"])
	aura_cost.assign((n["aura_cost"] as Array).map(func(v: float) -> int: return int(v)))
	hand = int(n["hand"])
	charms = int(n["charms"])
	charms_least = int(n["charms_least"])
	grounds = int(n["lands"])
	tempos = n["tempos"]
	mana = n["mana"]
	first_owns = bool(n["first_owns"])
	flyers_take = bool(n["flyers_take"])
	land_mana = float(mana["land"])
	deck = n["deck"]
	last = n["last"]
	sight = float(n["sight"])
	taunt = float(n["taunt"])
	pierce = float(n["pierce"])
	outer_speed = float(n["outer_speed"])
	area_more = float(n["area_more"])
	spin_walks = bool(n["spin_walks"])
	greet = int(n["greet"])
	level_gain = float(n["level_gain"])
	slide = float(n["slide"])
	whole = bool(n["whole"])
	cast = int(n["cast"])
	for id in cards:
		cards[id].once = whole if cards[id].is_magic() else cards[id].is_unit() and int(n["once"]) > 0 and Packs.grade_of(id) >= int(n["once"])
	all_fall = bool(n["all_fall"])
	spread(USUAL)


## Another map: where the lands lie, how many there are and what joins them. Before the match begins
func spread(which: String) -> void:
	map = maps[which]
	middle_needs = int(map["middle_needs"])
	edges = map["edges"]
	places.clear()
	next.clear()
	for row: Dictionary in map["places"]:
		var p := Place.new()
		p.x = row["x"]
		p.y = row["y"]
		p.w = row["w"]
		p.h = row["h"]
		places.append(p)
		next.append([])
	for row: Array in edges:
		var a := int(row[0])
		var b := int(row[1])
		var via := float(row[2]) if row.size() > 2 else 0.0
		var dx := places[a].x - places[b].x
		var dy := places[a].y - places[b].y
		var length := sqrt(dx * dx + dy * dy) / (outer_speed if via > 0 else 1.0)
		_link(a, b, via, length)
		_link(b, a, via, length)


## Whether this map has a land there
func lies(n: int) -> bool:
	return n >= 1 and n <= 5 and places[n].w > 0


func _link(from: int, to: int, via: float, length: float) -> void:
	var s := Step.new()
	s.to = to
	s.via = via
	s.length = length
	next[from].append(s)


func home(team: int) -> int:
	return FOE_DECK if team == 1 else OWN_DECK


func near(team: int) -> Array[int]:
	var out: Array[int] = []
	out.assign((map["near"][team] as Array).map(func(n: float) -> int: return int(n)))
	return out


func inside(n: int, x: float, y: float, margin: float = 0.0) -> bool:
	var p := places[n]
	return absf(x - p.x) <= p.w / 2 - margin and absf(y - p.y) <= p.h / 2 - margin


## A deck of chance for one match, from these cards or from all: units and attack magic, enchantments, if
## possible of peoples that are in it, lands, and as the last card one of the strong ones as a bonus
func random_deck(from: Array = cards.keys()) -> Array[String]:
	var all := units.filter(func(id: String) -> bool: return cards[id].is_unit() and id in from)
	var strong := all.filter(func(id: String) -> bool: return cards[id].cost >= 5)
	var bonus: String = strong.pick_random()
	all.erase(bonus)
	var picked: Array = []
	while picked.is_empty() or picked.filter(func(id: String) -> bool: return cards[id].cost <= 3).size() < 4: # something to begin with
		all.shuffle()
		picked = all.slice(0, hand - 1)
	var some := from.filter(func(id: String) -> bool: return cards[id].aura > 0)
	some.shuffle()
	var kin := func(id: String) -> bool: return picked.any(func(u: String) -> bool: return cards[u].tribe == cards[id].tribe)
	some = some.filter(kin) + some.filter(func(id: String) -> bool: return not kin.call(id))
	var earth := from.filter(func(id: String) -> bool: return cards[id].land != "")
	earth.shuffle()
	return with_lands(picked + [attacks(from).pick_random()] + some.slice(0, charms) + [bonus], earth.slice(0, grounds))


## The attack magic among these cards
func attacks(from: Array) -> Array:
	return from.filter(func(id: String) -> bool: return cards[id].is_attack())


## Whether these cards are enough for a deck of chance
func can_chance(from: Array) -> bool:
	var many := func(which: Callable) -> int: return from.filter(func(id: String) -> bool: return which.call(cards[id])).size()
	return not attacks(from).is_empty() and many.call(func(c: CardDef) -> bool: return c.is_unit()) >= hand + 2 \
		and many.call(func(c: CardDef) -> bool: return c.is_unit() and c.cost >= 5) >= 1 and many.call(func(c: CardDef) -> bool: return c.is_unit() and c.cost <= 3) >= 4 \
		and many.call(func(c: CardDef) -> bool: return c.aura > 0) >= charms and many.call(func(c: CardDef) -> bool: return c.land != "") >= grounds


## All cards and the lands of a ready deck, in the order of the hand: the lands lie before the enchantments
func with_lands(list: Array, own_lands: Array) -> Array[String]:
	var out: Array[String] = []
	var at := list.find_custom(func(id: String) -> bool: return cards[id].aura > 0)
	at = at if at >= 0 else mini(hand, list.size())
	out.assign(list.slice(0, at) + own_lands + list.slice(at))
	return out
