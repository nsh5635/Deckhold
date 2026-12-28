extends SceneTree
## godot --headless --path table -s tests/run_tests.gd [-- 0/4]     (0/4: the first of four parts, to run them side by side)
## The rules must play out every match of golden.json exactly as the web prototype did.

var _failed := 0
var _passed := 0


func _initialize() -> void:
	var rules := Rules.open(UnitLibrary.read_blows())
	_check_cards(rules)
	_check_pictures(rules)
	_check_letters()
	_check_profile()
	_check_rules(rules)
	_check_draw(rules)
	_check_clock(rules)
	_check_chance(rules)
	_check_lands(rules)
	_check_wealth(rules)
	rules.land_mana = 0
	rules.first_owns = false
	rules.last["mana"] = 1.7
	rules.last["behind"] = 1.4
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


## The words stand in the pictures of the cards: they must be painted again when a card changes
func _check_pictures(rules: Rules) -> void:
	var painted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/cards/painted.json"))
	for id: String in rules.cards:
		var c := rules.cards[id]
		var said := "|".join([c.name, str(c.cost), str(roundi(c.show / 10)), str(roundi(c.hp / 10)), c.text])
		_ok(painted.get(id) == said, "%s: its picture says something else; run tools/cards/make_cards.py" % id)


## Our letters are only a part of the font
func _check_letters() -> void:
	var words := ""
	for folder: String in ["ui", "data"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.get_extension() in ["gd", "json"]:
				words += FileAccess.get_file_as_string("res://%s/%s" % [folder, file])
	var none := ""
	for i in words.length():
		var c := words.unicode_at(i)
		if c > 127 and not (Style.BOLD.has_char(c) and Style.TEXT.has_char(c)) and not none.contains(words[i]):
			none += words[i]
	_ok(none == "", "letters that the font does not have: " + none)


func _check_profile() -> void:
	const FILE := "user://profile_test%d.json"
	var file := FILE % OS.get_process_id()
	var me := Profile.new(file)
	_ok(me.level == 1 and me.gold == 600 and me.gems == 20 and me.trophies == 0, "a new account")
	var got := me.settle(1, 0)
	_ok(got["gold"] == 40 and me.trophies == 0 and me.losses == 1, "a lost match brings a little and takes no trophy that is not there")
	got = me.settle(0, 2)
	_ok(got == {"gold": 186, "exp": 31, "gems": 3, "trophies": 20, "levels": 0} and me.gold == 826 and me.gems == 23, "a won match: %s" % got)
	me.settle(2, 1)
	_ok(me.trophies == 20 and me.draws == 1 and me.streak == 1, "a draw")
	me.experience = 99
	_ok(me.settle(1, 1)["levels"] == 1 and me.level == 2 and me.experience == 7 and me.goal() == 120 and me.trophies == 15, "the next level")
	var again := Profile.new(file)
	_ok(again.level == 2 and again.gold == me.gold and again.name == me.name and again.best == 20, "kept")
	DirAccess.remove_absolute(file)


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
		if deck.size() != 17 or twice or deck.filter(func(id: String) -> bool: return rules.cards[id].is_unit()).size() != 8 or rules.cards[deck[-1]].cost < 5:
			_ok(false, "a deck of chance: %s" % [deck])
			return
	_ok(true, "")


## What each of the five new lands does to those who stand on it
func _check_lands(rules: Rules) -> void:
	for key: String in rules.ready:
		var five: Array = rules.ready[key]["lands"]
		_ok(five.size() == 5 and five.all(func(c: String) -> bool: return rules.cards.has(c) and rules.lands.has(rules.cards[c].land)), key + ": five lands")
	var on := func(kind: String, owner: int) -> MatchSim:
		var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
		g.lands[2] = Land.new(2, kind, owner)
		return g
	var stand := func(g: MatchSim, team: int, card: String) -> Body:
		var u := g._add(team, card, 2, rules.places[2].x, rules.places[2].y)
		u.spawn = 0
		return u
	var g: MatchSim = on.call("lava", 0)
	var foe: Body = stand.call(g, 1, "zombie")
	_until(g, 20)
	_ok(is_equal_approx(foe.max_hp - foe.hp, 20), "lava burns 2 in a second")
	g.close()
	g = on.call("lava", 1)
	foe = stand.call(g, 1, "zombie")
	_until(g, 20)
	_ok(foe.hp == foe.max_hp, "lava spares its owner")
	g.close()
	g = on.call("crystal", 0)
	var own: Body = stand.call(g, 0, "zombie")
	own.hp -= 100
	_until(g, 20)
	_ok(is_equal_approx(own.max_hp - own.hp, 80), "the crystal cave mends 2 in a second")
	g.close()
	g = on.call("storm", 0)
	foe = stand.call(g, 1, "zombie")
	var small: Body = stand.call(g, 1, "goblin_knifer")
	g.tick = MatchSim.BOLT - 1
	g.step()
	_ok(is_equal_approx(foe.max_hp - foe.hp, 60) and small.hp == small.max_hp, "the storm strikes the strongest foe")
	g.close()
	g = on.call("desert", 0)
	var bow: Body = stand.call(g, 1, "elf_archer")
	own = stand.call(g, 0, "elf_archer")
	_ok(g._reach(bow, own) < g._reach(own, bow) - 40, "bows of the foe do not reach far in the desert")
	g.close()
	g = on.call("graveyard", 0)
	foe = stand.call(g, 1, "swordsman")
	foe.hp = 0
	g.step()
	_ok(g.units.size() == 1 and g.units[0].team == 0 and g.units[0].card == "zombie", "who falls in the graveyard rises for its owner")
	foe = stand.call(g, 1, "swordsman")
	foe.hp = 0
	g.step()
	_ok(g.units.size() == 1, "but not twice in a row")
	_until(g, MatchSim.RISEN + 5)
	_ok(g.units.is_empty(), "and lies down again")
	g.close()


## The more lands, the faster the mana; the first card on the middle takes it
func _check_wealth(rules: Rules) -> void:
	var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie", "land_ice"], ["zombie", "land_ice"]])
	_ok(is_equal_approx(g.wealth(0), 1.15), "one land: 15% more mana")
	g.tick = 200
	_ok(g.play(0, 1, 220, 325) == "middle_locked", "the middle needs two lands")
	g.lands[2] = Land.new(2, "forest", 0)
	_ok(g.play(0, 1, 220, 325) == "" and g.lands[3].owner == 0, "who lays the middle first owns it")
	_ok(is_equal_approx(g.wealth(0), 1.45), "three lands: 45% more mana")
	g.lands[3] = Land.new(3, "ice", -1)
	g.mana[1] = 10
	_ok(g.play(1, 0, 220, 325) == "not_ours", "one land is too few to take it")
	g.mana[0] = 10
	_ok(g.play(0, 0, 220, 325) == "" and g.lands[3].owner == 0, "the first unit on a free middle takes it")
	g.close()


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
	var g := MatchSim.new(rules, table, int(want["seed"]), [want["deck"], want["foe"]])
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
