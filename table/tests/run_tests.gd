extends SceneTree
## godot --headless --path table -s tests/run_tests.gd [-- 0/4]     (0/4: the first of four parts, to run them side by side)
## The rules must play out every match of golden.json exactly as the web prototype did.

var _failed := 0
var _passed := 0


func _initialize() -> void:
	var rules := Rules.open(UnitLibrary.read_blows())
	_check_cards(rules)
	_check_rules(rules)
	_check_draw(rules)
	_check_clock(rules)
	_check_chance(rules)
	rules.middle_draw = 0 # the web prototype does not have these rules
	rules.match_length = 3600
	rules.rush_time = 1200
	rules.rush_mana = 1
	rules.overtime = 0
	var games: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden.json"))
	var part := OS.get_cmdline_user_args()[0].split("/") if OS.get_cmdline_user_args() else PackedStringArray(["0", "1"])
	for i in range(int(part[0]), games.size(), int(part[1])):
		_check_match(rules, games[i])
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _ok(good: bool, what: String) -> void:
	if good:
		_passed += 1
	else:
		_failed += 1
		print("FAILED: ", what)


func _check_cards(rules: Rules) -> void:
	for id in rules.units:
		var c := rules.cards[id]
		_ok(c.is_unit() == not c.attacks.is_empty(), id + ": a unit has blows")
		for a in c.attacks:
			_ok(a.hits.all(func(h: AttackDef.Hit) -> bool: return h.tick < a.length), id + ": blows land before the move ends")
	for key: String in rules.ready:
		var list: Array = rules.ready[key]["cards"]
		_ok(list.size() == 11 and list.all(func(c: String) -> bool: return rules.cards.has(c)), key + ": a full deck")


func _check_rules(rules: Rules) -> void:
	var deck := rules.with_lands(rules.ready["own"]["cards"], ["land_forest", "land_wheat", "land_swamp"])
	var g := MatchSim.new(rules, rules.tables[0], 5, [deck, rules.tables[0]["ai"]["deck"]])
	_ok(g.problem(0, 8, 330, 487) == "resting", "lands rest at first")
	for i in 100:
		g.step()
	_ok(g.play(0, 8, 220, 325) == "middle_locked", "the middle needs two lands")
	_ok(g.play(0, 8, 330, 163) == "not_ours_to_lay", "no land on the other side")
	_ok(g.play(0, 8, 330, 487) == "", "a land on the own side")
	_ok(g.play(0, 0, 330, 163) == "not_ours", "no unit on a foreign land")
	_ok(g.play(0, 11, 330, 487) == "needs_unit", "an enchantment needs a unit")
	g.close()


func _check_draw(rules: Rules) -> void:
	var g := MatchSim.new(rules, rules.tables[0], 5, [rules.ready["own"]["cards"], rules.tables[0]["ai"]["deck"]])
	g.mana[0] = 10
	g.lands[3] = Land.new(3, "forest", 0)
	_ok(g.play(0, 0, 220, 325) == "", "a unit on the middle that is ours")
	var h: HandCard = g.hands[0][0]
	g.step()
	_ok(h.ready <= g.tick and h.gift == 1, "the owner of the middle draws the resting card")
	var had := g.mana[0]
	g.play(0, 0, 220, 325)
	_ok(g.mana[0] == had - rules.cards[h.card].cost + 1 and h.gift == 0, "a drawn card is one mana cheaper, once")
	g.step()
	_ok(h.ready > g.tick, "the next draw takes its time")
	g.close()


func _check_chance(rules: Rules) -> void:
	for i in 40:
		var deck := rules.random_deck()
		var twice := deck.any(func(id: String) -> bool: return deck.count(id) > 1)
		if deck.size() != 15 or twice or deck.filter(func(id: String) -> bool: return rules.cards[id].is_unit()).size() != 8 or rules.cards[deck[-1]].cost < 5:
			_ok(false, "a deck of chance: %s" % [deck])
			return
	_ok(true, "")


func _until(g: MatchSim, tick: int) -> void:
	while g.tick < tick and g.winner < 0:
		g.step()


func _check_clock(rules: Rules) -> void:
	var new_match := func() -> MatchSim: return MatchSim.new(rules, rules.tables[0], 5, [rules.ready["own"]["cards"], rules.tables[0]["ai"]["deck"]])
	var gain := func(g: MatchSim) -> float:
		g.mana[0] = 0
		g.step()
		return g.mana[0]
	var g: MatchSim = new_match.call()
	var slow: float = gain.call(g)
	_until(g, rules.match_length - rules.rush_time)
	_ok(is_equal_approx(gain.call(g), slow * 2), "mana comes twice as fast near the end")
	_until(g, rules.match_length)
	_ok(g.winner < 0 and g.extra, "as many lands: overtime")
	_ok(is_equal_approx(gain.call(g), slow * 3), "mana comes three times as fast in overtime")
	g.decks[1].hp -= 10
	_until(g, 99999)
	_ok(g.tick == rules.match_length + rules.overtime and g.winner == 0 and g.why == "time", "still as many lands: the healthier castle wins")
	g.close()
	g = new_match.call()
	g.decks[0].hp -= 500
	g.lands[2] = Land.new(2, "forest", 0)
	_until(g, 99999)
	_ok(g.tick == rules.match_length and g.winner == 0 and g.why == "lands", "more lands win after two minutes, whatever the castles")
	g.close()


func _check_match(rules: Rules, want: Dictionary) -> void:
	var table: Dictionary = rules.tables[int(want["table"])]
	var g := MatchSim.new(rules, table, int(want["seed"]), [want["deck"], table["ai"]["deck"]])
	var brains: Array[Bot] = [Bot.new(g, 0, {"pause": 60, "guard": true, "front": want["front"], "rush": want["rush"]}), Bot.new(g, 1, table["ai"])]
	var label := "match %d" % int(want["seed"])
	for snap: Array in want["snaps"]:
		while g.tick < int(snap[0]) and g.winner < 0:
			for b in brains:
				b.think()
			g.step()
			g.events.clear()
		var x := 0.0
		var y := 0.0
		var hp := 0.0
		for u in g.units:
			x += u.x
			y += u.y
			hp += u.hp
		var lands := ""
		for i in range(1, 6):
			lands += (g.lands[i].kind if g.lands[i].kind else "-")[0] + (str(g.lands[i].owner) if g.lands[i].owner >= 0 else "-")
		var have := [g.tick, g.units.size(), x, y, hp, g.mana[0], g.mana[1], g.decks[0].hp, g.decks[1].hp]
		for i in have.size():
			if absf(have[i] - snap[i]) > 2e-6:
				_ok(false, "%s, tick %d: %s instead of %s" % [label, g.tick, have, snap])
				g.close()
				return
		if lands != snap[9]:
			_ok(false, "%s, tick %d: lands %s instead of %s" % [label, g.tick, lands, snap[9]])
			g.close()
			return
	_ok(g.winner == int(want["winner"]) and g.why == want["why"], label + ": the same end")
	g.close()
