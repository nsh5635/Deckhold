class_name Hud
extends CanvasLayer
## Everything a person reads and touches: the hand, the top bar and the three sheets.

const LEVELS: Array[String] = ["쉬움", "보통", "어려움"]
const FACES := {"own": "bone_ogre", "human": "mace_knight", "elf": "elf_archer", "goblin": "goblin_warrior", "dark": "vampire"} ## who stands for a deck
const MY_LANDS: Array[String] = ["land_forest", "land_wheat", "land_swamp"]

var _fight: FightView
var _hand: HandView
var _top: TopBar
var _start := Sheet.new()
var _pause := Sheet.new()
var _end := Sheet.new()
var _watch: Button
var _picked := "own"
var _table: int
var _deck_buttons: Dictionary[String, DeckButton] = {}
var _deck_words := Style.words("")
var _speed: Button
var _result := Style.label("", 28)
var _detail := Style.words("")


func _init(fight: FightView) -> void:
	_fight = fight


func _ready() -> void:
	_hand = HandView.new(_fight)
	_top = TopBar.new(_fight)
	_watch = Style.button("직접 하기", menu)
	_watch.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	for c: Control in [_hand, _top, _watch, _start, _pause, _end]:
		add_child(c)
	_fill_start()
	_fill_pause()
	_fill_end()
	_top.stop_pressed.connect(pause)
	_top.eye_pressed.connect(_change_eye)
	_top.auto_pressed.connect(func() -> void:
		_fight.auto = not _fight.auto
		_top.set_auto(_fight.auto)
		_top.say(0, "자동 전투 켬" if _fight.auto else "자동 전투 끔", "컴퓨터가 우리 카드를 내 줍니다. 직접 내셔도 됩니다" if _fight.auto else "이제 직접 카드를 내세요"))
	_fight.told.connect(_top.tell)
	_fight.told.connect(func(e: Dictionary) -> void:
		if e["type"] == "draw" and e["team"] == 0:
			_hand.drawn(e["slot"]))
	_fight.finished.connect(_finish)
	get_viewport().size_changed.connect(refit)
	menu()


func _process(dt: float) -> void:
	if _fight.playing:
		_hand.run(dt)
		_top.run(dt)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		pause()


## Tells the camera which part of the screen is free for the table
func refit() -> void:
	var size := get_viewport().get_visible_rect().size
	var rig := _fight.camera
	rig.screen = size
	rig.room = Vector2(58, size.y - HandView.HIGH - 6) if _fight.playing else Vector2(66, size.y - 20)
	rig.refit()
	_hand.queue_redraw()


func _show(sheet: Sheet) -> void:
	for s: Sheet in [_start, _pause, _end]:
		s.visible = s == sheet
	_hand.visible = _fight.playing
	_top.visible = _fight.playing
	_watch.visible = not _fight.playing and not sheet
	_hand.live = _fight.playing and not sheet


# ---- before the match

func _fill_start() -> void:
	_start.put(Style.label("덱홀드 카드 탁자", 28))
	_start.put(Style.words("카드를 땅으로 끌어다 놓으면 싸웁니다. 땅을 깔아 길을 잇고, 상대 덱을 무너뜨리면 이깁니다."))
	_start.put(Style.words("탁자를 끌면 보는 각도가 바뀌고, 휠이나 두 손가락으로 가까이 봅니다. 멈춘 각도를 기억합니다."))
	_start.put(Style.label("내 덱", 17))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_start.put(row)
	for id: String in _fight.rules.ready:
		var b := DeckButton.new(_fight.rules.ready[id]["name"], FACES[id], _choose.bind(id))
		row.add_child(b)
		_deck_buttons[id] = b
	_start.put(_deck_words)
	_start.put(Style.label("상대를 고르면 바로 시작", 17))
	for i in _fight.rules.tables.size():
		var t: Dictionary = _fight.rules.tables[i]
		var b := Style.button(t["name"], begin.bind(i), 15, 48, Style.JADE)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var l := Style.label("%s, 상대는 %s" % [LEVELS[i], _fight.rules.tribes[t["ai"]["foe"]]], 14, Style.INK, Style.TEXT)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
		_start.put(b)
	_start.put(Style.button("컴퓨터끼리 싸우는 것 보기", watch))
	_choose(_picked)


func _choose(id: String) -> void:
	_picked = id
	for k in _deck_buttons:
		_deck_buttons[k].chosen = k == id
	var rules := _fight.rules
	var deck: Dictionary = rules.ready[id]
	var first: String = deck.get("text", "")
	if not first:
		var b: Dictionary = rules.bonds[id]
		first = "%s이 모이면 %s: %s %s%d%%, %s%d%%" % [rules.tribes[id], b["name"], b["text"], "-" if id == "human" else "+", roundi(b["gain"][0] * 100),
			"-" if id == "human" else "+", roundi(b["gain"][1] * 100)]
	var names := (deck["cards"] as Array).map(func(c: String) -> String: return rules.cards[c].name)
	_deck_words.text = "%s\n%s. 땅은 소나무 숲, 밀밭, 보랏빛 늪." % [first, ", ".join(names)]


func begin(table: int) -> void:
	_table = table
	get_tree().paused = false
	var rules := _fight.rules
	_fight.start(rules.tables[table], rules.with_lands(rules.ready[_picked]["cards"], MY_LANDS), _picked if rules.tribes.has(_picked) else "")
	_fight.camera.fight = false
	_top.set_eye(false)
	_top.fresh()
	_hand.deal()
	_show(null)
	refit()


func watch() -> void:
	_show(null)
	refit()


func menu() -> void:
	get_tree().paused = false
	if _fight.playing or not _fight.game:
		_fight.demo()
	_fight.camera.fight = false
	_show(_start)
	refit()


# ---- during the match

func _change_eye() -> void:
	var on := not _fight.camera.fight
	if on:
		_fight.camera.look_at_fight()
	else:
		_fight.camera.look_at_table()
	_top.set_eye(on)


func pause() -> void:
	if not _hand or not _hand.live:
		return
	_hand.drop()
	get_tree().paused = true
	_show(_pause)


func _resume() -> void:
	get_tree().paused = false
	_show(null)


func _fill_pause() -> void:
	_pause.put(Style.label("멈췄습니다", 28))
	_pause.put(Style.button("이어서 하기", _resume, 15, 48, Style.JADE))
	_pause.put(Style.button("카메라 처음 각도로", func() -> void:
		_fight.camera.home()
		_top.set_eye(false)
		_resume()))
	_speed = Style.button("속도: 보통", func() -> void:
		_fight.pace = 3 - _fight.pace
		_speed.text = "속도: 보통" if _fight.pace == 1 else "속도: 2배")
	_pause.put(_speed)
	_pause.put(Style.button("그만두고 처음으로", menu))


# ---- after the match

func _fill_end() -> void:
	_end.put(_result)
	_end.put(_detail)
	_end.put(Style.button("다시 하기", func() -> void: begin(_table), 15, 48, Style.JADE))
	_end.put(Style.button("덱과 상대 바꾸기", menu))


func _finish() -> void:
	_hand.drop()
	var g := _fight.game
	_result.text = ["이겼습니다", "졌습니다", "비겼습니다"][g.winner]
	var how := {"deck": "덱을 무너뜨려 끝났습니다.", "time": "3분이 지나 덱 체력으로 정했습니다.", "lands": "3분이 지나 차지한 땅 수로 정했습니다."}
	_detail.text = "%s 걸린 시간 %s, 남은 덱 체력 %d 대 %d." % [how[g.why], TopBar.clock(g.tick), TopBar.points(g.decks[0]), TopBar.points(g.decks[1])]
	_show(_end)
