extends RefCounted
## The arena ladder: which map each arena uses, how strong its opponent is and
## where the player stands. Winning moves one arena up; losing or a draw stays.
## Opponents follow the same rules as the player (mana, resting cards).

const MapPool = preload("res://game/match/map_pool.gd")

const FILE := "user://ladder.cfg"
## pause: ticks between two decisions. save: mana it waits for before it sends
## an attack. guard: meets attackers on their road. aim: attacks the road where
## the player's towers are weakest instead of taking turns.
const ARENAS := [
	{"map": "classic", "pause": 320, "save": 0, "guard": false, "aim": false},
	{"map": "one_bridge", "pause": 240, "save": 0, "guard": false, "aim": false},
	{"map": "open_field", "pause": 180, "save": 0, "guard": false, "aim": false},
	{"map": "diagonal", "pause": 140, "save": 0, "guard": true, "aim": false},
	{"map": "wide_narrow", "pause": 100, "save": 0, "guard": true, "aim": false},
	{"map": "front_keep", "pause": 80, "save": 3, "guard": true, "aim": false},
	{"map": "three_roads", "pause": 20, "save": 5, "guard": true, "aim": true},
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
