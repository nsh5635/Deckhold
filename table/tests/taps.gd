extends SceneTree
## Walks through the pages with real taps, plays a match to its end and comes back:
##   xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 -s tests/taps.gd

var _main: Node
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var kept := FileAccess.get_file_as_string(Choice.FILE) if FileAccess.file_exists(Choice.FILE) else ""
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
	for i in 4:
		await _tap(hud._lobby._sides[i])
		_is("lobby button %d" % i, hud._now == [hud._decks, hud._people, null, hud._book][i])
		if i == 2:
			await _tap(hud._watch)
		else:
			await _tap_at(Vector2(46, 62))
		_is("and back", hud._now == hud._lobby)
	await _tap(hud._lobby._fan)
	_is("the fan leads to the decks", hud._now == hud._decks)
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
	for row: Array in [["units", hud._lobby], ["versus", hud._lobby], ["lobby", hud._title]]:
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
	await _tap(hud._end._buttons.get_child(1))
	_is("another opponent after the match", hud._now == hud._versus)
	if kept:
		FileAccess.open(Choice.FILE, FileAccess.WRITE).store_string(kept)
	else:
		DirAccess.remove_absolute(Choice.FILE)
	print("%d failed" % _failed)
	quit(1 if _failed else 0)


func _is(what: String, right: bool) -> void:
	print("ok   " if right else "FAIL ", what)
	if not right:
		_failed += 1


func _tap(c: Control) -> void:
	await create_timer(0.3).timeout # laid out by now
	await _tap_at(c.get_global_rect().get_center())


func _tap_at(at: Vector2) -> void:
	await create_timer(0.1).timeout
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		root.push_input(e)
		await process_frame
	await process_frame
