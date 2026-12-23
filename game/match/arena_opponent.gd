extends RefCounted
## Computer player of the arena ladder. It only queues cards, like a person:
## its mana, its deck and the tiles it may use follow the normal rules. How
## well it plays comes from `skill` (see ladder.gd). Its choices depend only on
## the seed and the match, so a match can be replayed.

const MapPool = preload("map_pool.gd")
const DeckRing = preload("deck_ring.gd")

const FIRST_TICK := 40
const MILLI := 1000
const FRONT_ROW := 2 # rows behind the river where attacks start
const BACK_ROW := 4 # shooters and buildings stand further back
const DEEP_ROW := 4 # rows past the river on ground that a fallen tower opened
const STORM_WORTH := 2 # units a spell must hit, unless it kills one

var team: int
var _sim
var _skill: Dictionary
var _deck
var _rng := RandomNumberGenerator.new()
var _next := FIRST_TICK
var _turn := 0
var _wish := ""


func _init(p_sim, skill: Dictionary, seed_value: int, p_team: int = 1) -> void:
	_sim = p_sim
	_skill = skill
	team = p_team
	_deck = DeckRing.new(skill["deck"])
	_rng.seed = seed_value


func before_step(tick: int) -> void:
	if tick < _next:
		return
	var storm := _storm_target(tick)
	if storm.x >= 0:
		_play("firestorm", storm, tick)
		return
	var threat := _threat() if _skill["guard"] else -1
	if threat < 0 and _sim.mana_of(team) < _skill["save"] * MILLI:
		return
	var card := _card(tick, threat >= 0)
	if card == "":
		return
	var lane := threat if threat >= 0 else _attack_lane()
	var spot := _open_spot(card, lane) if threat < 0 else Vector2i(-1, -1)
	if spot.x < 0:
		spot = _spot(card, lane)
	if spot.x >= 0:
		_play(card, spot, tick)


func _play(card: String, spot: Vector2i, tick: int) -> void:
	_deck.play(_deck.ready_slot(card, tick), tick, _cost(card))
	_sim.queue_command({"tick": tick, "team": team, "card_id": card, "tile_x": spot.x, "tile_y": spot.y})
	_next = tick + _skill["pause"]


func _playable(card: String, tick: int) -> bool:
	return _sim.mana_of(team) >= _cost(card) and _deck.ready_slot(card, tick) >= 0


## The card to play now, or "". It picks a rested card at random and then waits
## until it can pay for it, so that expensive cards get their turn too.
## Buildings only help against attackers; spells are up to _storm_target().
func _card(tick: int, defending: bool) -> String:
	if not _fits(_wish, tick, defending):
		var can: Array = _deck.hand.filter(func(c): return _fits(c, tick, defending))
		_wish = can[_rng.randi() % can.size()] if not can.is_empty() else ""
	if _wish == "" or _sim.mana_of(team) < _cost(_wish):
		return ""
	var card := _wish
	_wish = ""
	return card


func _fits(card: String, tick: int, defending: bool) -> bool:
	if card == "" or _deck.ready_slot(card, tick) < 0:
		return false
	var kind: String = _sim.config["cards"][card]["kind"]
	return kind == "unit" or (kind == "building" and defending)


## Attackers start behind the river once the side tower of their road has fallen.
func _open_spot(card: String, lane: int) -> Vector2i:
	var arena = _sim.arena
	for t in _sim.towers():
		if t.team != team and t.tower_kind == "side" and t.lane == lane:
			return Vector2i(-1, -1)
	for slot in arena.tower_slots():
		if slot["team"] == team or slot["kind"] != "side" or slot["lane"] != lane:
			continue
		var r: Rect2i = slot["rect"]
		var y: int = arena.river_top / arena.tile - DEEP_ROW
		if team == 1:
			y = arena.rows - 1 - y
		var x: int = (r.position.x + r.size.x / 2) / arena.tile + _rng.randi_range(-1, 1)
		if _sim.play_problem(team, card, x, y) == "":
			return Vector2i(x, y)
	return Vector2i(-1, -1)


## Free tile on the road, shooters and buildings behind the others. (-1, -1)
## when a building finds no room.
func _spot(card: String, lane: int) -> Vector2i:
	var arena = _sim.arena
	var def: Dictionary = _sim.config["cards"][card]
	var building: bool = def["kind"] == "building"
	var back: bool = building or def["range"] > 2 * arena.tile
	var x: int = arena.bridge_center_x(lane) / arena.tile + _rng.randi_range(-1, 1)
	for shift in [0, 2, -2, 3, -3, 4, -4] if building else [0]:
		var y: int = arena.river_top / arena.tile - 1 - (BACK_ROW if back else FRONT_ROW)
		if team == 0:
			y = arena.rows - 1 - y
		var want := Vector2i(clampi(x + shift, 0, arena.cols - 1), y)
		var spot: Vector2i = MapPool.free_tiles(arena, team, [want])[0]
		if _sim.play_problem(team, card, spot.x, spot.y) == "":
			return spot
	return Vector2i(-1, -1)


## Tile where the fire spell hits enough enemies to be worth it, or (-1, -1).
func _storm_target(tick: int) -> Vector2i:
	if not "firestorm" in _deck.hand or not _playable("firestorm", tick):
		return Vector2i(-1, -1)
	var spell: Dictionary = _sim.config["cards"]["firestorm"]["spell"]
	var foes: Array = _sim.units().filter(func(u): return u.team != team and u.is_active())
	var best := Vector2i(-1, -1)
	var best_worth := STORM_WORTH - 1
	for f in foes:
		var tile := Vector2i(f.pos.x / _sim.arena.tile, f.pos.y / _sim.arena.tile)
		var at: Vector2i = _sim.arena.tile_center(tile.x, tile.y)
		var worth := 0
		for u in foes:
			var d: Vector2i = u.pos - at
			if d.x * d.x + d.y * d.y <= spell["radius"] * spell["radius"]:
				worth += 2 if u.hp <= spell["damage"] else 1
		if worth > best_worth:
			best = tile
			best_worth = worth
	return best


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
