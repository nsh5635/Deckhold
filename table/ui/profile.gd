class_name Profile
extends RefCounted
## What a person has gathered: level, gold, gems, trophies, cards and the record, kept on the phone. data/rewards.json says how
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
var prizes := [] ## levels of the account whose prize was taken, see Ranks
var back := "" ## of the cards
var rim := "" ## round the picture
var title := "" ## under the name
var slot: int ## which of the own decks is the one below
var stock := [] ## the others: cards and lands
var dust: int ## of ground cards, see Dust
var trophies: int
var best: int ## the most trophies ever
var wins: int
var losses: int
var draws: int
var streak: int ## wins in a row
var read: int ## how many of the news were seen
var buzz := true ## the phone trembles when a card turns
var effects := 8 ## how loud, 0 to 10
var tunes := 7
var bigness := 1 ## how large words and buttons are: 0 small, 1 as made, 2 large
var tongue := "" ## a language of Words, "" for that of the phone
var cards := {} ## every card that is owned, and how many of it
var pitch := 0.4 ## how strong an opponent fits, 0 to 1, see Foes.after
var levels := {} ## of the cards that have grown; the others are at 1
var castle := "" ## the one that stands in the lobby and in the match
var castles := {} ## every castle that is owned, and how many of it
var castle_levels := {}
var streak_best: int
var opened: int ## packs of cards
var deeds := [] ## whose medals were taken
var lessons: int ## how many of the first matches, which teach the game, are done
var owed: int ## lessons that were passed over: who does them later still gets what they bring
var parcel := [] ## the cards of the first pack, until it has been opened
var arena: int ## how many stages of the arena are won
var sent: String ## the people of the deck from the send-off after the arena, "" before it
var arena_lost: int ## matches lost on the next one
var badge := "" ## of the arena, worn beside the name
var tips := {} ## how often each button of the match was explained, see Tip
var hints: int ## how often a card has said why it glows
var advice := true ## a card that would do much now glows
var tempo: int ## how fast a match goes, one of rules.tempos
var zooms := true ## the eye goes near when a great skill is used
var wide := false ## matches lie on their side
var tried: bool ## the presents of the trial version have been given
var film := false ## the opening was shown
var frames := true ## in the trial version: the pictures a second are shown during a match
var trial_cards: bool = Trial.data["open"] ## in the trial version: everything is open and gold without end
var met: int ## how many matches against opponents who were looked for
var own_cards := [] ## the person's own deck: units and spells, then the enchantments
var own_lands := []
const MUCH := 9999999 ## what the purse holds in the trial version
const NAME := 12 ## letters of a name, at most
var is_new := false ## this account has only just begun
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
	var old: Variant = Keeper.read(file)
	if old is Dictionary:
		for key in _kept():
			var v: Variant = (old as Dictionary).get(key)
			if v is String and get(key) is String or v is bool and get(key) is bool:
				set(key, v)
			elif v is Array and get(key) is Array or v is Dictionary and get(key) is Dictionary:
				set(key, v)
			elif v is float and get(key) is int:
				set(key, maxi(0, int(v)))
			elif v is float and get(key) is float:
				set(key, clampf(v, 0, 1))
		level = maxi(1, level)
		for q: Array in [[cards, 1], [levels, 2], [castles, 1], [castle_levels, 2]]: # numbers come back from the file as float
			_mend(q[0], q[1])
		if not (old as Dictionary).has("lessons"): # who played before there were any knows the game
			lessons = 99
		if not (old as Dictionary).has("arena"): # the arena came later: the switch begins as this version wants it
			trial_cards = Trial.data["open"]
	if castle not in Castles.keys():
		castle = Castles.data["start"]
	if not castles.get(castle):
		castles[castle] = 1
	is_new = not name
	if is_new:
		name = Words.of("용사%d") % randi_range(1000, 9999)
		keep()


static func _mend(list: Dictionary, least: int) -> void:
	for id: Variant in list.keys():
		if list[id] is float and list[id] >= least:
			list[id] = int(list[id])
		else:
			list.erase(id)


static func _kept() -> Array[String]:
	return ["name", "face", "level", "experience", "gold", "gems", "trophies", "best", "wins", "losses", "draws", "streak", "read", "buzz", "effects", "tunes", "bigness", "tongue", "cards", "levels", "met", "own_cards", "own_lands", "castle", "castles", "castle_levels",
		"streak_best", "opened", "deeds", "lessons", "owed", "parcel", "hints", "advice", "zooms", "tempo", "trial_cards", "frames", "film", "dust", "tried", "prizes", "back", "rim", "title", "slot", "stock", "pitch", "wide", "tips", "arena", "arena_lost", "badge", "sent"]


## Experience for the next level
func goal() -> int:
	var l: Dictionary = _rules["level"]
	return int(l["first"]) + int(l["more"]) * (level - 1)


## The match is over: winner 0 is the player, 2 is nobody; stage: how strong the opponent was, from 0.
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
	tally(winner)
	got["levels"] = _learn(got["exp"])
	keep()
	return got


## Counts a match into the record
func tally(winner: int) -> void:
	match winner:
		0:
			wins += 1
			streak += 1
			streak_best = maxi(streak_best, streak)
		1:
			losses += 1
			streak = 0
		_:
			draws += 1


## Experience; gives back how many levels it brought
func _learn(much: int) -> int:
	var up := 0
	experience += much
	while experience >= goal():
		experience -= goal()
		level += 1
		up += 1
	return up


## Something that is not from a match: gold, gems, dust, exp. Gives back the levels that came with it
func receive(what: Dictionary) -> int:
	gold += int(what.get("gold", 0))
	gems += int(what.get("gems", 0))
	dust += int(what.get("dust", 0))
	var up := _learn(int(what.get("exp", 0)))
	keep()
	return up


## How many of this card are owned
func count(card: String) -> int:
	return maxi(cards.get(card, 0), 1 if has_all() else 0)


func has_all() -> bool:
	return Trial.on and trial_cards


## Those of all these cards that are owned
func owned(all: Array) -> Array:
	return all.duplicate() if has_all() else cards.keys()


func has_castle(key: String) -> bool:
	return castles.get(key, 0) > 0 or has_all()


func castle_level(key: String) -> int:
	return castle_levels.get(key, 1)


func level_of(card: String) -> int:
	return levels.get(card, 1)


func gain(list: Array) -> void:
	for id: String in list:
		cards[id] = cards.get(id, 0) + 1


## what: gold or gems; how much of it can be spent
func purse(what: String) -> int:
	return MUCH if has_all() else get(what)


## A name the person has written, without what cannot be shown. False: nothing is left of it
func rename(wish: String) -> bool:
	var out := ""
	for i in wish.length():
		var c := wish.unicode_at(i)
		if c == 32 or c > 32 and Style.BOLD.has_char(c) or Style.BOLD.fallbacks.any(func(f: Font) -> bool: return c > 32 and f.has_char(c)):
			out += wish[i]
	out = out.strip_edges().left(NAME)
	if not out:
		return false
	name = out
	keep()
	return true


## what: gold or gems. False, and nothing is taken, when there is not enough
func pay(what: String, price: int) -> bool:
	if price < 0 or purse(what) < price:
		return false
	if has_all():
		return true
	set(what, get(what) - price)
	return true


static func news() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(NEWS))


func keep() -> void:
	var out := {}
	for key in _kept():
		out[key] = get(key)
	Keeper.write(_file, out)
	changed.emit()


## 1234567 as 1,234,567
static func number(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + s
