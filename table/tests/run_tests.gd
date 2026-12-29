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
	_check_tongues(rules)
	_check_profile()
	_check_packs(rules)
	_check_own_cards(rules)
	_check_buzz()
	_check_sounds()
	_check_blows(rules)
	_check_rules(rules)
	_check_draw(rules)
	_check_clock(rules)
	_check_chance(rules)
	_check_lands(rules)
	_check_dragons(rules)
	_check_wealth(rules)
	rules.land_mana = 0
	rules.first_owns = false
	rules.last["mana"] = 1.7
	rules.last["behind"] = 1.4
	rules.cards["bat"].fly = false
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
			if file.get_extension() in ["gd", "json"] and file != "words.gd":
				words += FileAccess.get_file_as_string("res://%s/%s" % [folder, file])
	var none := ""
	for i in words.length():
		var c := words.unicode_at(i)
		if c > 127 and not (Style.BOLD.has_char(c) and Style.TEXT.has_char(c)) and not none.contains(words[i]):
			none += words[i]
	_ok(none == "", "letters that the font does not have: " + none)
	none = ""
	for i in words.length():
		var c := words.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3 and not Goth.SERIF.has_char(c) and not none.contains(words[i]):
			none += words[i]
	_ok(none == "", "letters that the font of the headings does not have: " + none)


## Every word on the screen is said in every language, with letters that its fonts have, and the pictures of the cards too.
## After a new word: a line in data/tongues/words.json, then tools/fonts.py; after a new card: tools/cards/words.<language>.json
func _check_tongues(rules: Rules) -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Words.FILE))
	var hangul := RegEx.create_from_string("[가-힣]")
	var mark := RegEx.create_from_string("%[ds%]")
	var marks := func(text: String) -> Array: return mark.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())
	for word: String in all:
		var said: Array = all[word]
		_ok(said.size() == Words.TONGUES.size() - 1 and said.all(func(t: String) -> bool: return t != "" and not hangul.search(t) and marks.call(t) == marks.call(word)), "in other languages: " + word)
	var seen: Array[String] = []
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for folder: String in ["ui", "view"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.get_extension() == "gd" and file not in ["start_view.gd", "words.gd"]:
				for line in FileAccess.get_file_as_string("res://%s/%s" % [folder, file]).split("\n"):
					if not line.strip_edges().begins_with("#") and "\"을\"" not in line: # the ending of Korean words
						for m in literal.search_all(line.get_slice(" # ", 0).get_slice(" ## ", 0)):
							seen.append(m.get_string(1).c_unescape())
	for file: String in ["menus", "news", "shop"]:
		_words_in(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)), seen)
	for c: CardDef in rules.cards.values():
		seen.append(c.name)
	for d: Dictionary in rules.lands.values() + rules.bonds.values().filter(func(b: Variant) -> bool: return b is Dictionary) + rules.ready.values() + rules.tables:
		for key: String in ["name", "ours", "theirs"]:
			seen.append(d.get(key, ""))
	seen.append_array(rules.tribes.values())
	for word in seen:
		if hangul.search(word) and not all.has(word) and word != "용사%d": # Words.who
			_ok(false, "no other language says: " + word)
	for i in range(1, Words.TONGUES.size()):
		var tongue: String = Words.TONGUES[i][0]
		Words.use(tongue)
		var none := ""
		for word: String in all:
			for font: FontFile in [Style.BOLD, Style.TEXT, Goth.SERIF]:
				for letter: String in all[word][i - 1]:
					var has := func(f: Font) -> bool: return f.has_char(letter.unicode_at(0))
					if letter.unicode_at(0) > 32 and not has.call(font) and not font.fallbacks.any(has) and letter not in none:
						none += letter
		_ok(none == "", "%s: letters that its fonts do not have: %s; run tools/fonts.py" % [tongue, none])
		var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/cards/words.%s.json" % tongue))
		var painted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/cards/%s/painted.json" % tongue))
		for id: String in rules.cards:
			var c := rules.cards[id]
			var w: Dictionary = words[id]
			var said := "|".join([c.name, str(c.cost), str(roundi(c.show / 10)), str(roundi(c.hp / 10)), c.text, w["name"], w["short"], w["story"], w["text"]])
			_ok(painted.get(id) == said and all[c.name][i - 1] == w["name"], "%s in %s: its picture says something else; run tools/cards/make_cards.py" % [id, tongue])
			_ok(["full", "face"].all(func(kind: String) -> bool: return ResourceLoader.exists("res://art/cards/%s/%s_%s.webp" % [tongue, id, kind])), "%s in %s: its pictures" % [id, tongue])
	Words.use(Words.HOME)
	for q: Array in [["ko_KR", "ko"], ["en_US", "en"], ["ja_JP", "ja"], ["zh_CN", "zh_CN"], ["zh_Hans_CN", "zh_CN"], ["zh_TW", "zh_TW"], ["zh_Hant_TW", "zh_TW"], ["zh-Hant-HK", "zh_TW"], ["zh_Hans_HK", "zh_CN"], ["zh", "zh_CN"], ["fr_FR", "en"]]:
		_ok(Words.guess(q[0]) == q[1], "a phone in %s begins in %s" % q)
	_ok(Words.who("용사1234") == "용사1234" and Words.of("땅") == "땅", "Korean stays as it is")


func _words_in(what: Variant, into: Array[String]) -> void:
	if what is String:
		into.append(what)
	elif what is Array or what is Dictionary:
		for key: Variant in what:
			if what is Array:
				_words_in(key, into)
			elif key != "_":
				_words_in(what[key], into)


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


## Ten cards, one of them good, and a people's pack holds that people and two cards of none
func _check_packs(rules: Rules) -> void:
	var packs := Packs.new(rules)
	var counts := [0, 0, 0, 0]
	for id: String in rules.cards:
		counts[packs.grade(id)] += 1
	_ok(counts == [25, 15, 10, 9], "how many cards each grade has: %s" % [counts])
	for row: String in ["rare", "epic", "legend"]:
		_ok((packs.data[row] as Array).all(func(id: String) -> bool: return rules.cards.has(id)), row + ": all are cards")
	for last: bool in [false, true]:
		var sum := 0.0
		for x in packs.odds(last):
			sum += x
		_ok(is_equal_approx(sum, 1), "the odds are whole")
	_ok(packs.odds(true)[0] == 0, "the last card is never a common one")
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for p: Dictionary in packs.data["packs"]:
		var key: String = p["key"]
		for g in packs.grades.size():
			_ok(not packs.pool(key, g).is_empty() and not packs.pool("", g).is_empty(), "%s: there are cards of grade %d" % [key, g])
		var seen := [0, 0, 0, 0]
		var wrong := ""
		for i in 1000:
			var cards := packs.open(key, dice)
			if cards.size() != 10 or packs.grade(cards[-1]) < packs.least:
				wrong = "%s" % [cards]
			if key != Packs.ANY:
				var none := cards.filter(func(id: String) -> bool: return rules.cards[id].tribe == "").size()
				if none != packs.neutral or not cards.all(func(id: String) -> bool: return rules.cards[id].tribe in ["", key]):
					wrong = "%s" % [cards]
			for id in cards:
				seen[packs.grade(id)] += 1
		_ok(wrong == "", "%s: a wrong pack %s" % [key, wrong])
		for g in 4:
			var want := (packs.odds()[g] * 9 + packs.odds(true)[g]) / 10
			_ok(absf(seen[g] / 10000.0 - want) < 0.02, "%s: grade %d comes as often as the sheet says: %.3f, %.3f" % [key, g, seen[g] / 10000.0, want])


## Who begins gets the first deck, who played before keeps the old ones, and only owned cards can be played
func _check_own_cards(rules: Rules) -> void:
	var file := "user://own_test%d.json" % OS.get_process_id()
	var chosen := "user://own_choice%d.json" % OS.get_process_id()
	var packs := Packs.new(rules)
	var starter: Dictionary = packs.data["starter"]
	var me := Profile.new(file)
	var choice := Choice.new(rules, me, starter, chosen)
	_ok(me.cards.size() == 16 and me.own_cards == starter["cards"] and choice.deck == Choice.OWN, "the first deck")
	_ok(me.cards.keys().all(func(id: String) -> bool: return packs.grade(id) <= 1), "is made of plain and rare cards")
	_ok(choice.dealt().size() == 16 and choice.dealt().all(func(id: String) -> bool: return me.count(id) > 0), "and can be played")
	for tribe: String in rules.tribes:
		_ok(not choice.can(tribe) and choice.missing(tribe).size() > 0, tribe + ": locked at first")
	_ok(choice.others("scout").is_empty(), "nothing to change yet")
	me.gain(["vampire", "land_lava", "cloak"])
	_ok(choice.others("scout") == ["vampire"] and choice.others("land_ice") == ["land_lava"] and choice.others(me.own_cards[8]) == ["cloak"], "a card changes only for one of its kind")
	choice.swap("scout", "vampire")
	_ok("vampire" in me.own_cards and "scout" not in me.own_cards and me.count("scout") == 1, "changed, and the old one is still owned")
	var again := Profile.new(file)
	_ok(again.cards == me.cards and Choice.new(rules, again, starter, chosen).hand() == choice.hand(), "kept")
	again.own_cards[0] = "mace_knight"
	Choice.new(rules, again, starter, chosen)
	_ok(again.own_cards == starter["cards"], "a deck with a card that is not owned is put right")
	_ok(not me.pay("gold", 601) and me.gold == 600 and me.pay("gold", 600) and me.gold == 0 and not me.pay("gems", -5), "nobody pays what is not there")
	me.gain(rules.cards.keys())
	_ok(choice.decks().all(choice.can) and me.count("vampire") == 2, "with every card every deck is open")
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(chosen)
	# an account of the version before, in which every card was free
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify({"name": "가나", "gold": 1234, "level": 3}))
	FileAccess.open(chosen, FileAccess.WRITE).store_string(JSON.stringify({"deck": "goblin", "table": 2}))
	me = Profile.new(file)
	choice = Choice.new(rules, me, starter, chosen)
	_ok(me.gold == 1234 and me.level == 3 and choice.table == 2, "an old account keeps what it had")
	_ok(choice.deck == "goblin" and choice.can("goblin") and me.own_cards == rules.ready["own"]["cards"], "and its decks")
	_ok(me.cards.values().all(func(n: int) -> bool: return n == 1), "each card once")
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(chosen)
	# decks of chance out of few cards
	_ok(not rules.can_chance(starter["cards"] + starter["lands"]), "the first cards are too few for a deck of chance")


func _check_buzz() -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Buzzer.FILE))
	for what: String in ["tap", "gather", "tear", "burst", "common", "rare", "epic", "legend_wait", "legend", "collect"]:
		_ok(all.has(what) and (all[what] as Array).all(func(s: Dictionary) -> bool: return s["ms"] > 0 and s["strength"] > 0 and s["strength"] <= 1), "the trembling of " + what)


func _check_sounds() -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Sound.FILE))
	for part: String in all:
		if part == "_":
			continue
		for what: String in all[part]:
			var row: Dictionary = all[part][what]
			_ok(row["db"] <= 0 and (part == "music" or row["most"] > 0 and row["gap"] > 0) \
				and (row["files"] as Array).all(func(f: String) -> bool: return ResourceLoader.exists("res://audio/%s.ogg" % f)), "the sound " + what)
	var called := RegEx.create_from_string("(?:Sound\\.play|\\bsound)\\(\"(\\w+)\"")
	for folder: String in ["ui", "view"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.get_extension() == "gd":
				for m in called.search_all(FileAccess.get_file_as_string("res://%s/%s" % [folder, file])):
					_ok(all["effects"].has(m.get_string(1)) or m.get_string(1).ends_with("_"), "%s plays the sound %s" % [file, m.get_string(1)])


## Every blow is heard and thrown, and the rules tell whose it was
func _check_blows(rules: Rules) -> void:
	var effects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Sound.FILE))["effects"]
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Blows.FILE))
	for how: String in all["kinds"]:
		var kind := Blows.kind(how)
		_ok(kind["push"] >= 0 and (effects.has(kind["sound"]) or how == "bolt"), "the blow %s can be heard" % how) # thunder has its own
	for card: String in all["of"]:
		_ok(rules.units.has(card), card + " of blows.json is a unit")
	for id in rules.units:
		_ok(all["kinds"].has(Blows.weapon(id)), id + " has a weapon that sounds")
		_ok(rules.cards[id].ranged == (Blows.weapon(id) in ["arrow", "magic"]), id + ": his weapon fits how far he strikes")
	for what: String in ["push", "lean", "stop", "white", "red"]:
		_ok(all["feel"][what].size() == 3 and Blows.by_weight(what, 0) <= Blows.by_weight(what, 2), what + " grows with the blow")
	var g := MatchSim.new(rules, rules.tables[0], 5, [rules.ready["own"]["cards"], rules.tables[0]["ai"]["deck"]])
	g._add(0, "swordsman", 3, 220, 350)
	g._add(1, "goblin_warrior", 3, 220, 340)
	var a: Body = g.units[0]
	var b: Body = g.units[1]
	g._hurt(b, 5, "", a)
	_ok(b.hit_by == a.id and b.hit_kind == "" and b.hit_tick == g.tick, "he knows who struck him")
	g._hurt(b, 5, "wear")
	_ok(b.hit_by == a.id, "sickness does not hide the blow of the same moment")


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


## Who flies is out of reach of swords, and each dragon breathes in its own way
func _check_dragons(rules: Rules) -> void:
	var now: Array[MatchSim] = []
	var g: MatchSim
	var stand := func(team: int, card: String, up: float) -> Body: # up: how far before the middle, seen from team 0
		var u := now[0]._add(team, card, 2, rules.places[2].x, rules.places[2].y - up)
		u.spawn = 0
		return u
	var breathe := func(u: Body, at: Body) -> void:
		u.target = at
		u.atk = u.c.attacks[0]
		now[0]._strike(u, u.atk.hits[0])
	var fresh := func() -> MatchSim:
		if now:
			now[0].close()
		now.assign([MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])])
		return now[0]

	g = fresh.call()
	var bird: Body = stand.call(0, "bat", 0)
	var sword: Body = stand.call(1, "swordsman", 20)
	var bow: Body = stand.call(1, "elf_archer", 20)
	_ok(not g._can_fight(sword, bird) and g._can_fight(bow, bird) and g._can_fight(bird, sword), "swords do not reach what flies, bows do")
	_ok(g.can_hit(stand.call(1, "dragon_elf", 60), bird), "flyers reach each other")
	_ok(g.under(bird) == null, "who flies does not feel the ground")

	g = fresh.call()
	var u: Body = stand.call(0, "dragon_human", 0)
	var near: Body = stand.call(1, "zombie", 40)
	var far: Body = stand.call(1, "zombie", 110)
	var aside: Body = stand.call(1, "zombie", 40)
	aside.x += 80
	var was := far.y
	breathe.call(u, near)
	_ok(near.hp < near.max_hp and far.hp < far.max_hp and aside.hp == aside.max_hp, "the breath goes through all before him, and nobody else")
	_ok(far.y < was, "the light pushes them back")
	var friend: Body = stand.call(0, "zombie", 10)
	g._hurt(friend, 100)
	_ok(is_equal_approx(friend.max_hp - friend.hp, 80), "beside him the friends are hurt less")

	g = fresh.call()
	u = stand.call(0, "dragon_elf", 0)
	near = stand.call(1, "bone_ogre", 40)
	friend = stand.call(0, "zombie", -30)
	friend.hp = 50
	breathe.call(u, near)
	_ok(near.rooted > g.tick, "the forest dragon binds")
	_ok(friend.hp > 50, "and mends")

	g = fresh.call()
	u = stand.call(0, "dragon_goblin", 0)
	near = stand.call(1, "bone_ogre", 50)
	aside = stand.call(1, "bone_ogre", 60)
	aside.x += 40
	breathe.call(u, near)
	_ok(near.hp < near.max_hp and aside.hp < aside.max_hp, "the fire dragon burns a wide piece")
	_ok(g.fires.size() == 1, "and sets the ground alight")
	u.hp = 0
	near.x = g.fires[0]["x"]
	near.y = g.fires[0]["y"]
	var before := near.hp
	g.tick = 9
	g._step_fires()
	g.tick = 10
	g._step_fires()
	_ok(near.hp < before, "which hurts who stands there")
	g.tick = 200
	g._step_fires()
	_ok(g.fires.is_empty(), "until it goes out")

	g = fresh.call()
	u = stand.call(0, "dragon_dark", 0)
	near = stand.call(1, "swordsman", 40)
	near.hp = 1
	breathe.call(u, near)
	_ok(g.units.any(func(v: Body) -> bool: return v.team == 0 and v.card == "bones"), "who dies in the violet breath stands up as bones")
	g.close()
	for card: String in ["dragon_human", "dragon_elf", "dragon_goblin", "dragon_dark"]:
		_ok(rules.cards[card].fly, card + " flies")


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
