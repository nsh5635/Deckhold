extends RefCounted
## The arena ladder: which map each arena uses, how strong its opponent is and
## where the player stands. Winning moves one arena up; losing or a draw stays.
## Opponents follow the same rules as the player (mana, resting cards).

const MapPool = preload("res://game/match/map_pool.gd")

const FILE := "user://ladder.cfg"
## pause: ticks between two decisions. save: mana it waits for before it sends
## an attack. guard: meets attackers on their road. aim: attacks the road where
## the player's towers are weakest instead of taking turns.
## deck: its cards; new kinds join on the way up. Like the player it holds every
## card at once and a played one rests.
const S := "swordsman"
const G := "goblin_warrior"
const A := "wall_archer"
const POST := "watch_post"
const FIRE := "firestorm"
const ARENAS := [
	{"map": "classic", "pause": 320, "save": 0, "guard": false, "aim": false, "deck": [S, G]},
	{"map": "one_bridge", "pause": 240, "save": 0, "guard": false, "aim": false, "deck": [S, G, A]},
	{"map": "open_field", "pause": 180, "save": 0, "guard": false, "aim": false, "deck": [S, G, A]},
	{"map": "diagonal", "pause": 165, "save": 0, "guard": true, "aim": false, "deck": [S, G, A, POST]},
	{"map": "wide_narrow", "pause": 140, "save": 0, "guard": true, "aim": false, "deck": [S, G, A, POST]},
	{"map": "front_keep", "pause": 125, "save": 0, "guard": true, "aim": false, "deck": [S, G, A, POST, FIRE]},
	{"map": "three_roads", "pause": 120, "save": 0, "guard": true, "aim": true, "deck": [S, G, A, POST, FIRE]},
]


static func top() -> int:
	return ARENAS.size()


## Arena numbers start at 1.
static func info(arena: int) -> Dictionary:
	return ARENAS[clampi(arena, 1, top()) - 1]


static func title(arena: int) -> String:
	return "아레나 %d · %s" % [arena, MapPool.NAMES[info(arena)["map"]]]


static func after(arena: int, won: bool) -> int:
	return clampi(arena + (1 if won else 0), 1, top())


static func load_arena(file: String = FILE) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return 1
	var n = cfg.get_value("ladder", "arena", 1)
	return clampi(n, 1, top()) if n is int else 1


static func save_arena(arena: int, file: String = FILE) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ladder", "arena", arena)
	cfg.save(file)
