class_name Hud
extends CanvasLayer
## Everything a person reads and touches: the hand, the top bar, the sheets and the last scene.

var _fight: FightView
var _hand: HandView
var _top: TopBar
var _start: StartView
var _pause := Sheet.new()
var _end: FinaleView
var _guide: GuideHand
var _watch: Button
var deck := "own" ## a key of rules.ready; the lobby will choose it
var _table: int
var _speed: Button


func _init(fight: FightView) -> void:
	_fight = fight


func _ready() -> void:
	_start = StartView.new(_fight.rules)
	_start.chosen.connect(begin)
	_start.watched.connect(watch)
	_hand = HandView.new(_fight)
	_top = TopBar.new(_fight)
	_guide = GuideHand.new(_fight, _hand)
	_end = FinaleView.new(_fight, func() -> void: begin(_table), menu)
	_watch = Style.button("직접 하기", menu)
	_watch.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	for state: String in ["normal", "hover"]:
		_watch.add_theme_stylebox_override(state, Style.glass(14))
	for c: Control in [_hand, _top, _guide, _watch, _start, _pause, _end]:
		add_child(c)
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
		_guide.quiet = _top.telling() or not _hand.live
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


func _show(sheet: Control) -> void:
	for s: Control in [_start, _pause]:
		s.visible = s == sheet
	_end.close()
	_hand.visible = _fight.playing
	_top.visible = _fight.playing
	_watch.visible = not _fight.playing and not sheet
	_guide.modulate.a = 0 # comes back by itself while the match runs
	_hand.live = _fight.playing and not sheet


# ---- before the match

func begin(table: int) -> void:
	_table = table
	get_tree().paused = false
	var rules := _fight.rules
	if _start.chance:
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
	if _start.chance:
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
	var title := Style.label("잠시 멈춤", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = 64
	_pause.put(title)
	_pause.put(Style.button("이어서 하기", _resume, true))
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
