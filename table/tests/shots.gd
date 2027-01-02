extends SceneTree
## Pictures of the game without playing it, to look at:
##   xvfb-run -s "-screen 0 880x1912x24" godot --path table --rendering-driver opengl3 --resolution 880x1912 -s tests/shots.gd -- <folder> [tongue=en] [name ...]
## Names: lobby lobby2 lobby3 spells lands5 turn gather shop army season account news settings tongue seek seek2 seek3 seek4 seek5:<deck> deck deck2 album album2 book grown unowned card sheet:<card> menu play drag spell aura alarm magic near fight goblin dark human pause end break leap won crack shards lost time extra chance lands lands6 wind fort thorn worldtree dragon only:<any land> board:<five lands with - between them> crowd:<the same> lesson:<which>.<step>[.<ticks more>[.<ticks after it goes near>]] hint bond castle castle2 name account2 shop3 middle ring mark entry entry2 entry3 words shop2 odds locked craft craft2 craft3 auto out own signed records altar gather2 burst2 common rare epic wait legend ten first rip:<hundredths of a second> breath:<tribe>[:<seconds after it began>] ladies:<cards with - between them>[:<seconds>]. Time is stepped by hand, so a slow computer gives the same picture.

var _main: Node
var _to: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_to = args[0]
	seed(4)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	while not _main.hud:
		await process_frame
	_main.set_process(false)
	_main.hud.set_process(false)
	_main.hud.me.lessons = 99
	_main.hud.me.bigness = int(OS.get_environment("BIG")) if OS.has_environment("BIG") else 1
	ScreenFit.fit(root, _main.hud.me.bigness)
	_main.hud.me.gain(_main.fight.rules.cards.keys().filter(func(id: String) -> bool: return not _main.hud.me.cards.has(id)))
	var tongue := Words.HOME
	if args.size() > 1 and args[1].begins_with("tongue="):
		tongue = args[1].get_slice("=", 1)
		args.remove_at(1)
	_main.speak(tongue)
	_main.hud.me.wide = OS.has_environment("WIDE")
	_main.hud.set_process(false)
	_main.hud._go("lobby")
	await create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false # only what is saved is drawn
	for name_ in args.slice(1) if args.size() > 1 else PackedStringArray(["menu", "play", "drag", "spell", "aura", "alarm", "magic", "near", "fight", "goblin", "dark", "human", "pause", "end"]):
		if name_.contains(":"):
			await call("_shot_" + name_.get_slice(":", 0), name_.substr(name_.find(":") + 1))
		else:
			await call("_shot_" + name_)
		await _save(name_)
	quit()


func _save(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_to, name_.replace(":", "_").replace(".", "")])
	RenderingServer.render_loop_enabled = false
	print(name_)


func _go(seconds: float) -> void:
	for i in int(seconds * 20):
		_main.fight.run(0.05)
	_main.hud._process(0.05)


func _begin(table: int, deck: String, seconds: int) -> void:
	_main.hud.choice.deck = deck
	_meet(table)
	var g: MatchSim = _main.fight.game
	for i in seconds:
		_go(1)
		g.mana[0] = 10
		g.play(0, 10, 330, 487)
		for k in g.hands[0].size():
			if k < 10 or k > 11:
				g.play(0, k, 110 if (k + i) % 2 else 330, 470)
	g.mana[0] = 6.4
	_go(1)


## A match against one of the plain opponents, always the same
func _meet(table: int) -> void:
	_main.hud.choice.foe = Foe.of_table(_main.fight.rules.tables[table])
	_main.hud.begin()


func _page(where: String, deck: String = "own") -> void:
	_main.hud.choice.deck = deck
	_main.hud.choice.changed.emit()
	_main.hud._go(where)
	await create_timer(2.5 if where == "lobby" else 0.6).timeout # it comes up softly, and cards are dealt


func _shot_lobby() -> void:
	await _page("lobby")


func _shot_lobby2() -> void:
	await _page("lobby", "elf")


func _shot_lobby3() -> void:
	await _page("lobby", Choice.CHANCE)


func _shot_spells() -> void:
	await _page("lobby")
	_main.hud._lobby._choose(2)
	await create_timer(2.5).timeout


func _shot_lands5() -> void:
	await _page("lobby")
	_main.hud._lobby._choose(3)
	await create_timer(2.5).timeout


## Half way between two cards
func _shot_turn() -> void:
	await _page("lobby")
	var f: FanView = _main.hud._lobby.fan
	f._down(Vector2(300, 150))
	f._drag(235)


## The cards go back into the pile
func _shot_gather() -> void:
	await _page("lobby")
	_main.hud._lobby._choose(3)
	_main.hud._lobby.fan.set_process(false)
	_main.hud._lobby.fan.run(0.3)
	_main.hud._lobby.fan.queue_redraw()


func _shot_shop() -> void:
	await _page("shop")


## Signed in: the account, and the choice between two records
func _shot_signed() -> void:
	await _page("account")
	_main.net.cloud.who = {"id": "x", "mail": "anna@example.com", "by": "google"}
	_main.net._show_account()


func _shot_records() -> void:
	await _page("account")
	_main.net._choose({"save": JSON.stringify({"level": 7, "gold": 12850, "cards": {"bat": 1, "bones": 2}}), "time": "", "at": 1798531200})


func _shot_shop2() -> void:
	await _page("shop")
	_main.hud._shop._scroll.scroll_vertical = 9999
	_main.hud._shop._say("보석이 모자랍니다. 전투에서 이기면 모입니다")


func _shot_odds() -> void:
	await _page("shop")
	_main.hud._shop.odds.tell("elf")


func _shot_odds2() -> void:
	await _page("shop")
	_main.hud._shop.odds.tell(Packs.ANY)


func _shot_locked() -> void:
	for id: String in ["rider", "elf_tree", "druid"]:
		_main.hud.me.cards.erase(id)
	await _page("deck", Choice.OWN)
	_main.hud._decks._pick("elf")
	await create_timer(0.4).timeout


func _shot_own() -> void:
	await _page("deck", Choice.OWN)


func _craft() -> CraftView:
	_main.hud._open(_main.hud._craft)
	await create_timer(1.0).timeout
	return _main.hud._craft


func _shot_craft() -> void:
	await _craft()


## A touched card of the shelf while the deck is full
func _shot_craft4() -> void:
	var v: CraftView = await _craft()
	v._turn("aura")
	v._touch(v._on_shelf[1])
	await create_timer(0.3).timeout


## A card on its way up
func _shot_craft2() -> void:
	var v: CraftView = await _craft()
	v._card = v._on_shelf[2]
	v._seat = -1
	v._carry()
	v._finger = Vector2(210, 260)
	v._seek()
	v._renew()
	await create_timer(0.3).timeout


## Two places are free
func _shot_craft3() -> void:
	var v: CraftView = await _craft()
	v.take(4)
	v.take(15)
	await create_timer(0.4).timeout


## The opening of a pack with a card of every grade, at one moment of it
func _moment(which: Callable, key: String = Packs.ANY) -> void:
	var v: PackView = _main.hud._pack
	var list := []
	for id: String in ["swordsman", "goblin_knifer", "land_forest", "hook", "healer", "vampire"]:
		list.append({"card": id, "grade": _main.hud._shop._packs.grade(id), "fresh": id in ["hook", "vampire"]})
	v.bring(key, [list])
	_main.hud._open(v)
	v.modulate.a = 1
	v.set_process(false)
	await create_timer(0.8).timeout
	v.run(0)
	v._wait = false
	var to: float = which.call(v._cards)
	while v._t < to:
		v.run(minf(0.05, to - v._t + 0.0001))
		await create_timer(0.01).timeout # the pictures come one after the other
	v._wait = to == 0


## The pack after the lessons, when all of its cards lie there
func _shot_first() -> void:
	_main.hud.choice.welcome()
	_main.hud._open_gift()
	var v: PackView = _main.hud._pack
	v.modulate.a = 1
	v.set_process(false)
	await create_timer(0.8).timeout
	v._wait = false
	while v._t < v._over + 0.7:
		v.run(0.05)
		await create_timer(0.01).timeout


## One of the rules before the first lesson: basics:<page>.<seconds>
func _shot_basics(what: String) -> void:
	_main.hud.me.lessons = 0
	_main.hud.teach(0)
	var v: RulesView = _main.hud._basics
	v.set_process(false)
	v.at = int(what.get_slice(".", 0))
	v._turn()
	v.run(float(what.get_slice(".", 1)) / 10)


func _shot_present() -> void:
	_main.hud.choice.welcome()
	_main.hud.menu()
	await create_timer(0.8).timeout


func _shot_pass() -> void:
	_main.hud.me.lessons = 0
	_main.hud.teach(0)
	_main.hud._ask_pass()
	await create_timer(0.4).timeout


func _shot_altar() -> void:
	await _moment(func(_c: Array) -> float: return 0.0)


func _shot_gather2() -> void:
	await _moment(func(_c: Array) -> float: return 1.7, "goblin")


## The pack while it is torn, so many hundredths of a second after it began: rip:<n>
func _shot_rip(what: String) -> void:
	seed(int(what))
	await _moment(func(_c: Array) -> float: return PackView.TEAR + float(what) / 100, ["any", "human", "goblin", "dark"][int(what) % 4])


func _shot_burst2() -> void:
	await _moment(func(_c: Array) -> float: return PackView.BANG + 0.45)


func _shot_common() -> void:
	await _moment(func(c: Array) -> float: return c[2]["f"] + 0.12)


func _shot_rare() -> void:
	await _moment(func(c: Array) -> float: return c[3]["f"] + 0.3)


func _shot_epic() -> void:
	await _moment(func(c: Array) -> float: return c[4]["f"] + 0.25)


func _shot_wait() -> void:
	await _moment(func(c: Array) -> float: return c[5]["f"] - 0.25)


func _shot_legend() -> void:
	await _moment(func(c: Array) -> float: return c[5]["f"] + 1.3)


func _shot_skip() -> void:
	await _moment(func(c: Array) -> float: return c[1]["f"] + 0.3)


func _shot_ten() -> void:
	await _moment(func(_c: Array) -> float: return _main.hud._pack._over + 0.7)


func _shot_army() -> void:
	await _page("army")


func _shot_season() -> void:
	await _page("season")


func _shot_account() -> void:
	await _page("account")


func _shot_news() -> void:
	await _page("news")


func _shot_anew() -> void: ## only the trial version has it
	var was := Trial.on
	Trial.on = true
	_main._make_anew()
	Trial.on = was
	await _page("anew")


func _shot_settings() -> void:
	await _page("settings")


func _shot_tongue() -> void:
	await _page("tongue")


## The search for an opponent at one moment of it
func _seek(t: float) -> void:
	_main.hud._go("seek")
	var v: SeekView = _main.hud._seek
	v.set_process(false)
	v.modulate.a = 1
	await create_timer(0.4).timeout
	while v._t < t:
		v.run(0.05)


func _shot_seek() -> void:
	await _seek(1.6)


func _shot_seek2() -> void:
	await _seek(SeekView.SPIN + 0.3)


func _shot_seek3() -> void:
	await _seek(SeekView.SPIN + SeekView.REST + 1.6)


func _shot_seek4() -> void:
	seed(9)
	await _seek(SeekView.SPIN + SeekView.REST + 2.3)


## Our half with the people of a deck: seek5:<human|elf|goblin|dark|chance>
func _shot_seek5(deck: String) -> void:
	_main.hud.choice.deck = deck
	seed(deck.hash())
	await _seek(SeekView.SPIN + SeekView.REST + 1.6)


func _shot_deck() -> void:
	await _page("deck", "goblin")


func _shot_deck2() -> void:
	await _page("deck", Choice.CHANCE)


## Some cards are missing
func _shot_album() -> void:
	for id: String in ["rider", "elf_tree", "druid", "longshot", "cloak"]:
		_main.hud.me.cards.erase(id)
	_main.hud.me.levels = {"elf_archer": 5, "scout": 2, "elf_blade": 10}
	_main.hud.me.gain(["scout", "scout", "elf_archer", "boots", "boots", "boots"])
	_main.hud._menus["army"]._open = "elf"
	await _page("army")
	await create_timer(1.0).timeout


func _shot_album2() -> void:
	_main.hud.me.cards.erase("land_storm")
	_main.hud._menus["army"]._open = ""
	await _page("army")
	await create_timer(1.0).timeout


func _shot_grown() -> void:
	_main.hud.me.levels = {"vampire": 5}
	_main.hud.me.cards["vampire"] = 3
	_main.hud._card.open("vampire")
	await create_timer(0.6).timeout


func _shot_unowned() -> void:
	_main.hud.me.cards.erase("elf_tree")
	_main.hud._card.open("elf_tree")
	await create_timer(0.6).timeout


## A land that is being taken, and the sign when it is
func _shot_ring() -> void:
	_begin(0, "own", 8)
	var g: MatchSim = _main.fight.game
	for u in g.units:
		u.hp = 0
	_go(0.2)
	g.lands[3] = Land.new(3, "swamp", 1)
	_main.fight._lands.arrange(g.lands, true)
	g._add(0, "swordsman", 3, 200, 320)
	g._add(0, "elf_archer", 3, 240, 320)
	g._add(1, "bone_ogre", 2, 330, 480)
	g.mana = [0.0, 0.0]
	_go(2.4)
	_main.hud._entrance.hush()


func _shot_mark() -> void:
	_begin(0, "own", 8)
	var g: MatchSim = _main.fight.game
	for u in g.units:
		u.hp = 0
	_go(0.2)
	g.lands[3] = Land.new(3, "swamp", 1)
	_main.fight._lands.arrange(g.lands, true)
	for i in 3:
		g._add(0, ["swordsman", "elf_archer", "goblin_warrior"][i], 3, 190 + i * 30, 320)
	for i in 100:
		_go(0.05)
		if g.lands[3].owner == 0:
			break
	for i in 9:
		_go(0.05)


func _entry(card: String, k: float) -> void:
	_begin(0, "own", 14)
	var h: Hud = _main.hud
	h._top._sign.hush()
	h._entrance.hush()
	h._enter({"type": "summon", "card": card, "team": 0})
	h._entrance.run(Entrance.LONG[h._entrance._grade] * k)


func _shot_entry() -> void:
	_entry("hook", 0.4)


func _shot_entry2() -> void:
	_entry("healer", 0.4)


func _shot_entry3() -> void:
	_entry("vampire", 0.4)


func _shot_words() -> void:
	_begin(0, "own", 14)
	var g: MatchSim = _main.fight.game
	for f in g.units.filter(func(u: Body) -> bool: return u.team == 0):
		f.auras[["ward", "rage", "longshot", "leech"].pick_random()] = g.tick + 200
	for f in _main.fight.fighters:
		f.told.clear()
	_main.hud._entrance.hush()
	_go(0.5)
	_main.hud._entrance.hush()


func _shot_book() -> void:
	await _page("book")


func _shot_sheet(card: String) -> void:
	_main.hud._card.open(card)
	await create_timer(0.3).timeout


## A card that rises, so many tenths of a second after the tap: rise:<card>.<tenths>
func _shot_rise(what: String) -> void:
	var hud: Hud = _main.hud
	var q := what.split(".")
	hud._card.open(q[0])
	hud.me.gold = 9999
	hud.me.cards[q[0]] = 60
	await create_timer(0.4).timeout
	hud._card._raise()
	hud._card.rising.set_process(false)
	hud._card.rising._t = float(q[1]) / 10
	hud._card.rising.run(0)


func _shot_grind() -> void:
	_main.hud._card.open("pikeman")
	await create_timer(0.3).timeout
	_main.hud._card._ask()


func _shot_ground() -> void:
	await _shot_grind()
	_main.hud._card.sheet._grind()
	await create_timer(0.35).timeout


## The prizes of the levels: all taken, and the page moved down to them
func _shot_ranks() -> void:
	for n in [2, 3, 4, 5, 8, 10, 15, 25, 30]:
		Ranks.take(_main.hud.me, n)
	await _page("ranks")


func _shot_ranks2() -> void:
	await _shot_ranks()
	await create_timer(0.3).timeout
	(_main.hud._now as PlainPage)._scroll.scroll_vertical = 480


## The lobby, the deck and the table of who wears all of it
func _shot_worn() -> void:
	await _shot_ranks()
	await _page("lobby")


func _shot_slots() -> void:
	await _shot_ranks()
	_main.hud.choice.take_deck("own")
	await _page("deck")


## One card for dust
func _shot_drawn() -> void:
	_main.hud._go("army")
	(_main.hud._now as AlbumView).dust._take()
	_main.hud._pack._tear()
	for i in 80:
		_main.hud._pack.run(0.1)
		await create_timer(0.02).timeout


func _shot_card() -> void:
	_main.hud._card.open("vampire")
	await create_timer(0.3).timeout


## The table that plays by itself
func _shot_menu() -> void:
	_main.hud.watch()
	_go(12)


func _shot_play() -> void:
	_begin(0, "own", 24)


## The opening film after so many seconds
func _shot_opening(at: String) -> void:
	_main.hud._go("film")
	await create_timer(float(at)).timeout


## The pictures a second in the corner, as on a phone that labours
func _shot_frames() -> void:
	_begin(0, "own", 24)
	var c: FrameCount = _main.hud._count
	c.set_process(false)
	c.now = 47
	c.least = 33
	FrameCount.lowered = 2
	c.queue_redraw()


## Magic is cast: card:seconds,seconds,... one picture for each; "-" before the card: the other side casts it
func _shot_cast(what: String) -> void:
	var theirs := what.begins_with("-")
	var card := what.trim_prefix("-").get_slice(":", 0)
	_begin(0, "human", 22)
	var g: MatchSim = _main.fight.game
	for h: HandCard in g.hands[1] + g.hands[0]:
		h.ready = MatchSim.NEVER
	var side := 1 if theirs else 0
	var slot := g.hands[side].find_custom(func(h: HandCard) -> bool: return _main.fight.rules.cards[h.card].is_attack() != (_main.fight.rules.cards[card].aura > 0) and _main.fight.rules.cards[h.card].is_magic())
	g.hands[side][slot].card = card
	if not theirs:
		_main.hud._hand.deal()
	g.hands[side][slot].ready = 0
	g.hands[side][slot].spent = false
	for i in 9: # a crowd on every land
		var p: Rules.Place = _main.fight.rules.places[1 + i % 5]
		g._add(1 if i % 3 or not _main.fight.rules.cards[card].aura else 0, _main.fight.game.hands[1][i % 3].card, 1 + i % 5, p.x - 30 + i * 7, p.y - 10 + i * 3)
	for u in g.units:
		u.hp = u.max_hp
	_go(4)
	_main.hud._entrance.hush()
	_main.hud._spent.hush()
	g.mana[side] = 10
	_main.hud._spent.prepare([card])
	print("cast: ", g.play(side, slot, 0, 0), " on ", g.reached(side, _main.fight.rules.cards[card]).size())
	RenderingServer.render_loop_enabled = true
	var t := 0.0
	for s: String in what.get_slice(":", what.get_slice_count(":") - 1).split(","):
		while t < float(s):
			_main.fight.run(1 / 30.0)
			_main.hud._process(1 / 30.0)
			t += 1 / 30.0
			RenderingServer.render_loop_enabled = t > float(s) - 0.5 # what came before is not drawn: that takes long
			if RenderingServer.render_loop_enabled:
				await RenderingServer.frame_post_draw
			else:
				await process_frame
		root.get_texture().get_image().save_png("%s/cast_%s_%03d.png" % [_to, card, int(float(s) * 100)])


## A dragon leaps out of its card: leap_out:<tribe>:<seconds, seconds ...>
func _shot_leap_out(what: String) -> void:
	_begin(0, "human", 12)
	_go(1)
	_main.hud._entrance.hush()
	var tribe := what.get_slice(":", 0)
	var g: MatchSim = _main.fight.game
	_main.hud._entrance._faces.ask("dragon_" + tribe, "full")
	_main.fight._cast([["dragon_" + tribe]] + g.hands.map(func(h: Array) -> Array: return h.map(func(c: HandCard) -> String: return c.card)))
	g.hands[0][0].card = "dragon_" + tribe
	g.hands[0][0].ready = 0
	_main.hud._hand.deal()
	g.mana[0] = 10
	print("leaps out: ", g.play(0, 0, 160, 430))
	RenderingServer.render_loop_enabled = true
	var t := 0.0
	for s: String in what.get_slice(":", 1).split(","):
		while t < float(s):
			_main.fight.run(1 / 30.0)
			_main.hud._process(1 / 30.0)
			t += 1 / 30.0
			RenderingServer.render_loop_enabled = t > float(s) - 0.5
			if RenderingServer.render_loop_enabled:
				await RenderingServer.frame_post_draw
			else:
				await process_frame
		root.get_texture().get_image().save_png("%s/rise_%s_%03d.png" % [_to, tribe, int(float(s) * 100)])


## One land is being taken from the player, another has just been won
func _shot_alarm() -> void:
	_main.hud._hand.drop()
	_begin(0, "dark", 6)
	var g: MatchSim = _main.fight.game
	for u in g.units:
		u.hp = 0
	_go(0.2)
	g.lands[3] = Land.new(3, "swamp", 0)
	_main.fight._lands.arrange(g.lands)
	g._add(1, "bone_ogre", 2, 330, 480)
	_go(1.6)
	_main.fight._show({"type": "capture", "n": 3, "team": 0})
	_go(0.35)


## The brightest moments: stars fall on a crowd; seen near and from the table
func _shot_magic() -> void:
	_begin(0, "own", 14)
	var g: MatchSim = _main.fight.game
	for f in g.units.filter(func(u: Body) -> bool: return u.team == 0):
		f.auras[["ward", "rage", "longshot", "leech"].pick_random()] = g.tick + 200
	_go(0.3)
	_main.fight._show({"type": "fire", "x": 330.0, "y": 163.0, "r": 74.0})
	_main.fight._show({"type": "summon", "card": "elf_archer", "team": 0, "x": 330.0, "y": 487.0})
	_go(0.6)


func _shot_near() -> void:
	_main.hud._change_eye()
	_go(3)


func _shot_drag() -> void:
	var h: HandView = _main.hud._hand
	h._down(0, Vector2(220, 880))
	h._move(0, Vector2(225, 800))
	h._move(0, Vector2(300, 470))
	_go(0.1)


func _shot_fight() -> void:
	_main.hud._hand.drop()
	_main.hud._change_eye()
	_go(6)


## A dragon in the middle breathes at three foes
func _shot_breath(what: String) -> void:
	var tribe := what.get_slice(":", 0)
	_begin(1, tribe, 0)
	var g: MatchSim = _main.fight.game
	var mid: Rules.Place = g.rules.places[2]
	var stand := func(team: int, card: String, x: float, y: float) -> void:
		g._add(team, card, 2, mid.x + x, mid.y + y).spawn = 0
	_main.fight._cast([["dragon_" + tribe, "bone_ogre", "mace_knight", "elf_blade", "bones"]])
	_go(3)
	stand.call(0, "dragon_" + tribe, -20, 50)
	for x: float in [-30, 0, 30]:
		stand.call(1, "bone_ogre", x, -25)
	for i in 90:
		_main.fight.run(0.05)
		if _main.fight.fx.breath._streams:
			break
	_go(what.get_slice(":", 1).to_float() if what.contains(":") else 0.4)


## ladies:<cards with - between them>[:<seconds of fighting>]: they come towards us in the middle, seen from close by
func _shot_ladies(what: String) -> void:
	_main.hud._hand.drop()
	_begin(1, "human", 0)
	var g: MatchSim = _main.fight.game
	var mid: Rules.Place = g.rules.places[2]
	var who := what.get_slice(":", 0).split("-")
	_main.fight._cast([who])
	_go(3)
	for i in who.size():
		g._add(1, who[i], 2, mid.x + 26 * (i - (who.size() - 1) / 2.0), mid.y - 30).spawn = 0
	_go(what.get_slice(":", 1).to_float() if what.contains(":") else 1.5)
	var at := Vector3.ZERO
	for u in g.units:
		if u.team == 1 and u.card in who:
			at += _main.fight.fighter_of(u).position / who.size()
	_main.fight.camera.look_at_from_position(at + Vector3(1.3, 1.1, 3.6), at + Vector3(0.1, 0.3, 0))
	_main.fight._lands._beds.map(func(b: Variant) -> void:
		if b and b.sign_:
			b.sign_.visible = false)
	_main.hud.visible = false
	_main.fight._bars.visible_instance_count = 0


func _shot_goblin() -> void:
	_begin(1, "goblin", 26)


func _shot_dark() -> void:
	_begin(1, "dark", 26)


func _shot_human() -> void:
	_begin(2, "human", 26)


func _shot_pause() -> void:
	_main.hud.pause()


func _shot_end() -> void:
	await _over("own", 1, 4.6)


## The last scenes: the castle breaks, the winners come, a lost match, a match the clock decided
func _shot_break() -> void:
	await _over("human", 1, 1.3)


func _shot_won() -> void:
	await _over("human", 1, 5.5)


func _shot_lost() -> void:
	await _over("elf", 0, 5.5)


## The five newer lands
func _shot_lands() -> void:
	_begin(0, "dark", 3)
	var g: MatchSim = _main.fight.game
	var kinds: Array[String] = ["graveyard", "lava", "crystal", "desert", "storm"]
	for n in range(1, 6):
		g.lands[n] = Land.new(n, kinds[n - 1], 0 if n < 4 else 1)
	_main.fight._lands.arrange(g.lands, true)
	_go(3.95)
	_main.fight._show({"type": "bolt", "x": 330, "y": 170, "n": 5})
	_main.fight._show({"type": "raise", "x": 110, "y": 490, "team": 0})
	_go(0.1)


## The five of 12-29: three rare ones and two legends
func _shot_lands6() -> void:
	_begin(0, "own", 3)
	var g: MatchSim = _main.fight.game
	var kinds: Array[String] = ["fort", "wind", "worldtree", "thorn", "dragon"]
	for n in range(1, 6):
		g.lands[n] = Land.new(n, kinds[n - 1], 0 if n < 4 else 1)
	_main.fight._lands.arrange(g.lands, true)
	_go(3.95)
	_main.fight._show({"type": "nest", "n": 5, "team": 1})
	_main.fight._show({"type": "regrow", "x": 220, "y": 345, "team": 0})
	_go(0.3)


## One of them after the other, from near
func _shot_wind() -> void:
	await _alone("wind")


func _shot_fort() -> void:
	await _alone("fort")


func _shot_thorn() -> void:
	await _alone("thorn")


func _shot_worldtree() -> void:
	await _alone("worldtree")


func _shot_dragon() -> void:
	await _alone("dragon")


func _shot_only(name_: String) -> void:
	await _alone(name_.get_slice(":", 1))


## board:<five lands with - between them>: the table before anybody comes
func _shot_board(name_: String) -> void:
	_main.hud.choice.deck = "own"
	_meet(0)
	var g: MatchSim = _main.fight.game
	var kinds := name_.get_slice(":", 1).split("-")
	for n in range(1, 6):
		g.lands[n] = Land.new(n, kinds[n - 1], 0 if n < 3 else 1 if n > 3 else -1)
	_main.fight._lands.arrange(g.lands, true)
	_go(1.5)


## crowd:<five lands>: the same with a fight on every land
func _shot_crowd(name_: String) -> void:
	_shot_board(name_)
	var g: MatchSim = _main.fight.game
	_main.fight._cast([["bones", "mace_knight", "elf_blade"]])
	for n in range(1, 6):
		var place: Rules.Place = g.rules.places[n]
		for i in 4:
			g._add(i % 2, ["bones", "mace_knight", "elf_blade", "bones"][i], n, place.x - 45 + i * 30, place.y + 25 - 14 * i).spawn = 0
	_go(1.0)


func _alone(kind: String) -> void:
	_main.hud.choice.deck = "own"
	_meet(0)
	var g: MatchSim = _main.fight.game
	g.lands[3] = Land.new(3, kind, -1)
	_main.fight._lands.arrange(g.lands, true)
	_go(1.5)
	_main.fight._lands._beds[3].sign_.visible = false
	_main.fight.camera.look_at_from_position(Vector3(0.5, 4.1, 5.9), Vector3(0, 0.25, 0))


## The middle is laid first and is ours at once
func _shot_middle() -> void:
	_main.hud._hand.drop()
	_main.hud.choice.deck = "own"
	_meet(0)
	var g: MatchSim = _main.fight.game
	_go(6)
	g.play(0, 10, 330, 487)
	_go(1)
	g.lands[3] = Land.new(3, "", -1)
	g.hands[0][11].ready = 0
	g.play(0, 11, 220, 325)
	_go(1.5)
	_main.hud._top._banner.run(1.0, 440)
	_main.hud._top._banner.queue_redraw()


## A lesson, played as it asks until this step: lesson:0.4
func _shot_lesson(what: String) -> void:
	var at := what.split(".")
	_main.hud.me.lessons = 0
	_main.hud.teach(int(at[0]))
	_main.hud._resume()
	var coach: Coach = _main.hud._coach
	var end := int(at[1])
	for i in 2400:
		if coach.step >= end:
			break
		_step(0.05)
		if i % 20 == 0:
			Pupil.act(coach, _main.fight.game, _main.hud._hand)
	print("step ", coach.step, " after ", _main.fight.game.tick / 20, " s")
	for i in int(at[2]) if at.size() > 2 else 45:
		_step(0.05)
		if at.size() > 3 and i == 45:
			Pupil.act(coach, _main.fight.game, _main.hud._hand)
		if at.size() > 3 and _main.fight.camera.dashing(): # and then this far into the look from nearby
			for k in int(at[3]):
				_step(0.05)
			break


## The magic step of the lesson, as a player sees it: lesson_fire:<seconds after the tap, ...>
func _shot_lesson_fire(what: String) -> void:
	_main.hud.me.lessons = 0
	_main.hud.teach(0)
	_main.hud._resume()
	var coach: Coach = _main.hud._coach
	var spent: SpentView = _main.hud._spent
	var waited := 0 # a slow player: twenty seconds before the tap
	for i in 6000:
		if spent.visible:
			break
		_step(0.05)
		waited += 1 if coach._is("burn") else 0
		if i % 20 == 0 and (waited == 0 or waited > 400):
			Pupil.act(coach, _main.fight.game, _main.hud._hand)
	print("lesson fire: step ", coach.step, " ", spent.visible, " ", spent._card, " ", spent._element)
	RenderingServer.render_loop_enabled = true
	var t := 0.0
	for s: String in what.split(","):
		while t < float(s):
			_step(1 / 30.0)
			t += 1 / 30.0
			await RenderingServer.frame_post_draw
		print("lesson fire: ", t, " ", spent.visible, " ", spent._t, " step ", coach.step)
		root.get_texture().get_image().save_png("%s/fire_%03d.png" % [_to, int(float(s) * 100)])


## Every magic card of an ordinary match, used by a real finger: is its end seen, and for how long?
func _shot_plain_magic() -> void:
	_main.hud.me.lessons = Coach.many()
	_main.hud.begin()
	var g: MatchSim = _main.fight.game
	var spent: SpentView = _main.hud._spent
	var shot := 0
	for slot in g.hands[0].size():
		if not _main.fight.rules.cards[g.hands[0][slot].card].is_magic():
			continue
		for i in 4000:
			if g.problem(0, slot, 0, 0) == "" and not spent.visible and g.units.size() > 0 and _main.hud._hand.live:
				break
			g.mana[0] = 10 # a full purse, and somebody to bless
			if i % 40 == 0:
				g._add(0, "human_infantry" if "human_infantry" in _main.fight.rules.cards else g.hands[1].filter(func(h: HandCard) -> bool: return _main.fight.rules.cards[h.card].is_unit())[0].card, 5, 220, 500)
			_step(0.05)
		var box: Rect2 = _main.hud._hand.place_of(slot)
		for down: bool in [true, false]:
			var e := InputEventScreenTouch.new()
			e.pressed = down
			e.position = root.get_final_transform() * (box.position + Vector2(20, 20))
			root.push_input(e)
			_step(0.03)
		var late := 0.0
		while not spent.visible and late < 1:
			_step(0.02)
			late += 0.02
		var seen := 0.0
		RenderingServer.render_loop_enabled = true
		while spent.visible and seen < 8:
			_step(1 / 15.0)
			seen += 1 / 15.0
			await RenderingServer.frame_post_draw
			if absf(seen - 1.67) < 0.03:
				root.get_texture().get_image().save_png("%s/plain_%d.png" % [_to, shot])
		shot += 1
		print("plain: ", g.hands[0][slot].card, " spent ", g.hands[0][slot].spent, " late ", late, " seen ", snappedf(seen, 0.1), " of ", SpentView.ENDS[spent._element] if spent._element else 0, " problem ", g.problem(0, slot, 0, 0))


func _step(dt: float) -> void:
	_main.fight.run(dt)
	_main.hud._process(dt)


func _shot_castle() -> void:
	await _page("castle")


func _shot_castle2() -> void:
	await _page("castle")
	_main.hud._castles.look("dark")


func _shot_account2() -> void:
	await _page("account")
	_main.hud._menus["account"]._scroll.scroll_vertical = 330
	await create_timer(0.3).timeout


func _shot_name() -> void:
	await _page("account")
	_main.hud._menus["account"].naming.open()


func _shot_shop3() -> void:
	await _page("shop")
	_main.hud._shop._scroll.scroll_vertical = 830
	await create_timer(0.3).timeout


## The great sign when a people of ours stands together
func _shot_bond() -> void:
	_begin(0, "human", 9)
	_main.hud._top.tell({"type": "bond", "team": 0, "tribe": "human", "level": 2})
	for i in 90:
		_main.hud._top.run(0.05)
		if _main.hud._top._sign._tribe and _main.hud._top._sign._age > 0.6:
			break


## A card that would do much just now
func _shot_hint() -> void:
	_begin(0, "own", 12)
	for i in 100:
		_step(0.05)
		_main.fight.game.mana[0] = 9
		if _main.hud._hand._idea >= 0 and _main.hud._hand._idea_held < 0.7:
			break


func _until_laid(g: MatchSim) -> void:
	while not g.lays[0]:
		_go(0.5)
		g.play(0, 10, 330, 487)


func _shot_leap() -> void:
	await _over("human", 1, 2.42)


func _shot_crack() -> void:
	await _over("elf", 0, 2.9)


func _shot_shards() -> void:
	await _over("elf", 0, 3.45)


func _shot_time() -> void:
	_begin(0, "own", 14)
	_main.fight.game.tick = 2397
	_go(1.2)


## Overtime, mana three times as fast
func _shot_extra() -> void:
	_begin(0, "own", 14)
	var g: MatchSim = _main.fight.game
	g.extra = true
	g.tick = 2400 + 1200 - 70
	_go(0.4)


## Mana begins to flow faster: omen:<2 or 3>.<tenths of a second later>
func _shot_omen(what: String) -> void:
	_begin(0, "own", 14)
	var g: MatchSim = _main.fight.game
	g.tick = 1598 if what[0] == "2" else 2398
	g.extra = false
	for l in g.lands:
		if l:
			l.owner = -1
	g.decks[0].hp = g.decks[1].hp
	for i in 4 + int(what.get_slice(".", 1)) * 2:
		_go(0.05)


## A legend is let go over the table
func _shot_legend_asked() -> void:
	_begin(0, "own", 14)
	var g: MatchSim = _main.fight.game
	g.hands[0][0].card = "dragon_human"
	g.hands[0][0].ready = 0
	g.mana[0] = 10
	_main.hud._hand.deal()
	_go(0.4)
	_main.hud._hand._put(0, Vector2(330, 487))
	_main.hud._summon._t = 1


## And its card afterwards
func _shot_legend_spent() -> void:
	_shot_legend_asked()
	_main.hud._summon.answered.emit(true)
	_go(3)


func _shot_chance() -> void:
	_main.hud.choice.deck = Choice.CHANCE
	_meet(0)
	_go(1.2)


func _over(deck: String, team: int, seconds: float) -> void:
	_begin(0, deck, 22)
	_main.fight.game.decks[team].hp = 0
	for i in int(seconds * 5): # the words are drawn between
		_go(0.2)


func _shot_same() -> void: ## the moment that is also pictured from the web page
	_main.hud.choice.deck = "own"
	_meet(0)
	_go(6)
	var g: MatchSim = _main.fight.game
	g.play(0, 10, 330, 487)
	_go(1.5)
	for q: Array in [[0, 110], [1, 150], [3, 330], [2, 360]]:
		g.mana[0] = 10
		g.play(0, q[0], q[1], 490)
	_go(1.75)


## A row of blows from near, one picture every tenth of a second: <folder>/blow0.png ...
func _shot_blow() -> void:
	_main.fight.demo(7)
	_main.hud._start.visible = false
	_main.fight.camera.look_at_fight()
	for i in 480:
		_main.fight.run(0.05)
	for i in 6:
		_main.fight.run(0.05)
		_main.fight.run(0.05)
		await _save("blow%d" % i)


## A new unit in a fight: with:<card>[:<seconds>]
func _shot_with(what: String) -> void:
	var card := what.get_slice(":", 1)
	_begin(1, "human", 0)
	_main.fight._cast([[card, "goblin_warrior", "elf_blade", "bones", "goblin_knifer"]])
	var g: MatchSim = _main.fight.game
	var mid: Rules.Place = g.rules.places[2]
	_go(2)
	g._add(0, card, 2, mid.x, mid.y + 60).spawn = 0
	for x: float in [-30, 0, 30]:
		g._add(1, "goblin_warrior", 2, mid.x + x, mid.y - 30).spawn = 0
	_go(what.get_slice(":", 2).to_float() if what.count(":") > 1 else 1.0)


## Pictures for a film, 25 a second, of a dragon and its foes: film:<tribe>:<first picture>:<last>
func _shot_film(what: String) -> void:
	var tribe := what.get_slice(":", 1)
	var f: FightView = _main.fight
	_begin(1, tribe, 0)
	f._cast([["dragon_" + tribe, "mace_knight", "elf_blade", "bones", "goblin_warrior"]])
	_main.hud._coach.hide() # nothing lies over the picture
	_go(3)
	var g: MatchSim = f.game
	var mid: Rules.Place = g.rules.places[2]
	g._add(0, "dragon_" + tribe, 2, mid.x - 10, mid.y + 60).spawn = 0
	for x: float in [-45, -15, 15, 45]:
		g._add(1, "goblin_warrior" if tribe != "goblin" else "bones", 2, mid.x + x, mid.y - 35 - absf(x) * 0.3).spawn = 0
	for i in int(what.get_slice(":", 3)):
		f.run(0.04)
		_main.hud._process(0.04)
		if i < int(what.get_slice(":", 2)):
			continue
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/film_%s_%03d.jpg" % [_to, tribe, i], 0.92)
		RenderingServer.render_loop_enabled = false


## Pictures for a film of one hero against weak foes, 25 a second; at the picture "slain" he is struck down: hero:<card>:<first>:<last>:<slain>[:<every>[:<friends>[:<foes>]]]
func _shot_hero(what: String) -> void:
	var card := what.get_slice(":", 0)
	var f: FightView = _main.fight
	_begin(1, "human", 0)
	var friends := what.get_slice(":", 5).split(",", false) if what.get_slice_count(":") > 5 else PackedStringArray()
	var foes := what.get_slice(":", 6).split(",", false) if what.get_slice_count(":") > 6 else PackedStringArray(["goblin_warrior", "goblin_warrior", "goblin_warrior", "goblin_warrior"])
	var every := maxi(1, int(what.get_slice(":", 4))) if what.get_slice_count(":") > 4 else 1
	f._cast([[card] + Array(friends) + Array(foes)])
	_main.hud._change_eye()
	_main.hud.hide()
	_go(3)
	var g: MatchSim = f.game
	for u in g.units:
		u.hp = 0
	_go(3)
	var mid: Rules.Place = g.rules.places[2]
	var far: float = 40 if g.rules.cards[card].ranged else 70
	var me := g._add(0, card, 2, mid.x, mid.y + far)
	me.spawn = 0
	for k in friends.size():
		var one := g._add(0, friends[k], 2, mid.x + (k + 1) * (38 if k % 2 else -38), mid.y + far + 12)
		one.spawn = 0
		if card == "goblin_boss": # they fall soon
			one.hp *= 0.35
	for k in foes.size():
		var x := (k - (foes.size() - 1) / 2.0) * 40
		var foe := g._add(1, foes[k], 2, mid.x + x, mid.y - 55 - absf(x) * 0.4)
		foe.spawn = 0
		if not friends and card != "swamp_toad":
			foe.hp *= 0.42
	var slain := int(what.get_slice(":", 3))
	for i in int(what.get_slice(":", 2)):
		if i == slain:
			for u in g.units:
				if u.team == 1:
					u.hp = 0
			me.hp = 0.0
		f.run(0.04)
		_main.hud._process(0.04)
		if i < int(what.get_slice(":", 1)) or i % every:
			continue
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/hero_%s_%03d.jpg" % [_to, card, i], 0.92)
		RenderingServer.render_loop_enabled = false


## Six new units against six others, seen from near: party:<card>,<card>...
func _shot_party(what: String) -> void:
	var cards := what.get_slice(":", 1).split(",")
	_begin(1, "human", 0)
	_main.fight._cast([Array(cards) + ["goblin_warrior", "bones"]])
	_main.hud._change_eye()
	_go(3)
	var g: MatchSim = _main.fight.game
	var mid: Rules.Place = g.rules.places[2]
	for i in cards.size():
		g._add(0 if i < 3 else 1, cards[i], 2, mid.x + (i % 3 - 1) * 55, mid.y + (95 if i < 3 else -40)).spawn = 0
	_go(1.1)


## New units of ours in a fight, seen from near: squad:<card>,<card>...:<seconds>
func _shot_squad(what: String) -> void:
	var cards := what.get_slice(":", 1).split(",")
	_begin(1, "human", 0)
	_main.fight._cast([Array(cards) + ["goblin_warrior"]])
	_main.hud._change_eye()
	_main.hud._coach.hide()
	_go(3)
	var g: MatchSim = _main.fight.game
	var mid: Rules.Place = g.rules.places[2]
	for i in cards.size():
		g._add(0, cards[i], 2, mid.x + 14 + (i - (cards.size() - 1) * 0.5) * 32, mid.y + 62 + (i % 2) * 26).spawn = 0
	for x: float in [-50, -17, 17, 50]:
		g._add(1, "goblin_warrior", 2, mid.x + x, mid.y - 30).spawn = 0
	_go(what.get_slice(":", 2).to_float())


## Played by the computer, just switched on; switched off again
func _shot_auto() -> void:
	await _shot_play()
	_main.hud._top.auto_pressed.emit()
	_main.hud._top.switched._t = 0.5
	_main.hud._top.switched.set_process(false)
	_main.hud._top.switched.queue_redraw()


## Only what was gathered shines
func _shot_out() -> void:
	_main.hud.me.trial_cards = false
	_main.hud.me.gain(["paladin", "land_ice", "vampire", "longshot"])
	await _page("army")
	await create_timer(1.0).timeout
	_main.hud._menus["army"]._scroll.scroll_vertical = 430
	await create_timer(1.0).timeout


## What a button is for, told in the first matches
func _shot_tip(key: String) -> void:
	_begin(0, "own", 6)
	var tip: Tip = _main.hud._top.tip
	_main.hud.me.tips = {"eye": 9, "turn": 9, "auto": 9, "pause": 9}
	_main.hud.me.tips.erase(key)
	for i in 100:
		tip.run(0.1, _main.hud._top.size, false)
		if tip.visible and tip._t > 0.5:
			break


## map:<three, four or five>: the table before anybody comes, and after some seconds of a match between two computers
func _shot_map(which: String) -> void:
	_main.hud.choice.deck = "own"
	var foe := Foe.of_table(_main.fight.rules.tables[0])
	foe.map = which.get_slice(":", 0)
	_main.hud.choice.foe = foe
	_main.hud.begin()
	_main.fight.auto = true
	_go(float(which.get_slice(":", 1)) if ":" in which else 1.0)


## The send-off at one moment: sendoff:<speech, choose, dealt or away>:<seconds>
func _shot_sendoff(which: String) -> void:
	_main.hud.me.sent = ""
	_main.hud._open(_main.hud._send)
	var v: SendOff = _main.hud._send
	v.set_process(false)
	v.modulate.a = 1
	var to := which.get_slice(":", 0)
	v._all = 2
	if to == "choose":
		v._turn(SendOff.CHOOSE)
	elif to != "speech":
		v._take("human")
		if to == "away":
			v._leave()
	await create_timer(0.3).timeout
	v._t = float(which.get_slice(":", 1))
	v.run(0.01)
	await create_timer(0.3).timeout


## arena:<stages won>[:<lobby, account, craft, deck or end>]: how a new player sees it who has come so far
func _shot_arena(which: String) -> void:
	var me: Profile = _main.hud.me
	me.trial_cards = false
	me.arena = int(which.get_slice(":", 0))
	me.badge = str(me.arena) if me.arena else ""
	me.level = 1 + me.arena
	me.parcel = []
	me.changed.emit()
	var page := which.get_slice(":", 1) if ":" in which else "arena"
	if page == "seek":
		me.trial_cards = true
		await _seek(SeekView.SPIN + SeekView.REST + 1.6)
		return
	if page not in ["end", "meet", "play"]:
		await _page(page)
		return
	_main.hud.climb(me.arena, Arena.people(me.arena, "elf"))
	_main.hud._seek.set_process(false)
	_main.hud._seek.modulate.a = 1
	if page == "meet":
		for i in 50:
			_main.hud._seek.run(0.05)
			await process_frame # its pictures come meanwhile
		await create_timer(0.3).timeout
		return
	_main.hud.begin()
	_go(2)
	if page == "play":
		return
	_main.fight.game.decks[1].hp = 0
	for i in 28:
		_go(0.2)


## ad:<won, lost, page, last or got>: the button for twice the gold, its page, the end of it, and after it
func _shot_ad(which: String) -> void:
	_main.hud._ad.visible = false # left open by another picture
	await _over("elf" if which == "lost" else "human", 0 if which == "lost" else 1, 5.5)
	if which in ["won", "lost"]:
		return
	_main.hud._end.double.pressed.emit()
	_main.hud._ad.run(2.2 if which == "page" else 9.0)
	if which == "got":
		_main.hud._ad.take.pressed.emit()
		_go(0.2)
