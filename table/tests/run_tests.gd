extends SceneTree
## godot --headless --path table -s tests/run_tests.gd [-- 0/4]     (0/4: the first of four parts, to run them side by side)
## The rules must play out every match of golden.json exactly as the web prototype did.

var _failed := 0
var _passed := 0


func _initialize() -> void:
	Trial.on = false # the game as it is sold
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
	_check_rares(rules)
	_check_heroes(rules)
	_check_wealth(rules)
	_check_deaths(rules)
	_check_spin(rules)
	_check_greeting(rules)
	_check_levels(rules)
	_check_foes(rules)
	_check_keeper()
	_check_castles(rules)
	_check_sliding(rules)
	_check_advice(rules)
	_check_arena(rules)
	_check_trial(rules)
	_check_last_stage(rules)
	_check_frame_count()
	_check_film()
	_check_deeds()
	_check_lessons(rules)
	rules.land_mana = 0
	rules.area_more = 0
	rules.greet = 0
	rules.spin_walks = false
	rules.all_fall = false
	rules.first_owns = false
	rules.flyers_take = false
	for id in rules.cards:
		rules.cards[id].once = false
	rules.whole = false # there magic falls on one place, as often as one likes
	rules.cards["firestorm"].cost = 2
	rules.cards["firestorm"].damage = 100
	rules.cards["firestorm"].radius = 74
	rules.last["mana"] = 1.7
	rules.last["behind"] = 1.4
	rules.cards["bat"].fly = false
	rules.middle_gift = rules.mana["gift"]
	for row: Array in [["human", [0.07, 0.14]], ["elf", [0.1, 0.2]], ["goblin", [0.1, 0.2]], ["dark", [0.08, 0.16]]]:
		rules.bonds[row[0]]["gain"] = row[1]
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
	for folder: String in ["ui", "view", "sim"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.get_extension() == "gd" and file not in ["start_view.gd", "words.gd"]:
				for line in FileAccess.get_file_as_string("res://%s/%s" % [folder, file]).split("\n"):
					if not line.strip_edges().begins_with("#") and "\"을\"" not in line: # the ending of Korean words
						for m in literal.search_all(line.get_slice(" # ", 0).get_slice(" ## ", 0)):
							seen.append(m.get_string(1).c_unescape())
	for file: String in ["menus", "news", "shop", "castles", "deeds", "lessons", "omens"]:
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
	for q: Array in [["ko_KR", "ko"], ["en_US", "en"], ["ja_JP", "ja"], ["zh_CN", "zh_CN"], ["zh_Hans_CN", "zh_CN"], ["zh_TW", "zh_TW"], ["zh_Hant_TW", "zh_TW"], ["zh-Hant-HK", "zh_TW"], ["zh_Hans_HK", "zh_CN"], ["zh", "zh_CN"], ["fr_CA", "fr"], ["es_MX", "es"], ["de_AT", "de"], ["it_IT", "en"]]:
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
	Keeper.drop(file)


func _match_of(rules: Rules, deck: Array, foe: Array) -> MatchSim:
	return MatchSim.new(rules, rules.tables[0], 5, [deck, foe])


## Everybody has one castle; doubles and gold make it grow, and the match knows it
func _check_castles(rules: Rules) -> void:
	var file := "user://castle_test%d.json" % OS.get_process_id()
	var me := Profile.new(file)
	_ok(me.castle == "human" and me.has_castle("human") and not me.has_castle("elf"), "the first castle")
	me.gold = 5000
	_ok(not Castles.raise(me, "human"), "no level without a double")
	Castles.gain(me, "human")
	_ok(Castles.raise(me, "human") and me.castle_level("human") == 2 and me.castles["human"] == 1 and me.gold == 4800, "a double and gold raise it")
	Castles.gain(me, "elf")
	me.castle = "elf"
	me.keep()
	var again := Profile.new(file)
	_ok(again.castle == "elf" and again.castle_level("human") == 2 and again.has_castle("elf"), "castles are kept")
	Keeper.drop(file)
	for key: String in Castles.keys():
		_ok(rules.tribes.has(key), "%s: a castle for a people" % key)
	for what: String in ["copies", "gold"]:
		_ok(Castles.data[what].size() == Castles.most() - 1, "%s for every level of a castle" % what)
	var deck: Array = rules.tables[0]["ai"]["deck"]
	var g := _match_of(rules, deck, deck)
	var before := g.decks[0].hp
	g.fortify(0, Castles.strong(6))
	_ok(is_equal_approx(g.decks[0].hp, roundf(before * 1.2)) and g.decks[0].max_hp == g.decks[0].hp and g.decks[1].hp == before, "a castle of level 6 has a fifth more health")


## A card that falls beside its land slides onto it, from anywhere, and to the nearest
func _check_sliding(rules: Rules) -> void:
	var deck := rules.with_lands(rules.ready["human"]["cards"], rules.ready["human"]["lands"])
	var g := _match_of(rules, deck, deck)
	var man := rules.cards["swordsman"]
	var land := rules.cards[deck[rules.hand]]
	_ok(land.land != "", "a land lies after the hand")
	var p := rules.places[1]
	var inside := Vector2(p.x, p.y)
	_ok(g.settle(0, man, inside) == inside, "who stands well stays there")
	var beside := Vector2(p.x, p.y + p.h / 2 + 30)
	if g.node_at(beside.x, beside.y) < 0:
		var to := g.settle(0, man, beside)
		_ok(g.node_at(to.x, to.y) >= 0 and g.fits(0, man, g.node_at(to.x, to.y)), "a unit slides to its land")
	var far := Vector2(p.x, p.y + 1500)
	_ok(g.fits(0, man, g.node_at(g.settle(0, man, far).x, g.settle(0, man, far).y)), "from far away too")
	var theirs := rules.places[5]
	var there := g.settle(0, man, Vector2(theirs.x, theirs.y))
	_ok(g.fits(0, man, g.node_at(there.x, there.y)), "and from a land of the other side")
	var q := rules.places[2]
	var by := Vector2(q.x + q.w / 2 + 25, q.y)
	if g.node_at(by.x, by.y) < 0:
		var to := g.settle(0, land, by)
		_ok(g.node_at(to.x, to.y) == 2, "a land slides to its free place")


## The advisor points to a land for an empty place and to the fire when many stand together, and to nothing without mana
func _check_advice(rules: Rules) -> void:
	var deck := rules.with_lands(rules.ready["human"]["cards"], rules.ready["human"]["lands"])
	var g := _match_of(rules, deck, deck)
	var adviser := Advisor.new(g, 0)
	for h: HandCard in g.hands[0]:
		h.ready = 0
	g.mana[0] = 9
	var ideas := adviser.ideas()
	_ok(ideas.keys().any(func(i: int) -> bool: return rules.cards[g.hands[0][i].card].land != ""), "a land for the free place")
	var fire := g.hands[0].find_custom(func(h: HandCard) -> bool: return h.card == "firestorm")
	_ok(fire >= 0 and not ideas.has(fire), "no fire where nobody stands")
	var p := rules.places[1]
	for i in 4:
		g._add(1, "swordsman", 1, p.x - 15 + i * 10, p.y)
	ideas = adviser.ideas()
	_ok(ideas.has(fire) and ideas[fire][0] == 7, "fire on four at once: %s" % [ideas.get(fire)])
	g.mana[0] = 0
	_ok(not adviser.ideas().has(fire), "nothing that cannot be paid")


## The arena: what its packs hold, who waits there, and what a victory brings
func _check_arena(rules: Rules) -> void:
	var packs := Packs.new(rules)
	var foes := Foes.new(rules, packs)
	var growth := Growth.new(packs)
	var file := "user://arena_test%d.json" % OS.get_process_id()
	Keeper.drop(file)
	var me := Profile.new(file)
	var list: Dictionary = packs.data["starter"]
	var deck := rules.with_lands(list["cards"], list["lands"])
	me.gain(deck)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var ways: Dictionary[String, int] = {}
	var tribes: Dictionary[String, int] = {}
	var all := 0
	_ok(Arena.stages.size() == 5 and not Arena.opened(me), "five stages, and the battle is locked at first")
	for stage in 5:
		var s: Dictionary = Arena.stages[stage]
		_ok(s["way"] == "" or s["way"] in Arena.WAYS, "a known way")
		_ok((s["packs"] as Array).size() == [1, 0, 1, 0, 0][stage] and s["dust"] > 0 and s["gold"] > 0, "gold and dust every time, packs only twice")
		for pack_: Array in s["packs"]:
			var grades := pack_.map(func(id: String) -> int: return packs.grade(id))
			_ok(pack_.size() == packs.size and pack_.all(func(id: String) -> bool: return pack_.count(id) == 1), "six cards, each once")
			_ok(grades.max() in [1, 2] and grades[-1] == grades.max(), "a rare or an epic one, the best last, no legend: %s" % [pack_])
			for id: String in pack_:
				all += 1
				if rules.cards[id].is_unit():
					ways[Arena.way(rules.cards[id])] = ways.get(Arena.way(rules.cards[id]), 0) + 1
					tribes[rules.cards[id].tribe] = tribes.get(rules.cards[id].tribe, 0) + 1
		_ok(Arena.reached(me, stage) and not Arena.reached(me, stage + 1), "one stage after the other")
		var units := 0
		var pure := 0
		for i in 20:
			var tribe := Arena.people(stage, rules.tribes.keys()[i % 4])
			var lent := Arena.lent(rules, tribe)
			_ok(lent.size() == rules.hand + rules.charms + rules.grounds and "dragon_" + tribe in lent and lent.any(func(id: String) -> bool: return rules.cards[id].tribe == tribe and rules.cards[id].is_unit() and packs.grade(id) == Packs.LEGEND - 1), "a whole deck with a dragon and a hero")
			var foe := Arena.foe(me, stage, foes, rules, tribe, dice)
			_ok(foe.map == s["map"] and foe.deck.all(func(id: String) -> bool: return packs.grade(id) <= int(s["most"])) and foe.tribe != tribe and ("dragon_" + foe.tribe in foe.deck) == (stage == 4), "its lands, another people, and a dragon only at the end")
			if s.get("hard", false):
				_ok(foe.close.is_empty(), "the last one helps nobody")
			elif i < 2: # a slow person wins, and it takes a while
				_ok(_close_win(rules, foe, lent, 600 + stage * 10 + i), "stage %d is won" % (stage + 1))
			for id: String in foe.deck:
				if rules.cards[id].is_unit():
					units += 1
					pure += int(Foes._off(rules.cards[id], s["way"]) < 9)
		_ok(s["way"] == "" or pure > units * 0.5, "most of them fight in its way: %d of %d" % [pure, units])
		var level := me.level
		var gold := me.gold
		_ok(Arena.settle(me, stage, 1, packs)["packs"] == [] and me.arena == stage and me.arena_lost == 1 and me.gold == gold, "a loss takes nothing")
		level = me.level
		var had := me.experience
		var out := Arena.settle(me, stage, 0, packs)
		_ok(me.arena == stage + 1 and me.level == level + 1 and me.experience == had and me.gold == gold + int(s["gold"]) and out["got"]["dust"] == int(s["dust"]) and out["packs"].size() == (s["packs"] as Array).size() and me.arena_lost == 0, "the first victory")
		_ok(me.badge == str(stage + 1) and Arena.badges(me).size() == stage + 1, "its badge")
		_ok(Arena.opened(me) == (stage == 4) and Arena.done(me) == (stage == 4), "the battle opens after the last stage")
		gold = me.gold
		_ok(Arena.settle(me, stage, 0, packs)["packs"] == [] and me.gold == gold and me.arena == stage + 1, "once more: only experience")
	_ok(all == 12 and ways.size() >= 3 and tribes.size() == 4 and me.dust >= 2 * 250, "twelve cards of all peoples, and dust for two more: %s %s" % [ways, tribes])
	for id: String in me.cards:
		while growth.raise(me, id):
			pass
	_ok(me.cards.size() >= 20 and me.gold >= 2000, "new kinds of cards, and gold to go on with: %d cards, %d gold" % [me.cards.size(), me.gold])
	var g := MatchSim.new(rules, rules.tables[0], 1, [deck, deck])
	_ok(rules.lies(3) and g.lands.size() == 6, "the usual map")
	rules.spread("four")
	g = _match_of(rules, deck, deck)
	for i in rules.link_by + 5:
		g.step()
	_ok(not rules.lies(3) and not g.lands[3].kind, "no land where the map has none")
	rules.spread(Rules.USUAL)
	Keeper.drop(file)


## The switch of the trial version opens everything and takes nothing, and leaves the real record as it is
func _check_trial(rules: Rules) -> void:
	var file := "user://trial_test%d.json" % OS.get_process_id()
	var me := Profile.new(file)
	Trial.on = true
	_ok(me.trial_cards == Trial.data["open"], "the switch begins as data/trial.json says")
	me.trial_cards = true
	_ok(me.count("dragon_human") == 1 and me.has_castle("dark") and me.pay("gems", 5000) and me.gems == 20, "the trial opens everything")
	_ok(me.owned(rules.cards.keys()).size() == rules.cards.size(), "every card")
	me.trial_cards = false
	_ok(me.count("dragon_human") == 0 and not me.has_castle("dark"), "but not when it is switched off in the settings")
	me.trial_cards = true
	me.gain(["dragon_human"])
	Trial.on = false
	_ok(me.count("dragon_human") == 1 and me.gems == 20 and not me.pay("gems", 5000), "and is gone in the real game")
	_ok(me.rename("  별 하나  ") and me.name == "별 하나" and not me.rename("   ") and me.name == "별 하나", "a name of one's own")
	me.rename("12345678901234567890")
	_ok(me.name.length() == Profile.NAME, "that is not too long")
	Keeper.drop(file)


## A medal is taken once, when enough is done
func _check_deeds() -> void:
	var file := "user://deeds_test%d.json" % OS.get_process_id()
	var me := Profile.new(file)
	for key: String in Deeds.list:
		_ok(Deeds.value(me, Deeds.list[key]["count"]) >= 0 and int(Deeds.list[key]["medal"]) in [1, 2, 3], "%s can be counted" % key)
	_ok(not Deeds.any_ready(me) and not Deeds.take(me, "first_win"), "no medal at the beginning")
	me.settle(0, 0)
	var gems := me.gems
	_ok(Deeds.any_ready(me) and Deeds.take(me, "first_win") and me.gems == gems + 5, "the first win")
	_ok(not Deeds.take(me, "first_win") and Profile.new(file).deeds == ["first_win"], "only once")
	Keeper.drop(file)


## The lessons lend real cards, and every step asks for something that these cards can do
func _check_lessons(rules: Rules) -> void:
	for n in Coach.many():
		var l := Coach.lesson(n)
		_ok(l["steps"].size() <= 4 and rules.lands.has(l["ours"]), "lesson %d is short" % n)
		for id: String in l["cards"] + l["lands"] + l["foe"]["cards"]:
			_ok(rules.cards.has(id), "lesson %d: %s is a card" % [n, id])
		for s: Dictionary in l["steps"]:
			_ok(s["do"] in ["lay", "send", "guard", "take", "mana", "bond", "gain", "burn", "aura", "read", "win"], "lesson %d: %s" % [n, s["do"]])
			_ok(s["do"] not in ["send", "guard", "mana"] or s["card"] in l["cards"], "lesson %d: the card of %s is lent" % [n, s["do"]])
		_ok(l["steps"][-1]["do"] == "win", "lesson %d ends with the castle" % n)
	for times: float in [rules.rush_mana, rules.overtime_mana]:
		_ok(Omen.data.has(str(int(times))) and Omen.data[str(int(times))]["say"].size() > 1, "there are words for mana that flows %d times faster" % int(times))


## So many cards, one of them good, and a people's pack holds that people and one card of none
func _check_packs(rules: Rules) -> void:
	var packs := Packs.new(rules)
	var counts := [0, 0, 0, 0]
	for id: String in rules.cards:
		counts[packs.grade(id)] += 1
	_ok(counts == [33, 50, 27, 10], "how many cards each grade has: %s" % [counts])
	rules = Rules.open({}, true)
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
			var good := cards.filter(func(id: String) -> bool: return packs.grade(id) >= packs.least).size()
			if cards.size() != packs.size or good < packs.sure(key):
				wrong = "%s" % [cards]
			if key != Packs.ANY:
				var none := cards.filter(func(id: String) -> bool: return rules.cards[id].tribe == "").size()
				if not cards.any(func(id: String) -> bool: return rules.cards[id].tribe == "" and packs.grade(id) >= packs.least):
					wrong = "%s" % [cards]
				if none != packs.neutral or not cards.all(func(id: String) -> bool: return rules.cards[id].tribe in ["", key]):
					wrong = "%s" % [cards]
			for id in cards:
				seen[packs.grade(id)] += 1
		_ok(wrong == "", "%s: a wrong pack %s" % [key, wrong])
		for g in 4:
			var want := (packs.odds()[g] * (packs.size - packs.sure(key)) + packs.odds(true)[g] * packs.sure(key)) / packs.size
			_ok(absf(seen[g] / (packs.size * 1000.0) - want) < 0.02, "%s: grade %d comes as often as the sheet says: %.3f, %.3f" % [key, g, seen[g] / (packs.size * 1000.0), want])


## Who begins gets the first deck, who played before keeps the old ones, and only owned cards can be played
func _check_own_cards(rules: Rules) -> void:
	var file := "user://own_test%d.json" % OS.get_process_id()
	var chosen := "user://own_choice%d.json" % OS.get_process_id()
	var packs := Packs.new(rules)
	var starter: Dictionary = packs.data["starter"]
	var me := Profile.new(file)
	var choice := Choice.new(rules, me, packs, chosen)
	_ok(me.cards.size() == 16 and me.own_cards == starter["cards"] and choice.deck == Choice.OWN, "the first deck")
	_ok(me.cards.keys().all(func(id: String) -> bool: return packs.grade(id) <= 1), "is made of plain and rare cards")
	_ok(choice.dealt().size() == 16 and choice.dealt().all(func(id: String) -> bool: return me.count(id) > 0), "and can be played")
	for tribe: String in rules.tribes:
		_ok(not choice.can(tribe) and choice.missing(tribe).size() > 0, tribe + ": locked at first")
	var full := me.own_cards + me.own_lands
	_ok(full.size() == 16 and not choice.fits(full, 0, "scout"), "no card twice")
	me.gain(["vampire", "land_lava", "cloak"])
	_ok(choice.fits(full, 0, "vampire") and choice.fits(full, 0, "cloak") and not choice.fits(full, 0, "land_lava") and choice.fits(full, 14, "land_lava") and not choice.fits(full, 14, "vampire") and choice.fits(full, 13, "cloak") and not choice.fits(full, 13, "vampire"), "a land lies among the lands, and two enchantments stay")
	choice.swap("scout", "cloak")
	_ok(choice.charms() == ["cloak", "ward", "flame"] and choice.hand().size() == 11 and choice.dealt().size() == 16 and choice.fits(me.own_cards + me.own_lands, 13, "vampire"), "now it holds three enchantments, and a unit may take the place of one")
	choice.swap("cloak", "scout")
	_ok(choice.charms() == ["ward", "flame"] and choice.hand().size() == 12 and choice._whole(me.own_cards, me.own_lands), "and two again")
	var before := me.own_cards + me.own_lands
	var holes := before.duplicate()
	holes[2] = ""
	_ok(not choice.settle(holes) and "" not in me.own_cards and choice.fits(holes, 2, "vampire"), "a deck with a free place is not kept")
	holes[2] = "cloak"
	_ok(choice.settle(holes) and choice.charms().size() == 3 and me.own_cards[-3] == "cloak" and Profile.new(file).own_cards == me.own_cards, "a whole one is, the enchantments at its end")
	_ok(choice.settle(before) and choice.charms().size() == 2, "and changed back")
	_ok(choice.dealt().size() == 16 and choice.dealt().all(func(id: String) -> bool: return me.count(id) > 0), "the first deck is owned from the start, without a pack")
	me.cards["vampire"] = 1
	choice.swap("vampire", "goblin_knifer")
	choice.swap("scout", "vampire")
	_ok("vampire" in me.own_cards and "scout" not in me.own_cards and me.count("scout") == 1, "changed, and the old one is still owned")
	var again := Profile.new(file)
	_ok(again.cards == me.cards and Choice.new(rules, again, packs, chosen).hand() == choice.hand(), "kept")
	again.own_cards[0] = "mace_knight"
	Choice.new(rules, again, packs, chosen)
	_ok("mace_knight" not in again.own_cards and again.own_cards.size() == rules.hand + rules.charms and again.own_cards.all(func(id: String) -> bool: return again.count(id) > 0), "a deck with a card that is not owned is put right")
	_ok(not me.pay("gold", 601) and me.gold == 600 and me.pay("gold", 600) and me.gold == 0 and not me.pay("gems", -5), "nobody pays what is not there")
	me.gain(rules.cards.keys())
	_ok(choice.decks().all(choice.can) and me.count("vampire") == 2, "with every card every deck is open")
	Keeper.drop(file)
	Keeper.drop(chosen)
	# an account of the version before, in which every card was free
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify({"name": "가나", "gold": 1234, "level": 3}))
	FileAccess.open(chosen, FileAccess.WRITE).store_string(JSON.stringify({"deck": "goblin", "table": 2}))
	me = Profile.new(file)
	choice = Choice.new(rules, me, packs, chosen)
	_ok(me.gold == 1234 and me.level == 3 and me.met == 0, "an old account keeps what it had")
	_ok(choice.deck == "goblin" and choice.can("goblin") and me.own_cards == rules.ready["own"]["cards"], "and its decks")
	_ok(me.cards.values().all(func(n: int) -> bool: return n == 1), "each card once")
	Keeper.drop(file)
	Keeper.drop(chosen)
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
	for folder: String in ["ui", "view", "sim"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.get_extension() == "gd":
				for m in called.search_all(FileAccess.get_file_as_string("res://%s/%s" % [folder, file])):
					_ok(all["effects"].has(m.get_string(1)) or m.get_string(1).ends_with("_"), "%s plays the sound %s" % [file, m.get_string(1)])


## Every blow is heard and thrown, and the rules tell whose it was
func _check_blows(rules: Rules) -> void:
	rules = Rules.open({}, true)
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
	for id in rules.cards:
		_ok(HelpView.OF.has(id), id + " has signs that tell what it does")
	for id in rules.units:
		var c := rules.cards[id]
		_ok(c.is_unit() == not c.attacks.is_empty(), id + ": a unit has blows")
		for a in c.attacks:
			_ok(a.hits.all(func(h: AttackDef.Hit) -> bool: return h.tick < a.length), id + ": blows land before the move ends")
	for key: String in rules.ready:
		var list: Array = rules.ready[key]["cards"]
		_ok(list.size() == rules.hand + rules.charms and list.all(func(c: String) -> bool: return rules.cards.has(c)), key + ": a full deck")


func _check_rules(rules: Rules) -> void:
	var deck := rules.with_lands(rules.ready["own"]["cards"], ["land_forest", "land_wheat"])
	var g := MatchSim.new(rules, rules.tables[0], 5, [deck, rules.tables[0]["ai"]["deck"]])
	_ok(g.problem(0, 10, 330, 487) == "resting", "lands rest at first")
	for i in 100:
		g.step()
	_ok(g.play(0, 10, 220, 325) == "middle_locked", "the middle needs two lands")
	_ok(g.play(0, 10, 330, 163) == "not_ours_to_lay", "no land on the other side")
	_ok(g.play(0, 10, 330, 487) == "", "a land on the own side")
	_ok(g.play(0, 0, 330, 163) == "not_ours", "no unit on a foreign land")
	_ok(g.play(0, 12, 330, 487) == "needs_ours", "an enchantment needs a unit")
	g.close()


func _check_draw(rules: Rules) -> void:
	var g := MatchSim.new(rules, rules.tables[0], 5, [rules.ready["own"]["cards"], rules.tables[0]["ai"]["deck"]])
	g.hands[0][0].card = "swordsman"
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
	h = g.hands[0][1] # a legend comes once, whatever land is ours
	h.card = "dragon_human"
	h.ready = 0
	g.mana[0] = 10
	_ok(rules.cards["dragon_human"].once and not rules.cards["healer"].once and not rules.cards["land_dragon"].once, "legends among the units come once")
	_ok(g.play(0, 1, 220, 325) == "" and h.spent, "a legend comes")
	for i in range(2, g.hands[0].size()): # nothing else rests
		g.hands[0][i].ready = 0
	g.hands[0][0].ready = 0
	g.draw_at = 0
	g.step()
	g.mana[0] = 10
	_ok(not h.gift and g.play(0, 1, 220, 325) == "spent", "and not again, not even from the middle land")
	g.close()


func _check_chance(rules: Rules) -> void:
	for i in 40:
		var deck := rules.random_deck()
		var twice := deck.any(func(id: String) -> bool: return deck.count(id) > 1)
		if deck.size() != rules.hand + rules.charms + rules.grounds + 1 or twice or deck.filter(func(id: String) -> bool: return rules.cards[id].is_unit()).size() != rules.hand or rules.cards[deck[-1]].cost < 5:
			_ok(false, "a deck of chance: %s" % [deck])
			return
	_ok(true, "")


## What each of the newer lands does to those who stand on it
func _check_lands(rules: Rules) -> void:
	for key: String in rules.ready:
		var five: Array = rules.ready[key]["lands"]
		_ok(five.size() == rules.grounds and five.all(func(c: String) -> bool: return rules.cards.has(c) and rules.lands.has(rules.cards[c].land)), key + ": its lands")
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
	g = on.call("wind", 0)
	own = stand.call(g, 0, "swordsman")
	foe = stand.call(g, 1, "swordsman")
	var from := Vector2(own.x, foe.x)
	g._walk(own, own.x + 60, own.y)
	g._walk(foe, foe.x + 60, foe.y)
	_ok(is_equal_approx(own.x - from.x, (foe.x - from.y) * 1.4), "the wind carries its owner 40% faster, and only them")
	var paces := Vector2i.ZERO
	for i in 200:
		g.tick += 1
		paces += Vector2i(g._pace(own), g._pace(foe))
	_ok(paces.y == 200 and absi(paces.x - 230) <= 1, "and lets them strike 15%% faster: %s" % paces)
	g.close()
	for owner in 2:
		g = on.call("fort", owner)
		foe = stand.call(g, 1, "zombie")
		if owner == 0:
			_until(g, rules.capture + 5)
			_ok(g.lands[2].owner == 0 and g.lands[2].by == 1, "walls hold longer than open ground")
			_until(g, rules.capture * 2 + 1)
			_ok(g.lands[2].owner == 1, "but not for ever")
		g.close()
	g = on.call("thorn", 0)
	own = stand.call(g, 0, "zombie")
	foe = stand.call(g, 1, "zombie")
	g._hurt(own, 100, "", foe)
	var pain := own.max_hp - own.hp
	_ok(pain > 0 and is_equal_approx(foe.max_hp - foe.hp, floorf(pain * 0.3 + 0.5)), "thorns give back 30%")
	foe.hp = foe.max_hp
	g._hurt(foe, 100, "", own)
	_ok(foe.hp < foe.max_hp and is_equal_approx(own.max_hp - own.hp, pain), "but not to their owner")
	g.close()
	g = on.call("worldtree", 0)
	own = stand.call(g, 0, "warden")
	own.hp = 0
	g.step()
	_ok(g.units == [own] and own.hp == own.max_hp / 2, "who falls under the tree gets up again, and leaves no zombie yet")
	own.hp = 0
	g.step()
	_ok(own not in g.units, "but the tree has to rest")
	g.close()
	g = on.call("worldtree", 0)
	foe = stand.call(g, 1, "swordsman")
	foe.hp = 0
	g.step()
	_ok(g.units.is_empty(), "the tree does nothing for the foe")
	g.close()
	g = on.call("dragon", 0)
	foe = stand.call(g, 1, "zombie")
	small = stand.call(g, 1, "werewolf")
	own = stand.call(g, 0, "zombie")
	for u: Body in [foe, small, own]:
		u.stun = 99
	g.tick = MatchSim.BREATH - 1
	g.step()
	_ok(is_equal_approx(foe.max_hp - foe.hp, 80) and is_equal_approx(small.max_hp - small.hp, 80) and own.hp == own.max_hp, "the dragon burns all foes, and only foes")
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
	# alone he goes from land to land and on to the castle
	g = MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
	for n in range(1, 6):
		g.lands[n] = Land.new(n, "forest", 0 if n < 4 else 1)
	u = g._add(0, "dragon_human", 3, rules.places[3].x, rules.places[3].y)
	while g.tick < 1000 and g.winner < 0 and g.decks[1].hp == g.decks[1].max_hp:
		g.step()
	_ok(g.captures > 0 and g.decks[1].hp < g.decks[1].max_hp, "a dragon alone takes the land before him and strikes the castle after %d s" % (g.tick / 20))
	g.close()
	g = MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
	g.lands[1] = Land.new(1, "forest", 1)
	g._add(0, "bat", 1, rules.places[1].x, rules.places[1].y).spawn = 0
	g._add(1, "zombie", 1, rules.places[1].x + 30, rules.places[1].y).spawn = 0
	for i in rules.capture + 5:
		g._step_lands()
	_ok(g.lands[1].owner == 1, "but not while somebody stands on it")
	g.close()


## The more lands, the faster the mana; the first card on the middle takes it
func _check_wealth(rules: Rules) -> void:
	var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie", "land_ice"], ["zombie", "land_ice"]])
	_ok(is_equal_approx(g.wealth(0), 1.15), "one land: 15% more mana")
	g.tick = 200
	_ok(g.play(0, 1, 220, 325) == "middle_locked", "the middle needs two lands")
	g.lands[2] = Land.new(2, "forest", 0)
	g.mana[0] = 4
	_ok(g.play(0, 1, 220, 325) == "" and g.lands[3].owner == 0, "who lays the middle first owns it")
	_ok(is_equal_approx(g.mana[0], 4 + rules.middle_gift) and rules.middle_gift < rules.mana["gift"], "the middle gives less mana at once than the other lands")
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


## Whoever dies in the fire of another still does what his death does, whether he stands before or behind him in the list
func _check_deaths(rules: Rules) -> void:
	for first: bool in [true, false]:
		var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
		var add := func(team: int, card: String, x: float) -> Body:
			var u := g._add(team, card, 2, x, rules.places[2].y)
			u.spawn = 0
			return u
		var saint: Body
		var warden: Body
		if first:
			saint = add.call(1, "swordsman", 320)
			warden = add.call(1, "warden", 340)
		var bomber: Body = add.call(0, "bomber", 330)
		if not first:
			saint = add.call(1, "swordsman", 320)
			warden = add.call(1, "warden", 340)
		saint.auras["undying"] = 9999
		saint.hp = 1
		warden.hp = 1
		bomber.hp = 0
		g.step()
		_ok(saint in g.units and saint.hp > 0, "undying works in an explosion, first %s" % first)
		_ok(warden not in g.units and g.units.any(func(u: Body) -> bool: return u.card == "zombie" and u.team == 1), "the warden leaves his zombie in an explosion, first %s" % first)
		g.close()


## The turning blow of the goblin warrior reaches who stands before him, and one beside
func _check_spin(rules: Rules) -> void:
	for card: String in ["goblin_warrior", "mace_knight"]:
		var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
		var p := rules.places[2]
		var a := g._add(0, card, 2, p.x, p.y)
		var foes: Array[Body] = [g._add(1, "zombie", 2, p.x + 30, p.y), g._add(1, "zombie", 2, p.x + 30, p.y + 14)]
		var hits := 0
		var most := 0
		for i in 400:
			a.hp = a.max_hp
			for f in foes:
				f.hp = f.max_hp
			g.step()
			if g.events.any(func(e: Dictionary) -> bool: return e["type"] == "area"):
				hits += 1
				most += foes.filter(func(f: Body) -> bool: return f.hp < f.max_hp).size()
			g.events.clear()
		_ok(hits > 0 and most >= hits, "%s: the blow round him meets somebody each time: %d of %d" % [card, most, hits])
		g.close()


## Everybody stands as long before his first foe, and a blow ends it
func _check_greeting(rules: Rules) -> void:
	var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
	var p := rules.places[2]
	var a := g._add(0, "swordsman", 2, p.x - 20, p.y)
	var b := g._add(1, "bone_ogre", 2, p.x + 20, p.y)
	while not a.greeted and g.tick < 100:
		g.step()
	_ok(a.greeted and b.greeted and a.greets == b.greets and a.greets - g.tick <= rules.greet and a.whom == b, "both greet and stand as long")
	var end := a.greets
	_until(g, end - 1)
	_ok(a.hp == a.max_hp and b.hp == b.max_hp, "nobody strikes while they greet")
	g.close()
	g = MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])
	a = g._add(0, "swordsman", 2, p.x - 20, p.y)
	b = g._add(1, "bone_ogre", 2, p.x + 20, p.y)
	while not a.greeted and g.tick < 100:
		g.step()
	g._hurt(a, 10, "arrow")
	_ok(a.greets == 0 and a.stun == 0 and b.greets > g.tick, "a blow ends it for the one who is struck")
	g.close()


## The film fills a phone, and is not cut to pieces on a wide screen
func _check_film() -> void:
	var film := Vector2(720, 1280)
	for screen: Vector2 in [Vector2(440, 956), Vector2(440, 782), Vector2(600, 800)]:
		var r := OpeningView.room(film, screen)
		_ok(r.encloses(Rect2(Vector2.ZERO, screen)) and minf(screen.x / r.size.x, screen.y / r.size.y) > 0.7, "the film fills %s" % screen)
	_ok(Rect2(Vector2.ZERO, Vector2(1600, 900)).encloses(OpeningView.room(film, Vector2(1600, 900))), "the film stands whole on a wide screen")


## The pictures a second are told from the clock, and a pause is not taken for a slow phone
func _check_frame_count() -> void:
	var c := FrameCount.new(Profile.new("user://test_frames.json"))
	var at := 1000000
	for second in [60, 20, 60, 41, 58]:
		for i: int in second:
			c.count(at)
			at += 1000000 / second + 1
	at += 9000000
	for i in 62:
		c.count(at)
		at += 16667
	_ok(c.now >= 59 and c.now <= 61, "pictures a second: %d" % c.now)
	_ok(c.least >= 40 and c.least <= 42, "the fewest, without the beginning: %d" % c.least)
	c.fresh()
	_ok(c.now == 0 and c.least == 0, "a new match counts anew")
	c.free()


## What the levels of the account bring
func _check_ranks(rules: Rules, packs: Packs) -> void:
	var file := "user://rank_test%d.json" % OS.get_process_id()
	var me := Profile.new(file)
	for n in range(2, Ranks.last() + 2):
		var p := Ranks.prize(n)
		_ok(p.size() > 0 and Ranks.lines(p).size() == p.size(), "level %d brings something, and it can be told" % n)
		for what in Ranks.WORN:
			_ok(not p.has(what) or Ranks.data[what].has(p[what]), "it is known what is worn: %d" % n)
	for what in Ranks.WORN:
		for key: String in Ranks.data[what]:
			_ok(not key or Ranks.level_for(what, key) > 1, "%s %s comes with a level" % [what, key])
			_ok(what != "back" or not key or CardBack.of(key) != CardBack.FIRST, "a back of its own: " + key)
	var trial := Trial.on
	Trial.on = false
	_ok(not Ranks.any_ready(me) and Ranks.take(me, 2).is_empty(), "nothing at the first level")
	me.level = 10
	var gold := me.gold
	_ok(Ranks.take(me, 2).size() > 0 and me.gold > gold and Ranks.take(me, 2).is_empty(), "a prize is taken once")
	_ok(not Ranks.has(me, "back", "ruby") and Ranks.take(me, 10).has("pack") and me.back == "ruby", "what is worn is put on at once")
	Ranks.wear(me, "back", "night")
	_ok(me.back == "ruby", "only what one has can be worn")
	Ranks.wear(me, "back", "")
	_ok(Profile.new(file).back == "" and Ranks.taken(Profile.new(file), 10), "and it is kept")
	var many := me.cards.values().reduce(func(a: int, b: int) -> int: return a + b, 0) as int
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	_ok(packs.deal(me, Packs.ANY, 2, dice).size() == 2 and me.cards.values().reduce(func(a: int, b: int) -> int: return a + b, 0) == many + 2 * packs.size, "packs are owned at once")
	var other := "user://rank_choice%d.json" % OS.get_process_id()
	var choice := Choice.new(rules, me, packs, other)
	choice.turn_to(1)
	_ok(me.slot == 0 and Ranks.slots(me) == 1, "a second deck needs its level")
	Ranks.take(me, 3)
	me.gain(["wall_archer", "vampire"])
	var first := me.own_cards.duplicate()
	choice.turn_to(1)
	_ok(me.slot == 1 and me.own_cards == first, "the second deck begins as a copy")
	var out: String = me.own_cards[0]
	choice.swap(out, "vampire")
	choice.turn_to(0)
	_ok(me.own_cards == first and "vampire" not in me.own_cards, "the first one stayed as it was")
	choice = Choice.new(rules, Profile.new(file), packs, other)
	choice.turn_to(1)
	_ok("vampire" in choice._me.own_cards and out not in choice._me.own_cards, "and the second one is kept")
	Trial.on = true
	_ok(Ranks.any_ready(Profile.new(file)), "the trial version opens all of them")
	Trial.on = trial
	Keeper.drop(file)
	Keeper.drop(other)


## Magic falls on the whole table, once in a match, and not before its card has burnt
func _check_whole(rules: Rules) -> void:
	for id: String in ["firestorm", "blizzard", "thunderstorm", "quake", "tornado"]:
		var c := rules.cards[id]
		var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie", id], ["zombie"]])
		g.mana[0] = 10
		g.tick = 999
		_ok(g.play(0, 1, 0, 0) == "needs_foe" and g.mana[0] == 10, id + " is not wasted on an empty table")
		var hit: Array[Body] = []
		for n in range(1, 6):
			if rules.lies(n):
				hit.append(g._add(1, "bone_ogre", n, rules.places[n].x, rules.places[n].y))
		_ok(not g.play(0, 1, 0, 0) and g.mana[0] == 10 - c.cost and hit.all(func(u: Body) -> bool: return u.hp == u.max_hp), id + " is paid at the tap")
		g.tick = g.casts[0]["at"] - 1
		g.step()
		_ok(hit.all(func(u: Body) -> bool: return u.hp == u.max_hp - c.damage), id + " reaches every land")
		g.mana[0] = 10
		g.tick += 4000
		_ok(g.play(0, 1, 0, 0) != "", id + " is gone after one use")
		g.close()


## A card grows with doubles and gold, and is stronger in the match
func _check_levels(rules: Rules) -> void:
	var packs := Packs.new(rules)
	var growth := Growth.new(packs)
	for grade in packs.grades.size():
		_ok(growth._data["copies"][grade].size() == growth.most - 1, "doubles for every level of grade %d" % grade)
	_ok(growth._data["gold"].size() == growth.most - 1 and growth.stars(1) == 0 and growth.stars(2) == 1 and growth.stars(3) == 1 and growth.stars(growth.most) == 5, "a star every second level, five at most")
	var file := "user://level_test%d.json" % OS.get_process_id()
	var me := Profile.new(file)
	me.gain(["vampire"])
	_ok(not growth.can(me, "vampire") and not growth.raise(me, "vampire"), "the last copy is never used up")
	me.gain(["vampire"])
	me.gold = 49
	_ok(growth.enough(me, "vampire") and not growth.raise(me, "vampire") and me.count("vampire") == 2, "not without gold")
	me.gold = 60
	_ok(growth.raise(me, "vampire") and me.gold == 10 and me.count("vampire") == 1 and me.level_of("vampire") == 2, "raised")
	var again := Profile.new(file)
	_ok(again.level_of("vampire") == 2 and again.level_of("zombie") == 1 and again.count("vampire") == 1, "and kept")
	me.levels["vampire"] = growth.most
	me.cards["vampire"] = 99
	me.gold = 99999
	_ok(not growth.can(me, "vampire"), "the last level is the end")
	var dust := Dust.new(packs)
	me.cards["zombie"] = 3
	_ok(dust.grind(me, "zombie", 3) == 0 and me.count("zombie") == 3 and me.dust == 0, "the last copy is never ground")
	_ok(dust.grind(me, "zombie", 2) == 2 * dust.gives("zombie") and me.count("zombie") == 1 and Profile.new(file).dust == me.dust, "spare copies become dust, and it is kept")
	var back := 0.0
	for grade in packs.grades.size():
		var some: String = packs.pool(Packs.ANY, grade)[0]
		back += packs.odds()[grade] * dust.gives(some)
		_ok(grade == 0 or dust.gives(some) > dust.gives(packs.pool(Packs.ANY, grade - 1)[0]), "a better grade brings more dust: %d" % grade)
	_ok(back < dust.price * 0.2, "drawing and grinding again leaves next to nothing")
	var lot := RandomNumberGenerator.new()
	lot.seed = 4
	me.dust = dust.price - 1
	_ok(dust.draw(me, lot) == "" and me.dust == dust.price - 1, "no card without dust enough")
	me.dust = dust.price * 4000
	var seen := [0, 0, 0, 0]
	for i in 4000:
		seen[packs.grade(packs.one(lot))] += 1
	for grade in 4:
		_ok(absf(seen[grade] / 4000.0 - packs.odds()[grade]) < 0.025, "drawn as often as in a pack: grade %d" % grade)
	var had := me.cards.duplicate()
	var got := dust.draw(me, lot)
	_ok(me.cards[got] == had.get(got, 0) + 1 and me.dust == dust.price * 3999, "one card for dust")
	_check_ranks(rules, packs)
	Keeper.drop(file)
	var g := MatchSim.new(rules, rules.tables[0], 5, [["zombie", "firestorm"], ["zombie"]])
	g.levels[0] = {"zombie": 3, "firestorm": 5}
	var a := g._add(0, "zombie", 2, 330, 487)
	var b := g._add(1, "zombie", 2, 330, 487)
	_ok(is_equal_approx(a.max_hp, roundf(b.max_hp * (1 + 2 * rules.level_gain))) and is_equal_approx(a.might, 1 + 2 * rules.level_gain) and b.might == 1, "two levels more are ten hundredths more")
	g.tick = 999
	g.mana[0] = 10
	g.play(0, 1, 330, 487)
	if rules.whole:
		_ok(b.hp == b.max_hp and g.casts[0]["at"] == g.tick + rules.cast, "first its card is seen to burn")
		a.x = 40 # nobody else touches it
		a.y = 900
		g.tick = g.casts[0]["at"] - 1
		g.step()
	_ok(is_equal_approx(b.max_hp - b.hp, rules.cards["firestorm"].damage * (1 + 4 * rules.level_gain)), "the spell too")
	g.close()
	_check_whole(rules)


## Opponents a little better or worse than the player, without dragons for a long time, and weaker after a loss
func _check_foes(rules: Rules) -> void:
	var packs := Packs.new(rules)
	var foes := Foes.new(rules, packs)
	_ok(foes.strength(0, 1) < 0.1 and is_equal_approx(foes.strength(5, 0.4), 0.4 + float(foes.data["plan"][0])), "the first one is weak, then they follow the player")
	var pitch := float(foes.data["start"])
	_ok(foes.after(pitch, 0) > pitch and foes.after(pitch, 1) < pitch and foes.after(pitch, 2) == pitch, "stronger after a victory, weaker after a loss")
	_ok(absf(float(foes.data["lost"]) / (float(foes.data["won"]) + float(foes.data["lost"])) - 0.7) < 0.001, "so that seven of ten are won")
	_ok(Profile.new("user://nobody_%d.json" % OS.get_process_id()).pitch == pitch, "where everybody starts")
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var weak := foes.skill(0, "five", dice)
	var strong := foes.skill(1, "five", dice)
	_ok(weak["pause"] > strong["pause"] and weak["mana"] < strong["mana"] and not weak["craft"] and strong["craft"] and strong["guard"], "strength is speed, mana and craft")
	_ok(foes.skill(1, "three", dice)["mana"] < strong["mana"], "a little slower on the small field")
	_ok(Foes.power(rules, ["paladin"], {"paladin": 2}) > Foes.power(rules, ["paladin"], {}) and Foes.power(rules, ["paladin"], {}) > 0, "every unit counts, and its level")
	var tongues := {}
	for d: Dictionary in [packs.data["starter"]] + rules.ready.values():
		var mine := rules.with_lands(d["cards"], d["lands"])
		var plainer := 0
		for i in 30:
			var f := foes.find(mine, {"swordsman": 4}, i, 5 if i < 25 else 30, 100, dice, "five", i / 30.0)
			tongues[f.tongue] = true
			var whole := f.deck.size() == mine.size() and f.deck.all(func(id: String) -> bool: return rules.cards.has(id) and f.deck.count(id) == 1)
			whole = whole and f.deck.filter(func(id: String) -> bool: return rules.cards[id].land != "").size() == rules.grounds and f.deck.filter(func(id: String) -> bool: return rules.cards[id].aura > 0).size() == mine.filter(func(id: String) -> bool: return rules.cards[id].aura > 0).size()
			if not whole or not f.name or f.level < 1 or f.trophies < 0 or f.levels.values().any(func(n: int) -> bool: return n < 1 or n > 10):
				_ok(false, "an opponent: %s %s" % [f.name, f.deck])
				return
			if i < 25 and f.deck.any(func(id: String) -> bool: return packs.grade(id) == Packs.LEGEND):
				_ok(false, "a legend before level 30: %s" % [f.deck])
				return
			var part := Foes.power(rules, f.deck, f.levels) / Foes.power(rules, mine, {"swordsman": 4})
			if part < 0.85 or part > 1.15:
				_ok(false, "a deck %.2f times as strong" % part)
				return
			plainer += int(f.deck.map(packs.grade).reduce(func(a: int, b: int) -> int: return a + b) <= mine.map(packs.grade).reduce(func(a: int, b: int) -> int: return a + b))
		_ok(plainer > 20, "plainer cards of higher levels: %d of 30, %s" % [plainer, [mine.map(packs.grade), foes.find(mine, {}, 3, 5, 9, dice, "five", 0.5).deck.map(packs.grade), foes.find(mine, {}, 3, 5, 9, dice, "five", 0.5).deck]])
	_ok(tongues.size() == Words.TONGUES.size(), "names of all languages")
	_ok(foes.most_grade(29) == 2 and foes.most_grade(30) == Packs.LEGEND, "dragons only from level 30 on")
	var g := MatchSim.new(rules, rules.tables[0], 1, [rules.with_lands(packs.data["starter"]["cards"], packs.data["starter"]["lands"]), rules.with_lands(packs.data["starter"]["cards"], packs.data["starter"]["lands"])])
	var even := Evener.new(g, {"mana": 1.0, "even": foes.data["even"]})
	g.decks[1].hp = g.decks[1].max_hp * 0.4
	even.run()
	var behind := g.gush[1]
	g.decks[1].hp = g.decks[1].max_hp
	g.decks[0].hp = g.decks[0].max_hp * 0.4
	even.run()
	_ok(behind > 1.2 and g.gush[1] < 0.8 and g.gush[0] == 1, "who falls behind gets mana sooner, the player's own stays")
	g.close()


## Nothing is lost when the phone goes out in the middle of keeping
func _check_keeper() -> void:
	var file := "user://keeper_test%d.json" % OS.get_process_id()
	Keeper.drop(file)
	_ok(Keeper.read(file) == null, "nothing is there")
	_ok(Keeper.write(file, {"a": 1}) and Keeper.write(file, {"a": 2}) and Keeper.read(file)["a"] == 2, "kept")
	FileAccess.open(file, FileAccess.WRITE).store_string("{\"a\": ")
	_ok(Keeper.read(file)["a"] == 1, "a torn file: the one before is read")
	_ok(Keeper.write(file, {"a": 3}) and Keeper.read(file)["a"] == 3, "and the next one is whole again")
	FileAccess.open(file + ".new", FileAccess.WRITE).store_string("{")
	_ok(Keeper.read(file)["a"] == 3, "a torn new one does no harm")
	DirAccess.remove_absolute(file)
	_ok(Keeper.read(file) is Dictionary, "gone between two names: one of the others is read")
	Keeper.drop(file)
	_ok(Keeper.read(file) == null, "dropped")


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


## What each of the units that came with the dragons can do
func _check_rares(rules: Rules) -> void:
	for id: String in ["storm_mage", "petal_queen", "butterfly_mage", "rose_countess"]:
		_ok(rules.cards.has(id) and FileAccess.file_exists("res://units/%s/unit.json" % id), "%s is in the game with moves of her own" % id)
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://units/butterfly_mage/unit.json"))
	_ok(about.get("butterflies", 0) == 8, "butterflies live around the butterfly mage")
	_ok(about.get("spirits", [{}])[0].get("count", 0) == 16, "and little spirits of light")
	var swarm := Butterflies.new(8, about["spirits"])
	_ok(swarm.multimesh.instance_count == 24 and swarm.multimesh.mesh.get_surface_count() == 1, "all of them are drawn at once")
	swarm.begin(Vector3.ZERO)
	_ok(not swarm.visible, "none before she stands there")
	for i in 30:
		swarm.follow(0.05, Vector3(1, 0, 0), 0, false, false)
	_ok(swarm.visible and swarm.position.x > 0.9, "they come and follow her")
	for i in 30:
		swarm.follow(0.05, Vector3(1, 0, 0), 0, false, true)
	_ok(not swarm.visible, "they are gone when she has fallen")
	swarm.free()
	for kind in Butterflies.KINDS:
		var some := Butterflies.new(0, [{"kind": kind, "count": 3}, {"count": 2}])
		_ok(some.multimesh.instance_count == 5 and some.kinds == ([Butterflies.KINDS.find(kind), 0] as Array[int]), "%s can live around a unit" % kind)
		some.free()
	rules = Rules.open(UnitLibrary.read_blows(), true)
	var now: Array[MatchSim] = []
	var g: MatchSim
	var stand := func(team: int, card: String, up: float) -> Body:
		var v := now[0]._add(team, card, 2, rules.places[2].x, rules.places[2].y - up)
		v.spawn = 0
		return v
	var strike := func(u: Body, at: Body) -> void:
		u.target = at
		u.atk = u.c.attacks[-1]
		now[0]._strike(u, u.atk.hits[0])
	var fresh := func() -> MatchSim:
		if now:
			now[0].close()
		now.assign([MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])])
		return now[0]

	g = fresh.call()
	var u: Body = stand.call(0, "paladin", 0)
	var a: Body = stand.call(1, "zombie", 30)
	var b: Body = stand.call(1, "zombie", -30)
	strike.call(u, a)
	_ok(a.hp < a.max_hp and b.hp < b.max_hp, "the paladin's third blow hurts all round him")

	g = fresh.call()
	u = stand.call(0, "cannoneer", 0)
	a = stand.call(1, "zombie", 100)
	b = stand.call(1, "zombie", 130)
	var c: Body = stand.call(1, "zombie", 180)
	strike.call(u, a)
	_ok(b.hp < b.max_hp and b.hp > a.hp and c.hp == c.max_hp, "the cannon hurts who stands close to the one it hits, and less")

	g = fresh.call()
	u = stand.call(0, "duelist", 0)
	a = stand.call(1, "swordsman", 30)
	g._hurt(u, 80, "", a)
	_ok(u.hp == u.max_hp and a.hp < a.max_hp, "the duelist gives the first blow back")
	g._hurt(u, 80, "", a)
	_ok(u.hp < u.max_hp, "but not the second")

	g = fresh.call()
	u = stand.call(0, "moon_priestess", 0)
	a = stand.call(1, "zombie", 80)
	b = stand.call(0, "zombie", -20)
	c = stand.call(0, "zombie", -30)
	b.hp = 300
	c.hp = 200
	strike.call(u, a)
	_ok(c.hp == 240 and b.hp == 300, "the priestess heals who is hurt most")

	g = fresh.call()
	u = stand.call(0, "thorn_lancer", 0)
	a = stand.call(1, "swordsman", 30)
	g._hurt(u, 100, "", a)
	_ok(is_equal_approx(a.max_hp - a.hp, 30), "who strikes the lancer is hurt by thorns")

	g = fresh.call()
	u = stand.call(0, "tinkerer", 0)
	u.hp = 0
	g._fall(u)
	_ok(g.units.any(func(v: Body) -> bool: return v.card == "goblin_warrior" and v.team == 0), "the tinkerer climbs down from the wreck")

	g = fresh.call()
	u = stand.call(0, "swordsman", 0)
	_ok(g._spur(u, "tempo") == 0, "nobody drums")
	stand.call(0, "drummer", -20)
	stand.call(0, "winged_stag", -20)
	stand.call(1, "drummer", 40)
	_ok(is_equal_approx(g._spur(u, "tempo"), 0.3) and is_equal_approx(g._spur(u, "hurry"), 0.4), "drums and the winged stag drive the friends on")

	g = fresh.call()
	u = stand.call(0, "headless", 0)
	u.hp = 0
	g._fall(u)
	_ok(u.hp > 0 and not u.fallen, "the headless knight gets up")
	u.hp = 0
	g._fall(u)
	_ok(u.hp <= 0 and u.fallen, "once")

	g = fresh.call()
	u = stand.call(0, "necromancer", 0)
	g._step_gift(u)
	_ok(g.units.size() == 1, "without a foe the necromancer calls nobody")
	u.target = stand.call(1, "zombie", 80)
	g._step_gift(u)
	g._step_gift(u)
	_ok(g.units.filter(func(v: Body) -> bool: return v.card == "bones" and v.team == 0).size() == 1, "in a fight he calls one after the other")

	g = fresh.call()
	u = stand.call(0, "gravekeeper", 0)
	u.hp = 200
	a = stand.call(1, "zombie", 40)
	a.hp = 0
	g._fall(a)
	_ok(u.hp == 280 and u.fed == 1, "the gravekeeper feeds on the fallen")

	g = fresh.call()
	u = stand.call(0, "vulture", 0)
	a = stand.call(1, "zombie", 30)
	b = stand.call(1, "zombie", 90)
	b.hp = 100
	_ok(g._find_target(u) == b, "the vulture looks for the weakest")
	u = stand.call(0, "falcon", 0)
	c = stand.call(1, "swordsman", 95)
	_ok(g._find_target(u) == c, "the falcon for the farthest")

	g = fresh.call()
	u = stand.call(0, "owl", 0)
	a = stand.call(1, "bone_ogre", 30)
	strike.call(u, a)
	var first := a.max_hp - a.hp
	strike.call(u, a)
	_ok(is_equal_approx(first, 2 * (a.max_hp - a.hp - first)), "the owl's first blow is twice as hard")

	g = fresh.call()
	a = stand.call(1, "bone_ogre", 80)
	for card: String in ["wisp", "moth_rider", "wasp_rider", "night_witch"]:
		strike.call(stand.call(0, card, 0), a)
	_ok(a.slowed > g.tick and a.dulled > g.tick and a.sick > g.tick and a.cursed > g.tick, "wisp, moth, wasp and witch leave something behind")
	b = stand.call(0, "elf_tree", 60)
	strike.call(a, b)
	_ok(b.max_hp - b.hp < 200, "who is cursed strikes weaker")

	g = fresh.call()
	u = stand.call(0, "ornithopter", 0)
	a = stand.call(1, "zombie", 40)
	b = stand.call(1, "zombie", 100)
	strike.call(u, a)
	_ok(a.hp < a.max_hp and b.hp < b.max_hp, "bombs fall in a row")

	g = fresh.call()
	u = stand.call(0, "guardian_angel", 0)
	a = stand.call(0, "zombie", 40)
	g._step_gift(u)
	g._hurt(a, 100)
	_ok(is_equal_approx(a.max_hp - a.hp, 100 - g.rules.cards["guardian_angel"].shields), "the angel's shield takes a part")

	g = fresh.call()
	u = stand.call(0, "wind_elemental", 0)
	a = stand.call(1, "zombie", 48)
	b = stand.call(1, "zombie", -48)
	strike.call(u, a)
	_ok(a.hp < a.max_hp and b.hp < b.max_hp and g.dist(a, b) < 90, "the whirlwind draws them together")

	g = fresh.call()
	u = stand.call(0, "harpy", 0)
	a = stand.call(1, "zombie", 30)
	a.hp = 1
	g.mana[0] = 2.0
	strike.call(u, a)
	_ok(is_equal_approx(g.mana[0], 3), "the red raider steals mana")

	g = fresh.call()
	u = stand.call(0, "rocket_goblin", 0)
	a = stand.call(1, "bone_ogre", 30)
	strike.call(u, a)
	g._fall(u)
	_ok(u.hp <= 0 and a.hp < a.max_hp, "the rocket bursts")

	g = fresh.call()
	u = stand.call(0, "gargoyle", 0)
	u.down = 10
	g._hurt(u, 100)
	_ok(u.max_hp - u.hp < 60, "a gargoyle at rest is of stone")

	g = fresh.call()
	u = stand.call(0, "reaper", 0)
	a = stand.call(1, "bone_ogre", 30)
	a.hp = 400
	strike.call(u, a)
	_ok(a.hp <= 0, "the reaper ends what is nearly over")

	g = fresh.call()
	u = stand.call(0, "swordsman", 0)
	a = stand.call(1, "bone_ogre", 30)
	b = stand.call(1, "bone_ogre", 60)
	c = stand.call(1, "bone_ogre", -90)
	strike.call(u, a)
	_ok(a.hp < a.max_hp and b.hp == b.max_hp, "a swordsman alone hits one")
	stand.call(0, "storm_mage", -20)
	a.hp = a.max_hp
	g.events.clear()
	strike.call(u, a)
	_ok(is_equal_approx(b.max_hp - b.hp, floorf((a.max_hp - a.hp) * rules.cards["storm_mage"].jolt + 0.5)) and c.hp == c.max_hp, "beside the storm mage lightning leaps on to who stands close, not farther")
	_ok(g.events.filter(func(e: Dictionary) -> bool: return e["type"] == "leap").size() == 1, "and to one only")

	g = fresh.call()
	u = stand.call(0, "swordsman", 0)
	a = stand.call(1, "bone_ogre", 30)
	strike.call(u, a)
	var alone := a.max_hp - a.hp
	stand.call(0, "petal_queen", -20)
	a.hp = a.max_hp
	strike.call(u, a)
	_ok(is_equal_approx((a.max_hp - a.hp) / alone, 1 + rules.cards["petal_queen"].cheer), "beside the petal queen friends strike harder")

	g = fresh.call()
	u = stand.call(0, "swordsman", 0)
	a = stand.call(1, "bone_ogre", 30)
	u.hp = 100
	strike.call(u, a)
	_ok(u.hp == 100, "a swordsman alone does not heal")
	stand.call(0, "rose_countess", -20)
	a.hp = a.max_hp
	strike.call(u, a)
	_ok(is_equal_approx(u.hp - 100, (a.max_hp - a.hp) * 0.25), "beside the countess friends drink a quarter of what they take")

	g = fresh.call()
	u = stand.call(0, "butterfly_mage", 0)
	a = stand.call(0, "zombie", 40)
	b = stand.call(1, "zombie", 60)
	g._step_gift(u)
	_ok(a.veil and not u.veil, "the butterflies fly to a friend")
	g._hurt(a, 100, "", b)
	_ok(a.hp == a.max_hp and not a.veil, "they take one blow whole")
	g._hurt(a, 100, "", b)
	_ok(a.hp < a.max_hp, "but not the second")
	g._step_gift(u)
	_ok(not a.veil and u.due == g.tick + 60, "and need three seconds to come again")
	now[0].close()

## The sixteen heroes and rare ones of 12-31, each for what it alone can do
func _check_heroes(rules: Rules) -> void:
	rules = Rules.open(UnitLibrary.read_blows(), true)
	var now: Array[MatchSim] = []
	var g: MatchSim
	var stand := func(team: int, card: String, up: float) -> Body:
		var v := now[0]._add(team, card, 2, rules.places[2].x, rules.places[2].y - up)
		v.spawn = 0
		return v
	var strike := func(u: Body, at: Body) -> void:
		u.target = at
		u.atk = u.c.attacks[-1]
		now[0]._strike(u, u.atk.hits[0])
	var fresh := func() -> MatchSim:
		if now:
			now[0].close()
		now.assign([MatchSim.new(rules, rules.tables[0], 5, [["zombie"], ["zombie"]])])
		return now[0]

	g = fresh.call()
	var u: Body = stand.call(0, "sword_master", 0)
	var a: Body = stand.call(1, "zombie", 30)
	var b: Body = stand.call(1, "bone_ogre", 90)
	a.hp = 10
	strike.call(u, a)
	_ok(a.hp <= 0 and b.hp < b.max_hp and u.target == b and g.dist(u, b) <= u.r + b.r + 1, "the sword master goes on to the next one")
	var once := b.max_hp - b.hp
	strike.call(u, b)
	_ok(is_equal_approx(b.max_hp - b.hp, once * 2), "and strikes once where nobody falls")

	g = fresh.call()
	u = stand.call(0, "rune_smith", 0)
	a = stand.call(0, "zombie", 30)
	b = stand.call(0, "zombie", -30)
	g._step_gift(u)
	g._step_gift(u)
	_ok(a.edge + b.edge == 30, "the smith whets one blade at a time")
	g.tick += 100
	g._step_gift(u)
	_ok(a.edge == 30 and b.edge == 30, "and then the blunter one")
	var c: Body = stand.call(1, "bone_ogre", 50)
	strike.call(a, c)
	_ok(is_equal_approx(c.max_hp - c.hp, 90), "whetted blades cut deeper")

	g = fresh.call()
	a = stand.call(0, "wall_archer", -20)
	b = stand.call(1, "elf_archer", 100)
	g._hurt(a, 50, "arrow", b)
	_ok(a.hp == a.max_hp - 50, "an archer in the open is hit")
	u = stand.call(0, "gate_golem", 20)
	g._hurt(a, 50, "arrow", b)
	_ok(a.hp == a.max_hp - 50, "behind the gate he is not")
	g._hurt(u, 50, "arrow", b)
	_ok(u.hp < u.max_hp, "the gate itself is")
	c = stand.call(1, "elf_archer", -120)
	g._hurt(a, 50, "arrow", c)
	_ok(a.hp == a.max_hp - 100, "nor does it help against who shoots from behind")

	g = fresh.call()
	u = stand.call(0, "net_hunter", 0)
	a = stand.call(1, "vulture", 60)
	b = stand.call(0, "zombie", 30)
	_ok(not g.can_hit(b, a), "a zombie does not reach a flyer")
	strike.call(u, a)
	_ok(g.can_hit(b, a) and a.rooted == g.tick + 40, "the net brings it down")

	g = fresh.call()
	u = stand.call(0, "moon_assassin", 0)
	a = stand.call(1, "bone_ogre", 40)
	b = stand.call(1, "zombie", 90)
	_ok(g.has(u, "cloak"), "the assassin comes unseen")
	u.target = b
	for i in 3:
		g._step_unit(u)
	_ok(u.leapt and u.y < b.y, "and stands behind the weakest")
	b.hp = 10
	u.auras.clear()
	strike.call(u, b)
	_ok(g.has(u, "cloak") and not u.leapt, "who slays is gone again")

	g = fresh.call()
	u = stand.call(0, "star_seer", 0)
	a = stand.call(1, "zombie", 60)
	b = stand.call(1, "zombie", 120)
	c = stand.call(1, "zombie", 130)
	g._step_gift(u)
	_ok(b.hp < b.max_hp and c.hp < c.max_hp and a.hp == a.max_hp, "the star falls where most stand")

	g = fresh.call()
	a = stand.call(0, "zombie", 0)
	stand.call(0, "crystal_unicorn", -30)
	for card: String in ["wisp", "wasp_rider", "druid", "spider_queen"]:
		strike.call(stand.call(1, card, 40), a)
	_ok(a.slowed <= g.tick and a.sick <= g.tick and a.rooted <= g.tick, "beside the unicorn nothing clings")

	g = fresh.call()
	u = stand.call(0, "sleep_harpist", 0)
	a = stand.call(1, "zombie", 60)
	strike.call(u, a)
	var y := a.y
	for i in 5:
		g._step_unit(a)
	_ok(a.asleep > g.tick and a.y == y, "the harp puts to sleep")
	g._hurt(a, 10)
	_ok(a.asleep <= g.tick, "a blow wakes up")

	g = fresh.call()
	u = stand.call(0, "goblin_boss", 0)
	a = stand.call(0, "goblin_warrior", 30)
	b = stand.call(0, "zombie", 30)
	for v: Body in [a, b]:
		v.hp = 0
		g._fall(v)
	_ok(u.edge == 40, "the boss rages for goblins only")

	g = fresh.call()
	u = stand.call(0, "two_head_troll", 0)
	a = stand.call(1, "bone_ogre", 30)
	b = stand.call(1, "bone_ogre", -30)
	c = stand.call(1, "bone_ogre", 35)
	strike.call(u, a)
	_ok([a, b, c].filter(func(v: Body) -> bool: return v.hp < v.max_hp).size() == 2, "two heads hit two")

	g = fresh.call()
	u = stand.call(0, "swamp_toad", 0)
	a = stand.call(1, "zombie", 40)
	u.target = a
	g._step_gift(u)
	_ok(a.inside == u and not g.active(a), "the toad swallows a small one")
	g.tick += 80
	g._step_gift(u)
	_ok(not a.inside and g.active(a) and a.hp < a.max_hp, "and spits it out")
	g.tick += 100
	g._step_gift(u)
	_ok(a.inside == u, "then once more")
	u.hp = 0
	g._digest(u)
	_ok(g.active(a), "who dies sets free")
	b = stand.call(1, "bone_ogre", 40)
	u = stand.call(0, "swamp_toad", 60)
	a.hp = 0
	u.target = b
	g._step_gift(u)
	_ok(not b.inside, "an ogre is too big")

	g = fresh.call()
	u = stand.call(0, "trap_goblin", 0)
	g._step_gift(u)
	g._step_gift(u)
	_ok(g.traps.size() == 1, "one trap at a time")
	a = stand.call(1, "vulture", 0)
	b = stand.call(0, "zombie", 0)
	g._step_traps()
	_ok(g.traps.size() == 1, "it waits for a foe on foot")
	c = stand.call(1, "zombie", 5)
	g._step_traps()
	_ok(not g.traps and is_equal_approx(c.max_hp - c.hp, 120) and c.rooted == g.tick + 40, "it snaps shut")

	g = fresh.call()
	u = stand.call(0, "lich", 0)
	u.hp = 0
	g._fall(u)
	_ok(u.hp > 0 and u.egg > g.tick and not u.fallen, "the lich leaves his casket")
	g.tick = u.egg
	g._step_unit(u)
	_ok(u.egg == 0 and u.hp == u.max_hp / 2, "and is back")
	u.hp = 0
	g._fall(u)
	u.hp = 0
	g._fall(u)
	_ok(u.hp <= 0 and u.fallen, "who breaks the casket is rid of him")

	g = fresh.call()
	u = stand.call(0, "mask_mirror", 0)
	stand.call(1, "zombie", 60)
	stand.call(1, "bone_ogre", 100)
	a = stand.call(1, "elf_tree", 100)
	g._step_gift(u)
	g._step_gift(u)
	var copies := g.units.filter(func(v: Body) -> bool: return v.copy)
	_ok(copies.size() == 1 and copies[0].card == "elf_tree" and copies[0].team == 0 and copies[0].hp == a.max_hp / 2, "the mirror shows the strongest but no legend, once")

	g = fresh.call()
	u = stand.call(0, "spider_queen", 0)
	a = stand.call(1, "zombie", 40)
	strike.call(u, a)
	a.hp = 10
	strike.call(u, a)
	g._fall(a)
	var small := g.units.filter(func(v: Body) -> bool: return v.young)
	_ok(small.size() == 1 and small[0].team == 0 and small[0].max_hp < 200, "a spider creeps out of the web")

	g = fresh.call()
	u = stand.call(0, "plague_doctor", 0)
	a = stand.call(1, "vampire", 60)
	a.hp = 300
	strike.call(u, a)
	var ill := a.hp
	g._heal(a, 50)
	_ok(a.hp == ill, "who has the plague does not heal")
	g.tick += 101
	g._heal(a, 50)
	_ok(a.hp == ill + 50, "until it is over")
	now[0].close()


## The last stage of the arena is a real fight: who plays slowly and without a thought loses most of them
func _check_last_stage(rules: Rules) -> void:
	var foes := Foes.new(rules, Packs.new(rules))
	var me := Profile.new("user://last_test%d.json" % OS.get_process_id())
	me.arena = 4
	me.level = 5
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var lost := 0
	for i in 6:
		var who: String = rules.tribes.keys()[i % 4]
		var foe := Arena.foe(me, 4, foes, rules, who, dice)
		rules.spread(foe.map)
		var g := MatchSim.new(rules, foe.table, 70 + i, [Arena.lent(rules, who), foe.deck])
		g.levels = [{}, foe.levels]
		var even := Evener.new(g, foe.skill)
		var person := Bot.new(g, 0, {"pause": 300})
		var him := Bot.new(g, 1, foe.skill)
		var why := Why.new()
		while g.winner < 0:
			person.think()
			him.think()
			even.run()
			g.step()
			why.look(g)
			g.events.clear()
		lost += int(g.winner == 1)
		var told := why.tell(g)
		_ok(told.size() in [1, 2] and told.all(func(q: Array) -> bool: return q[0] != ""), "and hears why")
		g.close()
	rules.spread(Rules.USUAL)
	_ok(lost >= 4, "who does not try loses the last one: %d of 6" % lost)
	Keeper.drop("user://last_test%d.json" % OS.get_process_id())


## A person who lays a card every ten seconds and knows nothing more
func _close_win(rules: Rules, foe: Foe, deck: Array, start: int) -> bool:
	rules.spread(foe.map)
	var g := MatchSim.new(rules, foe.table, start, [deck, foe.deck])
	g.levels = [{}, foe.levels]
	var close := Close.new(g, foe.skill, foe.close, foe.close["until"])
	var person := Bot.new(g, 0, {"pause": 200})
	var him := Bot.new(g, 1, foe.skill)
	var wall := g.decks[1]
	wall.hp = wall.max_hp * 0.2
	close.before()
	wall.hp -= 80
	close.after()
	_ok(wall.max_hp * 0.2 - wall.hp >= 10 and g.siege[0] > 1, "a blow at a wall that is nearly down is still seen")
	wall.hp = wall.max_hp
	while g.winner < 0:
		person.think()
		if close.before():
			him.think()
		g.step()
		close.after()
		g.events.clear()
	g.close()
	rules.spread(Rules.USUAL)
	return g.winner == 0 and g.tick > 40 * Rules.TPS
