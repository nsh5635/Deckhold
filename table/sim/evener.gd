class_name Evener
extends RefCounted
## Keeps a match against the computer close: its mana comes a little faster while it is behind and slower while it is ahead.
## How much: "even" in data/foes.json. It never touches the cards, the units or the player's own mana.

const EACH := 10 ## ticks between two looks
var _g: MatchSim
var _base: float
var _how: Dictionary


func _init(g: MatchSim, skill: Dictionary) -> void:
	_g = g
	_base = float(skill.get("mana", 1))
	_how = skill.get("even", {})
	g.gush[1] = _base


## How far the player is ahead, about -1 to 1: castles and lands
static func lead(g: MatchSim) -> float:
	var all := maxi(1, g.count(0) + g.count(1))
	return maxf(0, g.decks[0].hp / g.decks[0].max_hp) - maxf(0, g.decks[1].hp / g.decks[1].max_hp) + 0.5 * (g.count(0) - g.count(1)) / all


func run() -> void:
	if _how and _g.tick % EACH == 0:
		_g.gush[1] = _base * clampf(1 + float(_how["pull"]) * lead(_g), float(_how["least"]), float(_how["most"]))
