class_name Foe
extends RefCounted
## Whom the player meets in a match: a computer player with a people, a deck and a skill. Foes finds them.

var name: String ## invented, like the names of a book
var tongue: String ## of the name, as in Words.TONGUES
var level: int
var trophies: int
var tribe: String
var deck: Array[String] = []
var levels := {} ## of its cards
var castle_level := 1
var table: Dictionary ## where they meet
var map := Rules.USUAL ## how many lands lie there
var ours: String ## and one before ours
var laid: String ## a land that lies before their castle from the beginning; only in the lessons
var skill: Dictionary ## what Bot wants to know, and how fast the mana comes
var badge: String ## of the arena, see Arena.badges
var close := {} ## the numbers of Close and "until", for a match of the arena
var stage: int ## how much a victory brings, from 0


## One of the plain opponents of data/rules.json, for the tests
static func of_table(t: Dictionary) -> Foe:
	var f := Foe.new()
	f.table = t
	f.tribe = t["ai"]["foe"]
	f.deck.assign(t["ai"]["deck"])
	f.skill = t["ai"]
	return f
