class_name Hud
extends CanvasLayer
## Everything a person reads and touches: the hand, the top bar, the sheets and the last scene.

const LEVELS: Array[String] = ["쉬움", "보통", "어려움"]

var _fight: FightView
var _hand: HandView
var _top: TopBar
var _start := Sheet.new()
var _pause := Sheet.new()
var _end: FinaleView
var _guide: GuideHand
var _watch: Button
var deck := "own" ## a key of rules.ready; the lobby will choose it
var _table: int
var _chance := false ## plays with a deck of chance
var _modes: Array[Button] = []
var _mode_words := Style.words("")
var _speed: Button


func _init(fight: FightView) -> void:
	_fight = fight


func _ready() -> void:
	_hand = HandView.new(_fight)
	_top = TopBar.new(_fight)
	_guide = GuideHand.new(_fight, _hand)
	_end = FinaleView.new(_fight, func() -> void: begin(_table), menu)
	_watch = Style.button("직접 하기", menu)
	_watch.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	for c: Control in [_hand, _top, _guide, _watch, _start, _pause, _end]:
		add_child(c)
	_fill_start()
	_fill_pause()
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
	if not _fight.playing:
		return
	if _fight.finale:
		_end.run()
		var over := _fight.finale.t > Finale.TURN
		_hand.visible = not over
		_top.visible = not over
	if _hand.visible:
		_hand.run(dt)
	if _top.visible:
		_top.run(dt)
		_guide.run(dt)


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
	for s: Sheet in [_start, _pause]:
		s.visible = s == sheet
	_end.close()
	_hand.visible = _fight.playing
	_top.visible = _fight.playing
	_watch.visible = not _fight.playing and not sheet
	_hand.live = _fight.playing and not sheet


# ---- before the match

func _fill_start() -> void:
	_start.put(Style.label("덱홀드 카드 탁자", 28))
	_start.put(HowStrip.new())
	for pills: Array in [[["clock", "2분", HelpView.VIOLET], ["land", "땅이 많으면 승리", HelpView.GREEN], ["clock", "같으면 +1분", HelpView.VIOLET]],
			[["land", "땅마다", HelpView.GREEN], ["mana", "+15% 빠르게", HelpView.BLUE]],
			[["hand", "탁자 끌기: 각도", HelpView.BLUE], ["two", "두 손가락: 확대", HelpView.BLUE]]]:
		var line := HelpView.new()
		line.custom_minimum_size.y = 29
		line.tell("", pills)
		_start.put(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_start.put(row)
	for i in 2:
		var b := Style.button(["내 덱\n8장", "랜덤 덱\n8장 + 보너스 1장"][i], _choose.bind(i == 1), 17, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1
		row.add_child(b)
		_modes.append(b)
	_start.put(_mode_words)
	_choose(false)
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


func _choose(chance: bool) -> void:
	_chance = chance
	for i in 2:
		Style.paint(_modes[i], Style.JADE if (i == 1) == chance else Style.NIGHT, Style.INK if (i == 1) == chance else Style.SOFT.darkened(0.25))
	_mode_words.text = "카드 8장을 무작위로 뽑고, 강한 카드 한 장을 이번 판에만 보너스로 더 받습니다." if chance else "내가 정한 덱으로 싸웁니다."


func begin(table: int) -> void:
	_table = table
	get_tree().paused = false
	var rules := _fight.rules
	if _chance:
		var cards := rules.random_deck()
		_fight.start(rules.tables[table], cards)
		_hand.bonus = cards[-1]
	else:
		_fight.start(rules.tables[table], rules.with_lands(rules.ready[deck]["cards"], rules.ready[deck]["lands"]), deck if rules.tribes.has(deck) else "")
		_hand.bonus = ""
	_fight.camera.fight = false
	_top.set_eye(false)
	_top.fresh()
	_hand.deal()
	if _chance:
		_top.say(0, "보너스 카드: %s" % rules.cards[_hand.bonus].name, "이번 판에만 함께 싸웁니다")
	_show(null)
	refit()
	_guide.begin()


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

func _finish() -> void:
	_hand.drop()
	_hand.live = false
	var g := _fight.game
	if g.why != "deck":
		_top.say(1 if g.winner == 1 else 0, "시간 종료", "차지한 땅 %d 대 %d" % [g.count(0), g.count(1)])
	_end.open()
