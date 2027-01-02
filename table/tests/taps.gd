extends SceneTree
## Walks through the pages with real taps, plays a match to its end and comes back:
##   xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 --fixed-fps 60 -s tests/taps.gd [-- pages|cards|match|tongues|lessons]
## Without a word all four parts; side by side each needs its own XDG_DATA_HOME.

var _main: Node
var _failed := 0
var _gold: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var kept := {}
	for file: String in [Choice.FILE, Profile.FILE]:
		if FileAccess.file_exists(file):
			kept[file] = FileAccess.get_file_as_string(file)
			DirAccess.remove_absolute(file)
	Trial.on = false
	Gate.open = true # _gates looks at the locks
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	while not _main.hud:
		await process_frame
	_main.set_process(false)
	RenderingServer.render_loop_enabled = false # nothing is looked at; needs --fixed-fps, and goes if the game gets GPU particles
	var hud: Hud = _main.hud
	hud.choice.take_deck("own")
	var part := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	_is("who is new begins with the first lesson at once", _main.fight.playing and hud._now == null and hud._coach.at == 0)
	if part == "lessons":
		await _learn(hud)
	hud.me.lessons = 99
	hud.begin_day()
	_is("everyone else begins with the lobby", hud._now == hud._lobby)
	if part in ["", "pages"]:
		await _walk(hud)
	if part in ["", "cards"]:
		var slow := func() -> void: OS.delay_msec(16) # the fan and the sounds go by the real clock
		process_frame.connect(slow)
		await _turn_cards(hud)
		await _shop(hud)
		process_frame.disconnect(slow)
		await _own_deck(hud)
	if part in ["", "match"]:
		await _match(hud)
	if part in ["", "tongues"]:
		await _speak()
	for file: String in [Choice.FILE, Profile.FILE]:
		if kept.has(file):
			FileAccess.open(file, FileAccess.WRITE).store_string(kept[file])
		else:
			DirAccess.remove_absolute(file)
	print("%d failed" % _failed)
	quit(1 if _failed else 0)


## Who is new cannot pass the lesson; it ends with the first pack
func _learn(hud: Hud) -> void:
	for n in Coach.many():
		_is("lesson %d begins" % n, _main.fight.playing and hud._now == null and hud._coach.at == n)
		_is("it cannot be left", not hud._leave.visible)
		_is("the computer cannot be asked to play", not hud._top._auto.visible)
		_is("it begins at once", not hud._basics.visible and not paused)
		var beat := 300 # the first one as slowly as somebody who has never played: one act in 15 seconds
		for i in 12000:
			_main.fight.run(0.05)
			hud._process(0.05)
			if hud._coach.step < 1:
				var g: MatchSim = _main.fight.game # an eager player: its magic is gone before it is asked for
				for k in g.hands[0].size():
					if _main.fight.rules.cards[g.hands[0][k].card].is_magic() and g.problem(0, k, 0, 0) == "":
						g.play(0, k, 0, 0)
			if i % beat == 0:
				Pupil.act(hud._coach, _main.fight.game, hud._hand)
			if hud._end.visible and hud._end._t > 3:
				break
		_is("lesson %d: every step was reached (%d) and it is won after %d s" % [n, hud._coach.step, _main.fight.game.tick / 20], hud._coach.step == Coach.lesson(n)["steps"].size() - 1 and _main.fight.game.winner == 0)
		_is("lesson %d is done" % n, hud.me.lessons == n + 1 and hud.me.met == 0)
		await _tap(hud._end._again)
	if OpeningView.has_film(): # it is not in the repository
		_is("then the film is shown", hud._now == hud._opening and hud._opening._player.is_playing() and hud.me.film)
		await create_timer(1.5).timeout
		await _tap(hud._opening)
		hud._back()
		_is("the first time nothing but its end leads on", hud._now == hud._opening and hud._opening._skip.modulate.a == 0)
		hud._opening._player.finished.emit()
	_is("then comes the lobby at once, without a pack", hud._now == hud._lobby and hud.choice.deck == Choice.OWN)
	_is("and the first deck is there", hud.choice.dealt().size() == 16 and hud.choice.dealt().all(func(id: String) -> bool: return hud.me.cards.get(id, 0) > 0))
	if OpeningView.has_film():
		await _tap(hud._lobby.sides["film"])
		await _tap(hud._opening)
		_is("asked for again: a finger that is still there does not end it", hud._now == hud._opening and hud._opening._skip.modulate.a == 0)
		await create_timer(1.5).timeout
		await _tap(hud._opening)
		_is("one touch only asks", hud._now == hud._opening and hud._opening._skip.modulate.a > 0.5)
		await _tap(hud._opening)
		_is("but a second one does", hud._now == hud._lobby)
		hud._opening.again = false
		hud._open(hud._opening)
		hud._opening._player.paused = true
		for i in 40:
			hud._opening._process(0.25)
		_is("a film that does not run holds nobody", hud._now == hud._lobby)
		hud._opening._player.paused = false
	# who passed the lessons over in an older version can still do them later
	hud.me.owed = Coach.many()
	var had := [hud.me.gold, hud.me.gems]
	for n in Coach.many():
		hud._coach.at = n
		hud._learned()
	_is("who does them later gets it once", hud.me.gold > had[0] and hud.me.gems > had[1] and hud.me.owed == 0)
	had = [hud.me.gold, hud.me.gems]
	hud._coach.at = 0
	hud._learned()
	_is("and not again", [hud.me.gold, hud.me.gems] == had)
	hud.teach(0)
	_is("who looks again reads the rules, and nothing moves", hud._basics.visible and paused)
	for i in RulesView.PAGES.size():
		_is("rule %d" % (i + 1), hud._basics.visible and hud._basics.at == i)
		if i == 1: # the leaves also turn under the finger, back and on
			await _drag(Vector2(120, 400), Vector2(320, 410))
			_is("drawn to the right it goes back", hud._basics.at == 0)
			await _drag(Vector2(320, 400), Vector2(120, 410))
			_is("drawn to the left it goes on", hud._basics.at == 1)
		await _tap(hud._basics.next)
	_is("then it goes on", not hud._basics.visible and not paused)
	hud._coach.end()


## The decks, the opponents, a match given up and a match won
func _match(hud: Hud) -> void:
	hud.me.gain(_main.fight.rules.cards.keys())
	hud._go("lobby")
	hud._go("deck")
	for i in 6:
		await _tap(hud._decks._picks[i])
		_is("deck %d" % i, hud.choice.deck == hud.choice.decks()[i])
	await _tap(hud._decks._picks[3])
	var cell: Control = hud._decks._cards.find_children("*", "CardCell", true, false)[0]
	await _tap(cell)
	_is("a card opens", hud._card.visible)
	await _tap_at(Vector2(220, 900))
	_is("a tap closes it and nothing below is touched", not hud._card.visible and hud._now == hud._decks)
	await _tap(hud._decks._done)
	_is("back from the decks", hud._now == hud._lobby)
	_is("the fan has the new deck", hud._lobby.fan._cards == hud.choice.hand().filter(func(id: String) -> bool: return _main.fight.rules.cards[id].is_unit()))
	await _gates(hud)
	await _arena(hud)
	await _tap(hud._lobby._on)
	_is("the lobby leads to the search", hud._now == hud._seek and hud.choice.foe != null)
	await _tap(hud._seek.back)
	_is("which can be left", hud._now == hud._lobby)
	_is("always on five lands", hud.choice.foe.map == "five")
	_is("the deck is kept", _again(hud).deck == "goblin")
	await _tap(hud._lobby.sides["deck"])
	await _tap(hud._decks._done)
	_is("the lobby leads to the decks and back", hud._now == hud._lobby)
	await _tap(hud._lobby._on)
	_is("the first opponent is a gift", hud.choice.foe.stage == 0 and hud.choice.foe.skill["pause"] > 200)
	await _found(hud)
	_is("he is found, and the match runs with the chosen deck", _main.fight.playing and hud._now == null and "goblin_warrior" in _main.fight.game.hands[0].map(func(h: HandCard) -> String: return h.card))
	hud.pause()
	hud.menu()
	_is("given up", hud._now == hud._lobby and not _main.fight.playing)
	for row: Array in [["army", hud._lobby], ["shop", hud._lobby], ["seek", hud._lobby], ["tongue", hud._lobby]]:
		hud._go(row[0])
		hud._back()
		_is("the phone's back button from " + row[0], hud._now == row[1])
	hud._go("lobby")
	hud._back()
	_is("the back button of the lobby asks before it ends the game", hud._now == hud._lobby and hud._bye.visible)
	hud.choice.take_deck(Choice.CHANCE)
	hud.me.level = 5 # on five lands
	hud._go("seek")
	await _found(hud)
	hud.me.level = 1
	_is("a deck of chance", hud._hand.bonus != "")
	_gold = hud.me.gold
	var g: MatchSim = _main.fight.game
	g.lands[2] = Land.new(2, "wheat", 0)
	_main.fight._lands.arrange(g.lands, true)
	hud._process(0.05)
	_is("no sign lies on a land until it is touched", hud._marks._until <= hud._marks._t)
	_is("a tap on a land", hud._marks.at(hud._marks._spot(2)) == 2)
	hud._hand._down(0, hud._marks._spot(2))
	hud._hand._up(0, hud._marks._spot(2), false)
	_is("then its sign is seen", hud._marks._shown == 2 and hud._marks._until > hud._marks._t)
	hud._process(0.05)
	_is("tells what it does", hud._top._sign.visible and g.hands[0].all(func(h: HandCard) -> bool: return h.ready <= g.tick or h.ready > g.tick - 1))
	await _lying(g)
	var slot: int = g.hands[0].find_custom(func(h: HandCard) -> bool: return _main.fight.rules.cards[h.card].is_unit())
	g.hands[0][slot].card = "vampire"
	g.hands[0][slot].ready = 0
	g.mana[0] = 10
	hud._hand._put(slot, Vector2(330, 487))
	_is("a legend asks first", hud._summon.visible and paused and not g.hands[0][slot].spent)
	await _tap(hud._summon.no)
	_is("not yet", not hud._summon.visible and not paused and not g.hands[0][slot].spent)
	hud._hand._put(slot, Vector2(330, 487))
	await _tap(hud._summon.yes)
	_is("and then it comes, once", not paused and g.hands[0][slot].spent and hud._hand.live)
	hud._enter({"type": "summon", "card": "vampire", "team": 0})
	_is("a legend is shown large", hud._entrance.visible and hud._entrance._grade == Packs.LEGEND)
	await _round(g)
	_main.fight.game.decks[1].hp = 0
	for i in 400:
		_main.fight.run(0.05)
		hud._process(0.05)
		if hud._end._t > 3:
			break
	_is("the match ends", hud._end._buttons.visible)
	await _ads(hud)
	_is("and brings gold", hud.me.met == 1 and hud.me.gold == _gold + (150 + 12) * 2 and hud.me.wins == 1 and Profile.new().gold == hud.me.gold)
	await _tap(hud._end._again)
	_is("another opponent after the match", hud._now == hud._seek and hud.choice.foe.skill["pause"] < 200)
	_is("a victory makes them a little stronger", hud.me.pitch > float(hud.choice.foes.data["start"]) and is_equal_approx(Profile.new().pitch, hud.me.pitch))


## The reward is there anyway; an advertisement seen to its end doubles the gold, once, and one that is left does not
func _ads(hud: Hud) -> void:
	var gold := hud.me.gold
	var gems := hud.me.gems
	_is("twice the gold is offered", hud._end.double.visible and gold == _gold + 150 + 12)
	await _tap(hud._end.double)
	_is("the place of the advertisement", hud._ad.visible and not hud._ad.take.visible)
	hud._ad.run(1)
	await _tap(hud._ad.leave)
	_is("left early: nothing, but it can be seen again", not hud._ad.visible and hud.me.gold == gold and hud._end.double.visible)
	await _tap(hud._end.double)
	hud._ad.run(9)
	await _tap(hud._ad.take)
	_is("seen: the gold doubles and nothing else", hud.me.gold == gold * 2 - _gold and hud.me.gems == gems and Profile.new().gold == hud.me.gold)
	_is("only once", not hud._end.double.visible and not hud._ad.visible)
	hud._end.run()
	await process_frame


## The one large button leads to the arena until its last stage is won, then to the battle; a victory there brings packs and a level
func _arena(hud: Hud) -> void:
	var me := hud.me
	var before := [me.level, me.gold, me.gems, me.opened, me.wins]
	_is("the large button is the arena", hud._lobby._on.word == "아레나" and not Arena.opened(me))
	await _tap(hud._lobby._on)
	_is("and leads to the arena", hud._now == hud._arena)
	await _tap(hud._arena.stages[1])
	_is("the second stage is closed", hud._now == hud._arena)
	await _tap(hud._arena.stages[0])
	_is("the two peoples are shown first", hud._now == hud._seek and hud._seek.ours == "human" and hud.choice.foe.tribe == "goblin")
	await _found(hud)
	_is("it is played by oneself with a borrowed deck, on three lands", hud._now == null and not hud._top._auto.visible and "dragon_human" in _main.fight.game.hands[0].map(func(h: HandCard) -> String: return h.card) and _main.fight.playing and hud.choice.foe.map == "three")
	await _arena_end(hud, 1)
	_is("a loss takes nothing but counts", me.arena == 0 and me.arena_lost == 1 and me.level == before[0] and me.gold == before[1])
	await _tap(hud._end._again)
	await _found(hud)
	_is("again at once", hud._now == null and _main.fight.playing and hud._stage == 0)
	await _arena_end(hud, 0)
	_is("the first victory: a level, gold, dust, a badge", me.arena == 1 and me.level == before[0] + 1 and me.gold == before[1] + 200 and me.gems == before[2] and me.dust > 0 and me.badge == "1")
	_is("the cards are owned at once", me.opened == before[3] + 1 and Profile.new().arena == 1)
	_is("and the packs are the only way on", hud._end._buttons.visible and not hud._end._menu.visible)
	await _tap(hud._end._again)
	_is("a pack to tear", hud._now == hud._pack)
	hud._go("back")
	_is("then the arena", hud._now == hud._arena)
	hud.climb(0, "human")
	await _found(hud)
	await _idle(hud)
	hud._go("lobby")
	me.arena = 5
	me.badge = ""
	me.changed.emit()
	hud._go("lobby")
	_is("now it is the battle", hud._lobby._on.word == "전투")
	var own := [me.own_cards.duplicate(), me.own_lands.duplicate(), me.cards.duplicate(), hud.choice.deck]
	await _tap(hud._lobby._on)
	_is("but first the send-off", hud._now == hud._send and hud._send.state == SendOff.SPEECH)
	for i in 80:
		hud._send.run(0.1)
	await process_frame
	await _tap(hud._send.picks["goblin"])
	_is("its deck with a hero is ours", me.sent == "goblin" and me.count("goblin_boss") == int(own[2].get("goblin_boss", 0)) + 1 and "goblin_boss" in me.own_cards and Profile.new().sent == "goblin")
	_is("the hero comes last", hud._send._hero == "goblin_boss" and not hud._send.march.visible)
	for i in 30:
		hud._send.run(0.1)
	await process_frame
	await _tap(hud._send.march)
	for i in 30:
		if hud._now == hud._send:
			hud._send.run(0.1)
	_is("and out into the world", hud._now == hud._lobby)
	me.own_cards.assign(own[0])
	me.own_lands.assign(own[1])
	me.cards.assign(own[2])
	hud.choice.take_deck(own[3])
	await _tap(hud._lobby._on)
	_is("and leads there", hud._now == hud._seek)
	hud._go("lobby")
	hud._go("account")
	var a: AccountView = hud._menus["account"]
	a._wear("3")
	_is("a badge is worn", me.badge == "3")
	a._wear("3")
	_is("and taken off", me.badge == "")
	me.wins = before[4]
	me.losses = 0
	me.streak = 0
	me.level = before[0]
	me.gold = before[1]
	me.gems = before[2]
	hud._go("lobby")


func _arena_end(hud: Hud, winner: int) -> void:
	_main.fight.game.decks[1 - winner].hp = 0
	for i in 400:
		_main.fight.run(0.05)
		hud._process(0.05)
		if hud._end.visible and hud._end._t > 5:
			break
	await process_frame


## Who comes from the lesson finds one way only, and each stage opens more
func _gates(hud: Hud) -> void:
	var me := hud.me
	var was := me.arena
	Gate.open = false
	me.arena = 0
	me.changed.emit()
	hud._go("lobby")
	for key: String in hud._lobby.sides:
		await _tap(hud._lobby.sides[key])
		_is("closed: " + key, hud._now == hud._lobby and hud._bye.visible)
	hud._bye.hide()
	hud._lobby.asked.emit("swordsman")
	_is("the cards of the lobby only turn", hud._bye.visible and not hud._card.visible)
	await _tap(hud._lobby.nav.tabs[0])
	_is("the shop is closed", hud._now == hud._lobby)
	await _tap(hud._lobby.nav.tabs[1])
	_is("the collection can be looked at, and says when it opens", hud._now == hud._menus["army"] and hud._bye.visible)
	await _tap((hud._menus["army"] as AlbumView).craft)
	_is("but not changed", hud._now == hud._menus["army"])
	hud._go("lobby")
	await _tap(hud._lobby.head.buttons["settings"])
	_is("the settings are open", hud._now == hud._menus["settings"])
	hud._go("lobby")
	await _tap(hud._lobby._on)
	_is("and the arena", hud._now == hud._arena)
	me.arena = 1
	me.changed.emit()
	hud._go("lobby")
	_is("the first victory is told", hud._bye.visible and Words.of("덱 편집") in hud._bye.text and not hud._lobby._way.visible)
	await _tap(hud._lobby.sides["deck"])
	_is("and opens the deck", hud._now == hud._decks)
	me.arena = was
	Gate.open = true
	me.changed.emit()
	hud._go("lobby")


## In the arena nobody has to do anything: what is recommended goes out by itself
func _idle(hud: Hud) -> void:
	var g := _main.fight.game as MatchSim
	var told := [0]
	var count := func() -> void: told[0] += 1
	hud._hand.fated.connect(count)
	var shown := false
	for i in 12000:
		_main.fight.run(0.05)
		hud._process(0.05)
		shown = shown or hud._hand._led >= 0
		if g.winner >= 0:
			break
	hud._hand.fated.disconnect(count)
	_is("who does nothing is led (%d cards) and still wins after %d s" % [told[0], g.tick / 20], shown and told[0] > 5 and g.winner == 0)


## A dragon of the other side flies its round, and the match waits for it
func _round(g: MatchSim) -> void:
	var fight: FightView = _main.fight
	fight._models["dragon_goblin"] = UnitModel.open("dragon_goblin", fight._bodies["dragon_goblin"])
	g._add(1, "dragon_goblin", 4, 330, 163)
	g.events.append({"type": "summon", "x": 330.0, "y": 163.0, "team": 1, "card": "dragon_goblin"})
	fight.run(0.06)
	var began := g.tick
	_is("a dragon goes up", fight.flying())
	var who: Fighter = fight.fighters.filter(func(f: Fighter) -> bool: return f.card == "dragon_goblin")[0]
	var box := AABB(who.position, Vector3.ZERO)
	var some := false
	for i in 400:
		fight.run(0.03)
		if not fight.flying():
			break
		if who.visible:
			box = box.expand(who.position) if some else AABB(who.position, Vector3.ZERO)
			some = true
	_is("and round the table and the sky", some and box.size.x > 3 and box.size.z > 3 and box.size.y > 0.8)
	_is("and the match waited", g.tick <= began + 1 and not fight.flying())
	fight.run(0.06)
	_is("and then it stands in its place", not who.flight and who.visible and Vector2(who.position.x - who.spot.x, who.position.z - who.spot.z).length() < 0.5)


## Lets the reel run until the match begins
func _found(hud: Hud) -> void:
	for i in 200:
		hud._seek.run(0.05)
		if hud._now != hud._seek:
			break
	await process_frame


## Every sign of the lobby and every place of the bar below, there and back
func _walk(hud: Hud) -> void:
	var lobby := hud._lobby
	for row: Array in [["day", "day"], ["event", "event"], ["road", "road"], ["season", "season"]]:
		await _tap(lobby.sides[row[0]])
		_is(row[0], hud._now == hud._menus[row[1]])
		await _tap((hud._now as PlainPage)._back)
		_is("and back", hud._now == lobby)
	await _tap(lobby.nav.tabs[4])
	await _tap((hud._now as MenuView).rows[0])
	_is("watch", hud._now == null)
	await _tap(hud._watch)
	_is("and back", hud._now == lobby)
	for key: String in lobby.head.buttons:
		await _tap(lobby.head.buttons[key])
		var want: String = {"level": "ranks", "plate": "account", "gold": "shop", "gems": "shop", "globe": "tongue", "dust": "army"}.get(key, key)
		_is("above: " + key, hud._now == hud._menus[want])
		await _tap((hud._now as MenuView).nav.tabs[2])
		_is("the bar leads to the lobby", hud._now == lobby)
	_is("the news are read", hud.me.read == Profile.news().size())
	await _tap(lobby.nav.tabs[0])
	for i: int in [1, 3, 4]:
		await _tap((hud._now as MenuView).nav.tabs[i])
		_is("the bar: %d" % i, hud._now == hud._menus[NavBar.PLACES[i][0]])
	await _tap((hud._now as MenuView).nav.tabs[1])
	var album: AlbumView = hud._menus["army"]
	await _tap(album.decks["elf"])
	_is("the collection leads to a deck, which stays as it was", hud._now == hud._decks and hud._decks._shown == "elf" and hud.choice.deck == "own")
	await _tap(hud._decks._back)
	_is("and back", hud._now == album)
	for key: String in album.books:
		await _tap(album.books[key])
		var cells := album._cards.find_children("*", "CardCell", true, false)
		_is("the book of " + key, cells.size() == _main.fight.rules.cards.values().filter(func(c: CardDef) -> bool: return key == AlbumView.ALL or c.tribe == key).size())
	await _tap(album.books["dark"])
	await _tap(album._cards.find_children("*", "CardCell", true, false)[0])
	_is("a card that is not owned can be read", hud._card.visible and not hud._card.raise.visible)
	hud._back()
	for i in 4: # three of them for the second level
		hud.me.gain(["zombie"])
	hud._card.open("zombie")
	await _tap(hud._card.raise)
	_is("a card is raised", Profile.new().level_of("zombie") == 2 and hud.me.count("zombie") == 2 and hud._card.visible)
	var rising := hud._card.rising
	_is("and it is a great moment", rising.visible)
	await _tap_at(get_root().get_visible_rect().get_center())
	await create_timer(1.6).timeout
	await _tap_at(get_root().get_visible_rect().get_center())
	await create_timer(0.2).timeout
	await _tap_at(get_root().get_visible_rect().get_center())
	_is("which three taps end", not rising.visible and hud._card.visible)
	await _tap(hud._card.grind)
	_is("a spare one can be ground, after a question", hud._card.sheet.visible and hud.me.count("zombie") == 2)
	await _tap(hud._card.sheet.no)
	_is("no keeps it", not hud._card.sheet.visible and hud.me.count("zombie") == 2)
	await _tap(hud._card.grind)
	await _tap(hud._card.sheet.yes)
	_is("yes makes dust of it", hud.me.count("zombie") == 1 and hud.me.dust > 0 and not hud._card.grind.visible)
	hud._back()
	_is("no card without dust enough", album.dust.take.disabled)
	hud.me.dust = 250
	hud.me.keep()
	var all: int = hud.me.cards.values().reduce(func(a: int, b: int) -> int: return a + b)
	await _tap(album.dust.take)
	_is("dust brings a card", hud._now == hud._pack and hud.me.dust == 0 and hud.me.cards.values().reduce(func(a: int, b: int) -> int: return a + b) == all + 1)
	hud._back()
	_is("and leads back to the collection", hud._now == album)
	hud._go("book")
	await _tap(hud._book._back)
	_is("the way to win, and back", hud._now == album)
	hud._go("ranks")
	var ranks := hud._now as RanksView
	hud.me.level = 6
	ranks.open()
	var gold_was := hud.me.gold
	await _tap(ranks.takes[2])
	_is("a level brings gold", Profile.new().gold > gold_was and Ranks.taken(hud.me, 2))
	await _tap(ranks.takes[7])
	_is("a higher one is still closed", not Ranks.taken(hud.me, 7))
	await _tap(ranks.takes[5])
	_is("a title is worn at once", Profile.new().title == "squire")
	await _tap(ranks.tiles["title "])
	_is("and can be laid down", Profile.new().title == "")
	await _tap(ranks.takes[6])
	_is("a pack is opened", hud._now == hud._pack)
	hud._back()
	_is("and leads back to the levels", hud._now == ranks)
	await _tap(ranks.takes[3])
	hud.choice.take_deck("own")
	hud._go("deck")
	await _tap(hud._decks.slots[1])
	_is("a second deck of one's own", Profile.new().slot == 1)
	await _tap(hud._decks.slots[0])
	_is("and the first again", Profile.new().slot == 0)
	await _tap(hud._decks.slots[2])
	_is("a closed one leads to the levels", hud._now == ranks)
	hud.me.level = 1
	hud._go("account")
	await _tap((hud._now as AccountView).picks["vampire"])
	_is("another face", Profile.new().face == "vampire")
	var page := hud._now as AccountView
	page.open()
	await _tap(page.pen)
	_is("the pen opens the sheet for the name", page.naming.visible)
	page.naming.line.text = "별하나"
	await _tap(page.naming._on)
	_is("a name of one's own", Profile.new().name == "별하나" and not page.naming.visible)
	hud.me.wins = maxi(1, hud.me.wins)
	var gems := hud.me.gems
	await _tap(page.medals["first_win"])
	_is("a medal is taken", Profile.new().gems == gems + 5)
	hud._go("lobby")
	await _tap(hud._lobby._island)
	_is("the castle in the lobby leads to the castles", hud._now == hud._castles)
	await _tap(hud._castles.tiles["elf"])
	await _tap(hud._castles.take)
	_is("one that is not owned leads to the shop", hud._now == hud._shop)
	hud.me.gold += 5000
	await _tap(hud._shop.buys["castle elf"])
	await _tap(hud._shop.buys["castle elf"])
	_is("where it is bought, twice", Profile.new().castles.get("elf") == 2)
	hud._go("lobby")
	hud._go("deck")
	await _tap(hud._decks._castle)
	await _tap(hud._castles.tiles["elf"])
	await _tap(hud._castles.take)
	await _tap(hud._castles.raise)
	_is("it is chosen and raised", Profile.new().castle == "elf" and Profile.new().castle_level("elf") == 2)
	hud._back()
	_is("back to the decks", hud._now == hud._decks)
	hud._back()
	_is("and to the lobby, where it stands", hud._now == hud._lobby and hud._lobby._hall.castle == "elf")
	hud._go("settings")
	await _tap(hud._menus["settings"].rows[-1])
	_is("the settings lead to the languages", hud._now == hud._menus["tongue"])
	hud._back()
	_is("and back", hud._now == hud._menus["settings"])
	await _tap(hud._menus["settings"].rows[0])
	_is("no trembling", not Profile.new().buzz)
	await _tap(hud._menus["settings"].rows[0])
	hud._now.open()
	for q: Array in [[1, 0.0, 0], [1, 0.8, 8], [2, 0.3, 3], [2, 0.7, 7]]:
		var bar: Control = hud._menus["settings"].rows[q[0]]
		await create_timer(0.3).timeout
		await _tap_at(bar.global_position + Vector2(170 + q[1] * (bar.size.x - 250), 40))
		var kept := Profile.new()
		_is("loudness %s" % [q], [kept.effects, kept.tunes][q[0] - 1] == q[2] and AudioServer.is_bus_mute(AudioServer.get_bus_index(["Effects", "Music"][q[0] - 1])) == (q[2] == 0))
	for i: int in [0, 2, 1]:
		var row: Control = hud._menus["settings"].rows[3]
		await create_timer(0.3).timeout
		await _tap_at(row.global_position + Vector2(160 + (i + 0.5) * (row.size.x - 178) / 3, 40))
		_is("words %s" % ScreenFit.NAMES[i], Profile.new().bigness == i and root.content_scale_size == Vector2i((ScreenFit.LEAST * ScreenFit.SIZES[i]).round()))
	for i: int in [2, 0]:
		var row: Control = hud._menus["settings"].rows[6]
		(hud._now.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).ensure_control_visible(row)
		await create_timer(0.3).timeout
		await _tap_at(row.global_position + Vector2(160 + (i + 0.5) * (row.size.x - 178) / 3, 40))
		_is("speed %d" % i, Profile.new().tempo == i)
	hud._go("lobby")


## Every language by its row, and a match in the last one
func _speak() -> void:
	for i: int in [1, 2, 3, 4, 5, 6, 7, 0, 4]:
		_main.hud._go("tongue")
		await create_timer(0.3).timeout
		await _tap(_main.hud._menus["tongue"].rows[i])
		await create_timer(0.3).timeout
		var hud: Hud = _main.hud
		_is("speaks %s" % Words.TONGUES[i][0], Words.now == Words.TONGUES[i][0] and Profile.new().tongue == Words.now and hud._now == hud._menus["tongue"])
		_is("the cards too", (_main.fight.faces.face("zombie") is WordedFace) == (i > 0) and (Words.of("전투") == "전투") == (i == 0))
	Words.use(Words.HOME)
	Words.begin()
	_is("and still does when it is opened again", Words.now == "zh_TW")
	_main.hud.begin()
	for i in 60:
		_main.fight.run(0.05)
		_main.hud._process(0.05)
	_is("a match runs in it", _main.fight.playing)
	var was := Trial.on
	Trial.on = true
	_main._make_anew()
	Trial.on = was
	var old: Hud = _main.hud
	old.me.gold = 77
	old.me.lessons = 99
	old.me.film = true
	old.me.keep()
	old._go("anew")
	await create_timer(0.3).timeout
	await _tap(old._menus["anew"].rows[0])
	_is("nothing is forgotten by who thinks better of it", old._now == old._menus["settings"] and Profile.new().gold == 77)
	old._go("anew")
	await create_timer(0.3).timeout
	await _tap(old._menus["anew"].rows[1])
	await create_timer(0.5).timeout
	var me := Profile.new()
	_is("start over: all is forgotten and the first lesson begins", me.gold != 77 and me.lessons == 0 and not me.film and _main.hud != old and _main.hud.me.lessons == 0 and _main.hud._coach.at == 0 and _main.fight.playing)


func _again(hud: Hud) -> Choice:
	return Choice.new(_main.fight.rules, hud.me, Packs.new(_main.fight.rules))


## The odds, a pack for gold from the shelf to the collection, and no pack without gold
func _shop(hud: Hud) -> void:
	hud._go("shop")
	var shop := hud._shop
	for key: String in ["any", "elf"]:
		await _tap(shop.signs[key])
		_is("the odds: " + key, shop.odds.visible)
		await _tap(shop.odds._close)
		_is("and away", not shop.odds.visible and hud._now == shop)
	var had := 0
	for n: int in hud.me.cards.values():
		had += n
	await _tap(shop.buys["any 1"])
	_is("a pack is bought", hud._now == hud._pack and hud.me.gold == 300)
	var has := 0
	for n: int in Profile.new().cards.values():
		has += n
	_is("its cards are kept before it is opened", has == had + hud._packs.size)
	await create_timer(0.5).timeout
	_is("the pack waits", hud._pack._t == 0)
	await _tap(hud._pack.tear)
	await create_timer(5).timeout
	for i in 60:
		if hud._pack._t > hud._pack._over + 0.5:
			break
		await _tap_at(Vector2(220, 400))
		await create_timer(0.2).timeout
	_is("all of them lie there", hud._pack._t > hud._pack._over)
	var felt := hud._pack._buzz.felt
	_is("it trembled for every card", felt.slice(0, 4) == ["tap", "gather", "tear", "burst"] and felt.size() >= 4 + hud._packs.size)
	var heard := Sound._one.heard
	_is("and every card was heard", heard.has("coin") and heard.has("pack_gather") and heard.has("pack_burst") and heard.filter(func(s: String) -> bool: return s in ["pack_common", "pack_rare", "pack_epic", "pack_legend"]).size() >= hud._packs.size - 1)
	await _tap(hud._pack.take)
	_is("back in the shop", hud._now == shop)
	hud.me.gold += 300
	await _tap(shop.buys["any 1"])
	_is("no way past before it is torn", not hud._pack.skip.visible and hud._pack.ways.visible)
	await _tap(hud._pack.tear)
	await _tap(hud._pack.skip)
	for i in 50:
		if hud._pack._t >= hud._pack._over:
			break
		await create_timer(0.1).timeout
	_is("one tap brings all cards at once", hud._pack._t >= hud._pack._over and hud._pack._cards.all(func(c: Dictionary) -> bool: return c["face"] != null) and hud._pack.take.visible and not hud._pack.skip.visible)
	await _tap(hud._pack.ways.back)
	_is("and the way back leads to the shop", hud._now == shop)
	hud._go("army")
	hud._go("ranks")
	await _tap((hud._now as PlainPage).ways.back)
	_is("back is the page before", hud._now == hud._menus["army"])
	hud._go("ranks")
	await _tap((hud._now as PlainPage).ways.lobby)
	_is("and the house is the lobby", hud._now == hud._lobby)
	hud._go("army")
	hud._card.open("zombie")
	await _tap(hud._card.ways.back)
	_is("a card is closed", not hud._card.visible and hud._now == hud._menus["army"])
	hud._card.open("zombie")
	await _tap(hud._card.ways.lobby)
	_is("or left for the lobby", not hud._card.visible and hud._now == hud._lobby)
	hud._go("shop")
	await _tap(shop.buys["any 10"])
	_is("ten packs are too dear", hud._now == shop and hud.me.gold == 300)
	await _tap(shop.buys["human 1"])
	_is("and gems are too few", hud._now == shop and hud.me.gems == 20)
	hud._go("lobby")


## A new account: the ready decks are locked, the own deck takes another card
func _own_deck(hud: Hud) -> void:
	var rules: Rules = _main.fight.rules
	if not hud.me.count("vampire"):
		hud.me.gain(["vampire"])
	hud._go("deck")
	await _tap(hud._decks._picks[1])
	_is("a locked deck can be looked at, not taken", hud.choice.deck == Choice.OWN and hud._decks._done.disabled)
	await _tap(hud._decks._picks[0])
	await _tap(hud._decks.craft)
	var craft := hud._craft
	_is("the own deck is made on a page of its own", hud._now == craft and craft.whole())
	await _tap(craft.peoples["dark"])
	var out: String = craft.table[0]
	var into: String = craft._on_shelf[0]
	await _drag(craft._cells[into].get_global_rect().get_center(), craft.seat_at(0).get_center())
	_is("a card drawn up takes a place", hud.me.own_cards[0] == into and Profile.new().own_cards[0] == into and out not in hud.me.own_cards)
	await _drag(craft.seat_at(1).get_center(), craft._shelf.get_global_rect().get_center())
	_is("one drawn down leaves it, and what was kept stays", craft.table[1] == "" and not craft.done.visible and "" not in Profile.new().own_cards)
	await _tap(craft.peoples[""])
	into = craft._on_shelf[0]
	await _drag(craft._cells[into].get_global_rect().get_center(), craft._strip.get_global_rect().get_center())
	_is("a free place is taken first", craft.table[1] == into and craft.whole() and into in Profile.new().own_cards)
	var kept := craft.table.duplicate()
	await _drag(craft._shelf.get_global_rect().get_center(), craft._shelf.get_global_rect().get_center() + Vector2(-60, 5))
	_is("sideways moves only the shelf", craft.table == kept and craft._state == CraftView.REST)
	await _tap_at(craft.seat_at(2).get_center())
	await _tap(craft.tell)
	_is("a touched card tells about itself", hud._card.visible)
	hud._back()
	await _tap(craft.take_out)
	_is("and is taken out with a button", craft.table[2] == "" and craft.fill.visible)
	await _tap(craft.tabs["land"])
	await _tap_at(craft.seat_at(2).get_center())
	_is("a free place shows what belongs there", craft._kind == "unit")
	into = craft._on_shelf[0]
	await _tap_at(craft._cells[into].get_global_rect().get_center())
	await _tap(craft.put_in)
	_is("a touched card is put in with a button", craft.table[2] == into and craft.whole())
	into = craft._on_shelf[0]
	await _tap_at(craft._cells[into].get_global_rect().get_center())
	_is("with all places taken only the swap is left", not craft.put_in.visible)
	await _tap_at(craft.seat_at(3).get_center())
	_is("and a touch above swaps", craft.table[3] == into and into in hud.me.own_cards)
	for seat in [4, 11, 15]:
		craft.take(seat)
	await _tap(craft.fill)
	_is("the rest comes by itself", craft.whole() and "" not in Profile.new().own_cards)
	var had: Dictionary = hud.me.cards.duplicate()
	for id: String in craft._free("aura") + [craft.table[11]]:
		hud.me.cards.erase(id)
	craft.take(11)
	await _tap(craft.fill)
	_is("without an enchantment to spare a unit takes its place", craft.whole() and not rules.cards[craft.table[11]].aura)
	hud.me.cards = had
	await _tap(craft.done)
	_is("and back with this deck", hud._now == hud._decks and hud.choice.deck == Choice.OWN)
	await _tap(hud._decks._done)


## The wheel of cards: drag, tap beside, tap in the middle, another kind
func _turn_cards(hud: Hud) -> void:
	var fan := hud._lobby.fan
	await create_timer(2).timeout
	var turns := [0]
	fan.turned.connect(func() -> void: turns[0] += 1)
	var y := fan.global_position.y + FanView.WHEEL
	await _press(Vector2(300, y), true)
	for i in 12:
		await _move(Vector2(300 - i * 11, y))
	await create_timer(0.15).timeout
	await _press(Vector2(180, y), false)
	await create_timer(1.2).timeout
	_is("a drag turns it by one", fan.middle() == 1 and turns[0] == 1)
	await _tap_at(Vector2(400, y))
	await create_timer(1.2).timeout
	_is("a tap brings the card beside", fan.middle() == 2 and hud._now == hud._lobby)
	await _tap_at(Vector2(220, y))
	_is("a tap opens the middle one", hud._card.visible and hud._card._card.id == fan._cards[2])
	await _tap_at(Vector2(220, 900))
	for i: int in [1, 2, 3]:
		await _tap(hud._lobby.chips[i])
		await create_timer(2.2).timeout
		_is("kind %d" % i, fan._cards.size() == [11, 1, 2, 2][i] and fan._phase == FanView.Phase.REST)
	await _tap(hud._lobby.chips[1])
	await _tap(hud._lobby.chips[0])
	await create_timer(2.5).timeout
	_is("two kinds in a hurry", fan._cards.size() == 11)


func _press(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	root.push_input(e)
	await process_frame


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	root.push_input(e)
	await process_frame


func _is(what: String, right: bool) -> void:
	print("ok   " if right else "FAIL ", what)
	if not right:
		_failed += 1


## The match on its side, while the screen stands upright: everything is where the finger finds it
func _lying(g: MatchSim) -> void:
	var hud: Hud = _main.hud
	await _tap(hud._top._lie)
	_is("the match lies down", hud.me.wide and Profile.new().wide and hud._board.turned and hud._board.size.x > hud._board.size.y and get_root().disable_3d)
	await _tap(hud._top._auto)
	_is("its buttons hear the finger", _main.fight.auto)
	await _tap(hud._top._auto)
	_is("twice", not _main.fight.auto)
	await _tap(hud._top._pause)
	_is("the pause too", hud._pause.visible and paused)
	await _tap(hud._pause.find_children("*", "Button", true, false)[0])
	_is("and on it goes", not hud._pause.visible and not paused)
	var tip := hud._top.tip
	_is("a button that was pressed needs no words", int(hud.me.tips["turn"]) == Tip.PRESSED and int(Profile.new().tips["auto"]) == Tip.PRESSED)
	for k in 100:
		tip.run(0.1, hud._top.size, false)
		if tip.now:
			break
	_is("another one is explained", tip.now == "eye" and tip.visible)
	await _tap(hud._top._eye)
	_is("until it is pressed", not tip.now and not tip.visible and _main.fight.camera.fight)
	await _tap(hud._top._eye)
	var i: int = g.hands[0].find_custom(func(h: HandCard) -> bool: return _main.fight.rules.cards[h.card].is_unit())
	g.hands[0][i].card = "pikeman"
	g.hands[0][i].ready = 0
	g.mana[0] = 10
	hud._hand.turn_to("pikeman")
	for k in 20:
		hud._hand.run(0.05)
	var board := hud._board.get_global_transform_with_canvas()
	var from := hud._hand.spot_of("pikeman")
	await _flick(board * from, board * Vector2(from.x - 60, hud._board.size.y * 0.4))
	_is("a card is drawn up along the phone", g.hands[0][i].ready > g.tick)
	await _tap(hud._top._lie)
	_is("and it stands up again", not hud.me.wide and not hud._board.turned and hud._board.size.y > hud._board.size.x and not get_root().disable_3d)


## The same as a phone says it: the hand hears touches only
func _flick(from: Vector2, to: Vector2) -> void:
	for k in 8:
		var e: InputEvent
		if k == 0 or k == 7:
			e = InputEventScreenTouch.new()
			e.pressed = k == 0
		else:
			e = InputEventScreenDrag.new()
		e.position = root.get_final_transform() * from.lerp(to, minf(k / 6.0, 1))
		root.push_input(e)
		await process_frame


func _tap(c: Control) -> void:
	var above: Node = c.get_parent()
	while above and not above is ScrollContainer:
		above = above.get_parent()
	if above: # far down on its page
		(above as ScrollContainer).ensure_control_visible(c)
		await create_timer(0.1).timeout
	await create_timer(0.3).timeout # laid out by now
	await _tap_at(c.get_global_transform_with_canvas() * (c.size / 2)) # also where it is turned


## With the finger from here to there
func _drag(from: Vector2, to: Vector2) -> void:
	await create_timer(0.3).timeout
	await _press(from, true)
	for i in 6:
		await _move(from.lerp(to, (i + 1) / 6.0))
	await _press(to, false)
	await process_frame


func _tap_at(at: Vector2) -> void:
	await create_timer(0.1).timeout
	await _press(at, true)
	await _press(at, false)
	await process_frame
