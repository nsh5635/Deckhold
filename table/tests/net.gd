extends SceneTree
## python3 table/tests/fake_cloud.py 8765 & godot --headless --path table -s tests/net.gd -- 8765
## Signing in and the record that follows the person, against a net that is only played (fake_cloud.py).

var _failed := 0
var _passed := 0
var _port: String
var _place: Dictionary
var _files: Array[String] = []


func _initialize() -> void:
	_port = OS.get_cmdline_user_args()[0]
	var at := "http://127.0.0.1:" + _port
	_place = {"project": "documents", "key": "k", "desktop_id": "me.apps", "trade": at + "/trade",
		"urls": {"identity": at + "/%s?key=%s", "token": at + "/token?key=%s", "save": at + "/%s/%s/%s"}}
	_run.call_deferred()


func _ok(good: bool, what: String) -> void:
	if good:
		_passed += 1
	else:
		_failed += 1
		print("FAILED: " + what)


## A phone of its own: its record and its account
func _phone(n: String, record: Dictionary) -> SignIn:
	var file := "user://net_%s_%d.json" % [n, OS.get_process_id()]
	var kept := "user://net_%s_%d_who.json" % [n, OS.get_process_id()]
	_files.append_array([file, kept])
	if record:
		Keeper.write(file, record)
	var s := SignIn.new(file, kept, _place)
	root.add_child(s)
	return s


func _enter(s: SignIn, name: String) -> void:
	_ok(await s.cloud.enter("google", "google-" + name) == "", "signed in as " + name)
	await s.sync(true)


func _mode(what: String) -> void:
	var http := HTTPRequest.new()
	root.add_child(http)
	http.request("http://127.0.0.1:%s/mode/%s" % [_port, what])
	await http.request_completed
	http.queue_free()


func _gold(s: SignIn) -> int:
	return int(s._record().get("gold", -1))


## Presses a button of the sheet, counted from 0
func _press(s: SignIn, n: int) -> void:
	var all := s._sheet.column.get_children().filter(func(c: Node) -> bool: return c is Button)
	(all[n] as Button).pressed.emit()
	for i in 30:
		await process_frame
		if not s._at_work:
			await create_timer(0.05).timeout
	while s._at_work:
		await process_frame


func _run() -> void:
	_check_rules()
	var played := {"name": "가나", "gold": 1234, "level": 3, "met": 5, "cards": {"bat": 2}, "tongue": "ko", "bigness": 2}
	var a := _phone("a", played)
	_ok(SignIn.state() == "out" and SignIn.state("apple") == "off", "nobody is in")
	await _enter(a, "anna")
	_ok(SignIn.state() == "in" and a.cloud.who["mail"] == "anna@example.com" and a.cloud.who.has("time"), "the first save is in the net")

	# another phone, nothing played on it
	var b := _phone("b", {"name": "용사1", "gold": 500, "level": 1, "tongue": "ja", "bigness": 0})
	var news := [0]
	b.renewed.connect(func() -> void: news[0] += 1)
	b.calm = func() -> bool: return false
	await _enter(b, "anna")
	_ok(_gold(b) == 500 and b._due > 0, "not in the middle of a match")
	b.calm = func() -> bool: return true
	await b.sync()
	_ok(_gold(b) == 1234 and b._record()["cards"] == {"bat": 2.0} and news[0] == 1, "a new phone takes the record")
	_ok(b._record()["tongue"] == "ja" and b._record()["bigness"] == 0, "and keeps its own settings")
	_ok((Keeper.read(SignIn.BEFORE) as Dictionary)["gold"] == 500, "the replaced one is still there")

	# played on b, then a is opened again
	var r := b._record()
	r["gold"] = 2000
	Keeper.write(b._file, r)
	b.touch()
	_ok(b._due == SignIn.PAUSE, "a change is saved a little later")
	await b.sync()
	await a.sync()
	_ok(_gold(a) == 2000, "the other phone follows")

	# played on both
	for q: Array in [[a, 3000], [b, 4000]]:
		r = q[0]._record()
		r["gold"] = q[1]
		Keeper.write(q[0]._file, r)
	await a.sync()
	b._close()
	await b.sync()
	_ok(_gold(b) == 4000 and b.is_open(), "two records: the person is asked, nothing is written over")
	b._close()
	await b.sync()
	_ok(not b.is_open(), "and is asked only once")
	await b.sync(true)
	await _press(b, 0)
	await a.sync()
	_ok(_gold(a) == 4000, "ours was chosen")
	r = a._record()
	r["gold"] = 1
	Keeper.write(a._file, r)
	await a.sync()
	r = b._record()
	r["gold"] = 2
	Keeper.write(b._file, r)
	await b.sync(true)
	await _press(b, 1)
	_ok(_gold(b) == 1, "theirs was chosen")

	# two phones at the same moment
	var x: Dictionary = (await a.cloud.fetch())["save"]
	_ok(await a.cloud.bring('{"gold":7}', x["time"]) == "", "the first one may")
	_ok(await b.cloud.bring('{"gold":8}', x["time"]) == "changed", "the second one may not")
	_ok(await b.cloud.bring('{"gold":8}', "") == "changed", "nor as if there were none")

	# a test version with everything free has a room of its own
	a.cloud.room = "saves_test"
	_ok((await a.cloud.fetch())["save"] == {}, "a room of its own")
	await a.sync()
	a.cloud.room = "saves"
	_ok((await a.cloud.fetch())["save"]["save"] == '{"gold":7}', "the real record is untouched")

	# no net, and a locked account
	a.cloud._pass = ""
	await _mode("down")
	await a.sync()
	_ok(a._due > 30 and a.cloud.who, "no net: later once more")
	_ok(await a.cloud.erase() == "net" and a.cloud.who, "nothing is erased without the net")
	await _mode("locked")
	await a.sync()
	_ok(not a.cloud.who and _gold(a) == 1, "a locked account is out, its phone keeps the record")
	await _mode("")

	# another start of the game, then away for good
	var again := SignIn.new(b._file, b.cloud._file, _place)
	root.add_child(again)
	_ok(again.cloud.who["id"] == "anna" and again._due > 0, "still in after a new start")
	await again.erase()
	_ok(not again.cloud.who and not FileAccess.file_exists(b.cloud._file) and _gold(b) == 1, "erased, and the phone keeps the record")
	var c := _phone("c", {"gold": 5, "met": 1})
	await _enter(c, "anna")
	_ok((await c.cloud.fetch())["save"]["save"] == Cloud.pack(c._record()), "nothing was left in the net")

	_check_tally()
	await _check_door()
	for f in _files + [SignIn.BEFORE]:
		Keeper.drop(f)
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_rules() -> void:
	_ok(Cloud.later("0.10.0", "0.9.9") and not Cloud.later("0.6.0", "0.6.0") and not Cloud.later("0.5.9", "0.6") and Cloud.later("1", "0.9"), "versions")
	_ok(Cloud.sum('{"b":2,"a":1}') == Cloud.sum('{"a":1.0,"b":2.0}'), "the same record")
	var c := Cloud.new("user://nobody.json", _place)
	var new_one := {"save": "{}", "time": "t", "version": "99.0.0"}
	_ok(c.weigh('{"a":1}', true, new_one) == Cloud.OLD, "a record of a newer game is not touched")
	_ok(SignIn.new("user://x.json", "user://y.json", {}).cloud.ready_to_use() == false, "no place in the net")
	c.free()


## What Google Analytics would be told
func _check_tally() -> void:
	var told: Array[Array] = []
	Tally.heard = func(e: String, f: Dictionary) -> void: told.append([e, f])
	var rules := Rules.open()
	var g := MatchSim.new(rules, rules.tables[0], 5, [rules.ready["own"]["cards"], rules.tables[0]["ai"]["deck"]])
	g.winner = 1
	g.why = "time"
	g.tick = 90 * Rules.TPS
	Tally.match_end(g, 2, Choice.OWN, 5)
	Tally.heard = Callable()
	var f: Dictionary = told[0][1] if told else {}
	_ok(f.get("result") == "loss" and f.get("seconds") == 90 and f.get("stage") == 2 and f.get("trial", 0) == int(Trial.on), "a match is told: %s" % [told])
	_ok(f.values().all(func(v: Variant) -> bool: return v is int or v is String), "numbers and words only")


## The way through the browser of a computer
func _check_door() -> void:
	var d := GoogleDoor.new(_place)
	root.add_child(d)
	var ask := func(path: String) -> String:
		var p := StreamPeerTCP.new()
		p.connect_to_host("127.0.0.1", d._door.get_local_port())
		while p.get_status() == StreamPeerTCP.STATUS_CONNECTING:
			p.poll()
			await process_frame
		p.put_data(("GET %s HTTP/1.1\r\nHost: x\r\n\r\n" % path).to_ascii_buffer())
		var said := ""
		for i in 60:
			await process_frame
			p.poll()
			if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				break
			if p.get_available_bytes():
				said += (p.get_data(p.get_available_bytes())[1] as PackedByteArray).get_string_from_utf8()
				break
		return said
	d._knock()
	var url := d.address()
	_ok("code_challenge_method=S256" in url and "client_id=me.apps" in url and d._state in url and d._proof not in url and d._state.length() == 43, "what the browser is told")
	_ok("404" in await ask.call("/favicon.ico") and "404" in await ask.call("/?code=x&state=wrong") and d._door != null, "a stranger is not heard")
	var got := []
	d._back.connect(func(t: String, e: String) -> void: got.append([t, e]))
	_ok("200" in await ask.call("/?state=%s&code=code%%2F1" % d._state) and d._door == null, "Google is, and the door is shut")
	for i in 100:
		if not got:
			await process_frame
	_ok(got == [["google-anna", ""]], "the token")
	d._knock()
	await ask.call("/?state=%s&error=access_denied" % d._state)
	_ok(got[-1] == ["", "stopped"], "the person said no")
	d._knock()
	d._left = 0
	await process_frame
	await process_frame
	_ok(got[-1] == ["", "stopped"] and d._door == null, "nobody came")
	d.free()
