extends SceneTree
## Walks through the pages with real taps, plays a match to its end and comes back:
##   xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 -s tests/taps.gd

var _main: Node
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var kept := {}
	for file: String in [Choice.FILE, Profile.FILE]:
		if FileAccess.file_exists(file):
			kept[file] = FileAccess.get_file_as_string(file)
			DirAccess.remove_absolute(file)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	while not _main.hud:
		await process_frame
	_main.set_process(false)
	var hud: Hud = _main.hud
	hud.choice.take_table(0)
	hud.choice.take_deck("own")
	_is("starts with the title", hud._now == hud._title)
	await _tap(hud._title._on)
	_is("title leads to the lobby", hud._now == hud._lobby)
	await _walk(hud)
	await _turn_cards(hud)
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
	await _tap(hud._lobby._on)
	_is("the lobby leads to the opponents", hud._now == hud._versus)
	await _tap(hud._versus._right)
	await _tap(hud._versus._right)
	_is("two to the right", hud.choice.table == 2)
	await _tap(hud._versus._right)
	await _tap(hud._versus._left)
	_is("round and back", hud.choice.table == 2)
	_is("kept", Choice.new(_main.fight.rules).table == 2 and Choice.new(_main.fight.rules).deck == "goblin")
	await _tap(hud._versus._deck)
	await _tap(hud._decks._done)
	_is("the decks lead back to the opponents", hud._now == hud._versus)
	await _tap(hud._versus._on)
	_is("the match runs with the chosen deck", _main.fight.playing and hud._now == null and "goblin_warrior" in _main.fight.game.hands[0].map(func(h: HandCard) -> String: return h.card))
	hud.pause()
	hud.menu()
	_is("given up", hud._now == hud._lobby and not _main.fight.playing)
	for row: Array in [["units", hud._lobby], ["shop", hud._lobby], ["versus", hud._lobby], ["lobby", hud._title]]:
		hud._go(row[0])
		hud._back()
		_is("the phone's back button from " + row[0], hud._now == row[1])
	hud.choice.take_deck(Choice.CHANCE)
	hud._go("lobby")
	await _tap(hud._lobby._on)
	await _tap(hud._versus._on)
	_is("a deck of chance", hud._hand.bonus != "")
	_main.fight.game.decks[1].hp = 0
	for i in 400:
		_main.fight.run(0.05)
		hud._process(0.05)
		if hud._end._t > 3:
			break
	_is("the match ends", hud._end._buttons.visible)
	_is("and brings gold", hud.me.gold == 600 + 150 + 36 and hud.me.wins == 1 and Profile.new().gold == hud.me.gold)
	await _tap(hud._end._buttons.get_child(1))
	_is("another opponent after the match", hud._now == hud._versus)
	for file: String in [Choice.FILE, Profile.FILE]:
		if kept.has(file):
			FileAccess.open(file, FileAccess.WRITE).store_string(kept[file])
		else:
			DirAccess.remove_absolute(file)
	print("%d failed" % _failed)
	quit(1 if _failed else 0)


## Every sign of the lobby and every place of the bar below, there and back
func _walk(hud: Hud) -> void:
	var lobby := hud._lobby
	for row: Array in [["day", "day"], ["event", "event"], ["road", "road"], ["season", "season"]]:
		await _tap(lobby.sides[row[0]])
		_is(row[0], hud._now == hud._menus[row[1]])
		await _tap_at(Vector2(46, 62))
		_is("and back", hud._now == lobby)
	await _tap(lobby.sides["watch"])
	_is("watch", hud._now == null)
	await _tap(hud._watch)
	_is("and back", hud._now == lobby)
	for key: String in lobby.head.buttons:
		await _tap(lobby.head.buttons[key])
		var want: String = {"level": "account", "plate": "account", "gold": "shop", "gems": "shop"}.get(key, key)
		_is("above: " + key, hud._now == hud._menus[want])
		await _tap((hud._now as MenuView).nav.tabs[2])
		_is("the bar leads to the lobby", hud._now == lobby)
	_is("the news are read", hud.me.read == Profile.news().size())
	await _tap(lobby.nav.tabs[0])
	for i: int in [1, 3, 4]:
		await _tap((hud._now as MenuView).nav.tabs[i])
		_is("the bar: %d" % i, hud._now == hud._menus[NavBar.PLACES[i][0]])
	await _tap((hud._now as MenuView).nav.tabs[1])
	for i in 3:
		await _tap(hud._menus["army"].rows[i])
		_is("collection %d" % i, hud._now == [hud._decks, hud._people, hud._book][i])
		await _tap_at(Vector2(46, 62))
		_is("and back", hud._now == hud._menus["army"])
	hud._go("account")
	await _tap((hud._now as AccountView).picks["vampire"])
	_is("another face", Profile.new().face == "vampire")
	hud._go("settings")
	await _tap(hud._menus["settings"].rows[0])
	_is("no trembling", not Profile.new().buzz)
	await _tap(hud._menus["settings"].rows[0])
	hud._go("lobby")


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
		_is("kind %d" % i, fan._cards.size() == [7, 1, 3, 5][i] and fan._phase == FanView.Phase.REST)
	await _tap(hud._lobby.chips[1])
	await _tap(hud._lobby.chips[0])
	await create_timer(2.5).timeout
	_is("two kinds in a hurry", fan._cards.size() == 7)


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


func _tap(c: Control) -> void:
	await create_timer(0.3).timeout # laid out by now
	await _tap_at(c.get_global_rect().get_center())


func _tap_at(at: Vector2) -> void:
	await create_timer(0.1).timeout
	await _press(at, true)
	await _press(at, false)
	await process_frame
