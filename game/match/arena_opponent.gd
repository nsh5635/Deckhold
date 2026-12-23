extends RefCounted
## Computer player of the arena ladder. It only queues cards, like a person:
## its mana, its deck and the tiles it may use follow the normal rules. How
## well it plays comes from `skill` (see ladder.gd). Its choices depend only on
## the seed and the match, so a match can be replayed.

const MapPool = preload("map_pool.gd")
const DeckRing = preload("deck_ring.gd")

const DECK := ["swordsman", "goblin_warrior", "swordsman", "goblin_warrior",
		"swordsman", "goblin_warrior", "swordsman", "goblin_warrior"]
const FIRST_TICK := 40
const MILLI := 1000
const FRONT_ROW := 2 # rows behind the river where attacks start

var team: int
var _sim
var _skill: Dictionary
var _deck
var _rng := RandomNumberGenerator.new()
var _next := FIRST_TICK
var _turn := 0


func _init(p_sim, skill: Dictionary, seed_value: int, p_team: int = 1) -> void:
	_sim = p_sim
	_skill = skill
	team = p_team
	_deck = DeckRing.new(DECK)
	_rng.seed = seed_value


func before_step(tick: int) -> void:
	if tick < _next:
		return
	var threat := _threat() if _skill["guard"] else -1
	if threat < 0 and _sim.mana_of(team) < _skill["save"] * MILLI:
		return
	var card := _card(tick)
	if card == "":
		return
	var arena = _sim.arena
	var lane := threat if threat >= 0 else _attack_lane()
	var x: int = arena.bridge_center_x(lane) / arena.tile + _rng.randi_range(-1, 1)
	var bank: int = arena.river_top / arena.tile - 1
	var y := bank - FRONT_ROW
	if team == 0:
		y = arena.rows - 1 - y
	var spot: Vector2i = MapPool.free_tiles(arena, team, [Vector2i(clampi(x, 0, arena.cols - 1), y)])[0]
	_deck.play(_deck.ready_slot(card, tick), tick, _cost(card))
	_sim.queue_command({"tick": tick, "team": team, "card_id": card, "tile_x": spot.x, "tile_y": spot.y})
	_next = tick + _skill["pause"]


## A random card that is rested and can be paid for, or "".
func _card(tick: int) -> String:
	var can: Array = []
	for card in ["swordsman", "goblin_warrior"]:
		if _sim.mana_of(team) >= _cost(card) and _deck.ready_slot(card, tick) >= 0:
			can.append(card)
	return can[_rng.randi() % can.size()] if not can.is_empty() else ""


func _cost(card: String) -> int:
	return _sim.config["cards"][card]["cost"]


## Road with the most attackers that nobody meets yet, or -1.
func _threat() -> int:
	var arena = _sim.arena
	var count: Array = []
	count.resize(arena.bridge_count())
	count.fill(0)
	var home: int = arena.SIDE_BOTTOM if team == 0 else arena.SIDE_TOP
	for u in _sim.units():
		if u.team == team:
			count[u.lane] -= 1
		elif arena.side_of(u.pos.y) in [home, arena.SIDE_RIVER]:
			count[u.lane] += 1
	var best := 0
	for i in count.size():
		if count[i] > count[best]:
			best = i
	return best if count[best] > 0 else -1


func _attack_lane() -> int:
	_turn += 1
	var n: int = _sim.arena.bridge_count()
	if not _skill["aim"]:
		return (_turn - 1) % n
	var hp: Array = []
	hp.resize(n)
	hp.fill(0) # a road without a side tower leads straight to the keep
	for t in _sim.towers():
		if t.team != team and t.tower_kind == "side":
			hp[t.lane] = t.hp
	return hp.find(hp.min()) if hp.min() != hp.max() else (_turn - 1) % n
