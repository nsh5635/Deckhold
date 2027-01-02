class_name Hud
extends CanvasLayer
## Everything a person reads and touches: the hand, the top bar, the sheets and the last scene.

signal spoken(tongue: String) ## another language was chosen
signal emptied ## everything that was reached is to be forgotten: only in the trial version

var _fight: FightView
var _hand: HandView
var _top: TopBar
var _opening := OpeningView.new()
var _lobby: LobbyView
var _seek: SeekView
var _decks: DeckView
var _book := BookView.new()
var _marks: LandMarks
var _entrance: Entrance
var _spent: SpentView
var _card: CardSheet
var _dark := ColorRect.new() ## behind the pages, so that one does not fade in over the table when another was there
var _menus: Dictionary[String, MenuView] = {}
var _shop: ShopView
var _pack: PackView
var _after: Page ## where the opening of a pack leads to
var me: Profile
var _now: Page ## the page that covers the table, if any
var _trail: Array[Page] = [] ## the pages that led here from the lobby, this one last
var _pause := Sheet.new()
var _basics: RulesView ## the rules before the first lesson
var _summon: SummonSheet
var _end: FinaleView
var _coach: Coach
var _board: Board ## everything of the match itself, upright or wide
var _craft: CraftView
var _castles: CastleView
var _packs: Packs
var _ad := AdPage.new()
var _arena: ArenaView
var _send: SendOff
var _stage := -1 ## of the arena, during a match there
var _people: String ## whose deck is borrowed for it
var _prize := [] ## packs that were won there and wait to be torn open
var _leave: Button ## the way out of a match
var _watch: Button
var choice: Choice
var _bye := Label.new() ## a line low on the page for a moment
var _leaving: bool ## the back button in the lobby was pressed once
var _fading: Tween
var _known := -1 ## stages of the arena that were won when the lobby was seen last
var _old: Button ## for who learns the game here but has played on another phone
var _count: FrameCount
var _speed: Button
const TEMPOS: Array[String] = ["보통", "조금 느리게", "더 느리게"] ## the names of rules.tempos


func _init(fight: FightView) -> void:
	_fight = fight


func _ready() -> void:
	var rules := _fight.rules
	me = Profile.new()
	Sound.follow(me)
	var packs := Packs.new(rules)
	_packs = packs
	choice = Choice.new(rules, me, packs)
	ScreenFit.fit(get_window(), me.bigness)
	Trial.give(me)
	var dust := Dust.new(packs)
	_arena = ArenaView.new(me)
	_arena.entered.connect(climb)
	_send = SendOff.new(choice, rules, _fight.faces, me)
	_shop = ShopView.new(me, packs, rules)
	_pack = PackView.new(_fight.faces, packs, me)
	_lobby = LobbyView.new(choice, rules, _fight.faces, me)
	_make_menus()
	_menus["army"] = AlbumView.new(choice, rules, _fight.faces, packs, choice.growth, dust, me)
	_seek = SeekView.new(choice, rules, me)
	_decks = DeckView.new(choice, rules, _fight.faces, me)
	_craft = CraftView.new(choice, rules, _fight.faces, me)
	_castles = CastleView.new(me, rules)
	_card = CardSheet.new(rules, _fight.faces, packs, choice.growth, dust, me)
	_card.go.connect(_ask)
	_hand = HandView.new(_fight, me, choice.growth)
	_marks = LandMarks.new(_fight)
	_hand.marks = _marks
	_entrance = Entrance.new(_fight.faces, packs, rules, me)
	_spent = SpentView.new(_fight.faces)
	_spent.where = _fight.seen_at
	_spent.z_index = 90 # over the cards of the hand
	_entrance.z_index = 90
	_top = TopBar.new(_fight, me)
	_count = FrameCount.new(me)
	_coach = Coach.new(_fight, _hand, _marks)
	_basics = RulesView.new(rules, _fight.faces)
	_summon = SummonSheet.new(_fight.faces)
	_end = FinaleView.new(_fight, _onward, menu)
	_watch = Style.button("로비로 돌아가기", menu)
	_watch.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	for state: String in ["normal", "hover"]:
		_watch.add_theme_stylebox_override(state, Style.glass(14))
	_dark.color = Style.DEEP
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board = Board.new(_fight.camera.lens)
	add_child(_board)
	for c: Control in [_marks, _hand, _entrance, _top, _count, _spent, _coach, _summon, _pause, _end, _ad]:
		_board.add_child(c)
	_ad.z_index = 120
	Ads.stand_in(_ad)
	for c: Control in [_watch, _dark, _opening, _lobby, _seek, _decks, _craft, _castles, _book, _arena, _send, _pack] + _menus.values() + [_basics, _card]:
		add_child(c)
		if c is Page:
			(c as Page).go.connect(_ask)
			(c as Page).asked.connect(func(card: String) -> void: # the wheel in the lobby only turns until the deck is open
				if c != _lobby or not _shut("deck"):
					_card.open(card))
	_fill_pause()
	_pause.z_index = 110 # over the raised cards of the hand and the coach
	_basics.done.connect(_resume)
	_hand.fated.connect(func() -> void: _top.say(0, "운명의 여신이 당신의 마음을 조정합니다", ""))
	_hand.summon_asked.connect(func(slot: int, at: Vector2) -> void:
		_hand.drop()
		get_tree().paused = true
		_show(_summon)
		_summon.ask(_fight.rules.cards[_fight.game.hands[0][slot].card], slot, at))
	_summon.answered.connect(func(yes: bool) -> void:
		_resume()
		if yes:
			_hand.put_now(_summon.slot, _summon.at))
	_bye.add_theme_stylebox_override("normal", Style.glass(14))
	_bye.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bye.offset_top = -172
	_bye.offset_bottom = -128 # above the bar below
	_bye.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bye.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bye.visible = false
	add_child(_bye)
	_shop.bought.connect(func(key: String, list: Array) -> void:
		_pack.bring(key, list)
		_after = _shop
		_open(_pack))
	(_menus["army"] as AlbumView).drawn.connect(func(card: String) -> void:
		_pack.bring(Packs.ANY, [[{"card": card, "grade": packs.grade(card), "fresh": me.cards[card] == 1}]], true)
		_after = _menus["army"]
		_open(_pack))
	_pack.done.connect(func() -> void:
		if me.parcel:
			me.parcel = []
			me.keep()
			choice.take_deck(Choice.OWN)
			_open(_lobby) # there the cards of the new deck are dealt
			if me.buzz:
				Input.vibrate_handheld(180, 1.0)
		else:
			_open(_after))
	_top.stop_pressed.connect(pause)
	_top.eye_pressed.connect(_change_eye)
	_top.auto_pressed.connect(func() -> void:
		_fight.auto = not _fight.auto
		_top.set_auto(_fight.auto)
		_top.switched.say("자동 켜짐" if _fight.auto else "자동 꺼짐", "컴퓨터가 우리 카드를 내 줍니다. 직접 내셔도 됩니다" if _fight.auto else "이제 직접 카드를 내세요", _fight.auto))
	_top.turn_pressed.connect(func() -> void:
		me.wide = not me.wide
		me.keep()
		_hand.drop()
		refit()
		_top.switched.say("가로 화면" if me.wide else "세로 화면", "휴대폰을 옆으로 눕혀 잡으세요" if me.wide else "휴대폰을 똑바로 세워 잡으세요", true))
	_fight.told.connect(_enter)
	_fight.told.connect(_top.tell)
	_hand.land_asked.connect(_top.ask_land)
	_fight.told.connect(func(e: Dictionary) -> void:
		if e["type"] == "draw" and e["team"] == 0:
			_hand.drawn(e["slot"]))
	_fight.finished.connect(_finish)
	get_viewport().size_changed.connect(refit)


## The game was started: the film, and then on by itself
func begin_day() -> void:
	enter()


## The lobby, but who is new learns the game first
func enter() -> void:
	me.owed = mini(me.owed, Coach.many()) # there were more of them once
	if me.lessons < Coach.many():
		teach(me.lessons)
	else:
		menu()


func _process(dt: float) -> void:
	if not _fight.playing:
		return
	if _fight.finale:
		_end.run()
		var over := _fight.finale.t > Finale.TURN
		_hand.visible = not over
		_top.visible = not over
		_marks.visible = false
		_entrance.hush()
		_spent.hush()
	if _hand.visible:
		_hand.hushed = _entrance.visible or _spent.visible
		_hand.run(dt)
	if _marks.visible:
		_marks.run(dt)
	if not get_tree().paused:
		_entrance.run(dt)
		_spent.run(dt)
	if _top.visible:
		_top.run(dt)
		_top.tip.run(dt, _top.size, _coach.at >= 0 or _top.telling() or _entrance.visible or _spent.visible or not _hand.live)
		_coach.quiet = _fight.flying() or _fight.camera.dashing() or _top.telling() or _entrance.visible or _spent.visible or not _hand.live
		if not get_tree().paused:
			_coach.run(dt)
	_fight.still = _hand.busy()
	_fight.zooms = me.zooms
	_fight.tempo = _fight.rules.tempos[me.tempo % _fight.rules.tempos.size()]
	if _coach.at >= 0 and _coach.marching(): # nothing is left to learn but the way to the castle
		_fight.tempo = Coach.MARCH
	elif _stage >= 0 and _fight.playing:
		_fight.tempo = minf(_fight.tempo, Arena.data["tempo"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


## The back button of an Android phone
func _back() -> void:
	if SignIn.one and SignIn.one.back():
		pass
	elif _ad.visible:
		_ad.back()
	elif _card.visible and _card.sheet.visible:
		_card.sheet.hide()
	elif _card.visible:
		_card.visible = false
	elif _shop.odds.visible and _now == _shop:
		_shop.odds.hide()
	elif _now == _opening:
		if _opening.again:
			_go("lobby")
	elif _now == _lobby:
		_leave_game()
	elif _now == _seek:
		if _seek.back.visible: # the opponent is not there yet
			_open(_lobby)
	elif _now is AccountView and (_now as AccountView).naming.visible:
		(_now as AccountView).naming.hide()
	elif _now:
		_go("back")
	elif _watch.visible:
		_open(_lobby)
	elif _end.visible:
		_open(_lobby)
	elif _basics.visible:
		_basics.turn(-1)
	elif _pause.visible or _summon.visible:
		_resume()
	else:
		pause()


## Only the second press in a row ends the game
func _leave_game() -> void:
	if _bye.visible and _leaving:
		get_tree().quit()
		return
	_hint(Words.of("한 번 더 누르면 게임을 끝냅니다"))
	_leaving = true


## Tells the camera which part of the screen is free for the table
func refit() -> void:
	if not is_inside_tree(): # made anew in another language
		return
	var window := get_window()
	ScreenFit.wide = me.wide and _fight.playing and _coach.at < 0
	ScreenFit.fit(window, me.bigness)
	var screen := window.get_visible_rect().size
	_board.stand(screen, ScreenFit.turned(window))
	var size := _board.size
	var rig := _fight.camera
	rig.lie(ScreenFit.wide, _board.turned)
	rig.screen = size
	rig.room = Vector2((176 if _coach.at >= 0 else 64 if ScreenFit.wide else 58) + ScreenFit.cut, size.y - HandView.high() - 6) if _fight.playing else Vector2(66, size.y - 20)
	rig.refit()
	_top.position.y = ScreenFit.cut
	_top.may_turn(_coach.at < 0)
	_watch.offset_top = ScreenFit.top - 30
	_hand.queue_redraw()


func _show(sheet: Control) -> void:
	for s: Control in [_opening, _lobby, _seek, _decks, _craft, _castles, _book, _arena, _send, _pack, _basics, _summon, _pause] + _menus.values():
		s.visible = s == sheet
	_card.visible = false
	_dark.visible = _now != null and sheet is Page
	_now = sheet as Page
	_fight.heard = not _now
	if _now == _opening: # the film has its own music
		Sound.tune("")
	elif _now:
		Sound.tune("hall")
	elif _fight.playing:
		Sound.tune("battle")
	if _now:
		_now.open()
	_end.close()
	_hand.visible = _fight.playing
	_top.visible = _fight.playing
	_marks.visible = _fight.playing and not sheet
	if _now:
		_entrance.hush()
		_spent.hush()
	_watch.visible = not _fight.playing and not sheet
	_coach.modulate.a = 0 # comes back by itself while the match runs
	_hand.live = _fight.playing and not sheet


## Nothing of the table can be seen
func covered() -> bool:
	return _now != null


## No match and no opened pack: the record may be replaced by one from another phone
func idle() -> bool:
	return _pause.visible or _basics.visible or _summon.visible if not _now else _now != _pack and _now != _seek and _now != _send and _now != _opening


# ---- before the match

## A line low on the page, for a moment
func _hint(text: String) -> void:
	_leaving = false
	_bye.text = text
	_bye.visible = true
	_bye.modulate.a = 1
	if _fading:
		_fading.kill()
	var fade := _bye.create_tween()
	_fading = fade
	fade.tween_interval(1.8)
	fade.tween_property(_bye, "modulate:a", 0.0, 0.3)
	fade.tween_callback(_bye.hide)


## The same, but from a finger: a place that is still closed says what opens it
func _ask(where: String) -> void:
	if not _shut(where):
		_go(where)


func _shut(where: String) -> bool:
	var n := Gate.stage(me, where)
	if n:
		_hint(Words.of("아레나 %d단계 진행 후 열기가 가능합니다") % n)
		Sound.play("tap")
		if me.buzz:
			Input.vibrate_handheld(25, 0.6) # shorter than a turn of the wheel
	return n > 0


## Where a button of a page leads
func _go(where: String) -> void:
	match where:
		"lobby":
			if _now == _pack and me.parcel: # the first pack is taken, however one leaves it
				_pack.done.emit()
			else:
				_open(_lobby)
		"lesson":
			teach(0)
		"film":
			_opening.again = true
			_open(_opening)
		"gift":
			_open_gift()
		"play":
			_seek.stage = -1
			_open(_arena if not Arena.done(me) else _seek if me.sent else _send)
		"seek":
			_seek.stage = -1
			_open(_seek if Arena.opened(me) else _arena)
		"arena":
			_open(_arena)
		"deck":
			_open(_decks)
		"craft":
			_open(_craft)
		"castle":
			_open(_castles)
		"book":
			_open(_book)
		"back":
			if _now == _pack: # the cards are in the collection already
				if me.parcel:
					_pack.done.emit()
				else:
					_open(_after)
			else:
				if _trail.size() > 1:
					_open(_trail[-2])
				else:
					_go((_now as PlainPage).home)
		"watch":
			watch()
		"match":
			begin()
		"tongue":
			if _now == _lobby or _now == _menus["settings"]:
				language_home("lobby" if _now == _lobby else "settings")
			_open(_menus["tongue"])
		_:
			if where.begins_with("tab "): # a place of the bar below begins anew
				_trail.clear()
				_go(where.trim_prefix("tab "))
			elif where.begins_with("deck "): # a certain one, to look at
				_open(_decks)
				_decks.look(where.trim_prefix("deck "))
			else:
				_open(_menus[where])


## Where the list of languages was opened from; it leads back there
func language_home(to: String = "") -> String:
	var t := _menus["tongue"]
	if to:
		t.home = to
	return t.home


## The places of the bar below, and the pages of the small signs
## The backs of the cards on the table
func _wear() -> void:
	_fight.wear(CardBack.now())


func _make_menus() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MenuView.FILE))
	for key: String in file:
		_menus[key] = MenuView.open_file(key, file[key])
	_menus["shop"] = _shop
	_menus["account"] = AccountView.new(me, _fight.rules, choice)
	_menus["news"] = NewsView.new(me)
	var ranks := RanksView.new(me, _packs)
	_menus["ranks"] = ranks
	ranks.won.connect(func(list: Array) -> void:
		_pack.bring(Packs.ANY, list)
		_after = ranks
		_open(_pack))
	CardBack.follow(me)
	me.changed.connect(_wear)
	_wear()
	var s := MenuView.new("설정", "battle")
	s.switch("진동", "카드를 돌리고 팩을 열 때 울립니다", "bolt", func() -> bool: return me.buzz, func() -> void:
		me.buzz = not me.buzz
		me.keep()
		if me.buzz:
			Input.vibrate_handheld(60, 1.0))
	s.slide("효과음", "sound", func() -> int: return me.effects, func(n: int) -> void:
		me.effects = n
		me.changed.emit()
		Sound.play("coin"), me.keep)
	s.slide("음악", "note", func() -> int: return me.tunes, func(n: int) -> void:
		me.tunes = n
		me.changed.emit(), me.keep)
	s.pick("화면 크기", "table", ScreenFit.NAMES, func() -> int: return me.bigness, func(n: int) -> void:
		me.bigness = n
		me.keep()
		ScreenFit.fit(get_window(), n)
		refit())
	s.switch("추천 카드 빛내기", "지금 쓰면 좋은 카드를 알려 줍니다", "star", func() -> bool: return me.advice, func() -> void:
		me.advice = not me.advice
		me.keep())
	s.switch("강한 스킬 확대", "가끔 화면을 당겨 보여 줍니다", "eye", func() -> bool: return me.zooms, func() -> void:
		me.zooms = not me.zooms
		me.keep())
	s.pick("전투 속도", "bolt", TEMPOS, func() -> int: return me.tempo, func(n: int) -> void:
		me.tempo = n
		me.keep())
	if Trial.on:
		s.switch("시험용으로 모두 열기", "끄면 처음 하는 사람처럼 아레나부터", "cards", func() -> bool: return me.trial_cards, func() -> void:
			me.trial_cards = not me.trial_cards
			choice.check()
			me.keep())
		s.switch("프레임 숫자 보기", "전투 중 왼쪽 위에 1초에 몇 번 그리는지 보입니다", "eye", func() -> bool: return me.frames, func() -> void:
			me.frames = not me.frames
			me.keep())
		s.row("처음부터 다시 하기", "기록을 지우고 튜토리얼부터 시작합니다", "flag", "anew")
		var a := MenuView.new("처음부터 다시 할까요?", "battle")
		a.home = "settings"
		a.choice("그만두기", "left", func() -> bool: return false, func() -> void: _go("settings"), null, "기록을 그대로 둡니다")
		a.choice("모두 지우고 시작", "flag", func() -> bool: return false, func() -> void: emptied.emit(), null, "지운 기록은 되돌릴 수 없습니다")
		_menus["anew"] = a
	s.row("튜토리얼 다시 보기", "규칙 설명을 읽고 첫 판을 다시 합니다", "play", "lesson")
	s.row("언어 (Language)", Words.name_now(), "globe", "tongue")
	var t := MenuView.new("언어 (Language)", "battle")
	t.home = "settings"
	for q in Words.TONGUES:
		t.choice(q[1], "globe", func() -> bool: return Words.now == q[0], func() -> void:
			me.tongue = q[0]
			me.keep()
			if Words.now != q[0]:
				spoken.emit(q[0]), Words.flag(q[0]))
	_menus["tongue"] = t
	var version := Style.label(Words.of("덱홀드 %s") % ProjectSettings.get_setting("application/config/version") + (" · " + Words.of("시험판") if Trial.on else ""), 14, Style.SOFT, Style.TEXT)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.column.add_child(version)
	_menus["settings"] = s


func _open(page: Page) -> void:
	if page == _lobby:
		_trail.clear()
	elif page is PlainPage:
		var at := _trail.find(page)
		if at < 0:
			_trail.append(page)
		else:
			_trail.resize(at + 1)
	get_tree().paused = false
	if _fight.playing or not _fight.game:
		_fight.demo()
	_fight.faces.forget()
	_fight.camera.fight = false
	_show(page)
	refit()
	if page is MenuView:
		Gate.dress((page as MenuView).nav, me)
	if page == _lobby:
		if _known >= 0 and me.arena > _known and not me.has_all() and not Gate.open and Gate.opened(me.arena):
			_hint(Words.of("새로 열렸어요: %s") % ", ".join(Gate.opened(me.arena)))
		_known = me.arena
	elif page == _menus["army"] and Gate.stage(me, "craft"): # the cards may be looked at
		_shut("craft")


## The match against the opponent that was found, or that is found now
func begin() -> void:
	if not choice.foe:
		choice.seek()
	_stage = _seek.stage if _now == _seek else -1
	_fight_foe()


## A stage of the arena
func climb(stage: int, tribe: String) -> void:
	choice.climb(stage, tribe)
	_people = tribe
	_seek.stage = stage
	_seek.people = tribe
	_open(_seek)


func _fight_foe() -> void:
	get_tree().paused = false
	var rules := _fight.rules
	var lent := _stage >= 0 # in the arena a whole deck with its castle is borrowed, and everybody plays by himself
	var chance := not lent and choice.deck == Choice.CHANCE
	var cards := Arena.lent(rules, _people) if lent else choice.dealt()
	if lent:
		_fight.auto = false
		_fight.start(choice.foe, cards, _people)
	else:
		_fight.start(choice.foe, cards, me.castle, me.levels, randi(), me.castle_level(me.castle))
	_hand.bonus = cards[-1] if chance else ""
	_hand.leads = lent
	_set_table()
	_top.may_auto(not lent)
	if chance:
		_top.say(0, Words.of("보너스 카드: %s") % Words.of(rules.cards[_hand.bonus].name), "이번 판에만 함께 싸웁니다")
	_show(null)
	refit()


func _set_table() -> void:
	_coach.end()
	_leave.visible = true
	_fight.camera.fight = false
	_top.set_eye(false)
	_top.fresh()
	_count.fresh()
	_entrance.hush()
	_spent.hush()
	_hand.deal()
	_spent.prepare(_fight.game.hands[0].map(func(h: HandCard) -> String: return h.card).filter(func(id: String) -> bool: return _fight.rules.cards[id].is_magic()))


## One of the first matches, with cards that are lent for it
func teach(n: int) -> void:
	get_tree().paused = false
	var l := Coach.lesson(n)
	choice.foe = Coach.foe(n, _fight.rules)
	_fight.auto = false
	_fight.start(choice.foe, _fight.rules.with_lands(l["cards"], l["lands"]), l["castle"])
	_hand.bonus = ""
	_hand.leads = false
	_set_table()
	_top.may_auto(false)
	_leave.visible = me.lessons >= Coach.many() # a new player sees both of them
	_show(null)
	_coach.begin(n)
	refit() # its words need room above the table
	if n == 0 and me.lessons >= Coach.many(): # who is new begins at once, who looks again can read the rules
		get_tree().paused = true
		_show(_basics)
		_basics.open()
	if n == me.lessons:
		Tally.note("lesson_begin", {"lesson": n + 1})


## On from the end of a match: the next lesson, or another opponent
func _onward() -> void:
	if _coach.at < 0 and _stage >= 0:
		if _prize:
			_pack.bring(Packs.ANY, _prize)
			_prize = []
			_after = _send if Arena.done(me) and not me.sent else _arena
			_open(_pack)
		elif _fight.game.winner == 0:
			_open(_arena)
		else:
			climb(_stage, _people)
	elif _coach.at < 0:
		_seek.stage = -1
		_open(_seek)
	elif _coach.at + 1 < Coach.many():
		teach(_coach.at + 1)
	elif not me.film and OpeningView.has_film(): # the first lesson is over: the story begins
		me.film = true
		me.keep()
		_opening.again = false
		_open(_opening)
	else:
		menu()


func watch() -> void:
	_show(null)
	refit()


func menu() -> void:
	_open(_lobby)


## The first pack, which waits in the lobby after the lessons
func _open_gift() -> void:
	if me.parcel:
		_pack.bring(Packs.ANY, [me.parcel.filter(func(id: Variant) -> bool: return _fight.rules.cards.has(id)).map(func(id: String) -> Dictionary: return {"card": id, "grade": _packs.grade(id), "fresh": true})], true)
		_open(_pack)
		_pack._tear() # it was touched in the lobby already


# ---- during the match

## A rare card is played: it is shown large, and the signs of the lands wait for it
func _enter(e: Dictionary) -> void:
	var card := ""
	match e["type"]:
		"cast": # magic shows its own card, and what becomes of it
			_cast(e)
			return
		"summon":
			card = e.get("card", "")
		"lay":
			card = "land_" + _fight.game.lands[e["n"]].kind
	if card and e.get("team", -1) >= 0:
		if DragonRise.has(card):
			_spent.hush()
		_top.wait = maxf(_top.wait, _entrance.play(card, e["team"]) * 0.8)


func _cast(e: Dictionary) -> void:
	var c := _fight.rules.cards[e["card"]]
	var team: int = e["team"]
	var from := _hand.place_of(e["slot"]) if team == 0 else Rect2(_top.size.x / 2 - 20, -60, 40, 56)
	var ours := _fight.game.reached(team, c).map(func(u: Body) -> int: return u.id) if c.aura else []
	_entrance.hush()
	_spent.play(c, team, from, ours)
	_top.wait = maxf(_top.wait, 3.2)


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
	_old.visible = me.lessons < Coach.many() and SignIn.state("google") == "out"
	_name_speed()
	_show(_pause)


func _name_speed() -> void:
	_speed.text = "속도: 2배" if _fight.pace > 1 else Words.of("속도: %s") % Words.of(TEMPOS[me.tempo])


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
	_speed = Style.button("", func() -> void: # as made, slower, slower still, and then twice as fast for this time only
		if _fight.pace > 1:
			_fight.pace = 1
			me.tempo = 0
		elif me.tempo + 1 < TEMPOS.size():
			me.tempo += 1
		else:
			me.tempo = 0
			_fight.pace = 2
		me.keep()
		_name_speed())
	_pause.put(_speed)
	_old = Style.button("하던 기록 이어서 하기", func() -> void: SignIn.ask("google"))
	_pause.put(_old)
	_leave = Style.button("그만두고 로비로", menu)
	_pause.put(_leave)


# ---- after the match

func _finish() -> void:
	_hand.drop()
	_hand.live = false
	var g := _fight.game
	if g.why != "deck":
		_top.say(1 if g.winner == 1 else 0, "시간 종료", Words.of("차지한 땅 %d 대 %d") % [g.count(0), g.count(1)])
	if _coach.at >= 0:
		_end.bring(_learned(), me.level)
		_end.open()
		_end.teach("다음 배우기" if _coach.at + 1 < Coach.many() else "모험 시작하기", me.lessons >= Coach.many())
		return
	if _stage >= 0:
		var out := Arena.settle(me, _stage, g.winner, _packs)
		_prize = out["packs"]
		_end.bring(out["got"], me.level)
		Tally.note("arena_end", {"stage": _stage + 1, "won": g.winner == 0})
		_end.open()
		_end.teach("카드팩 뜯기" if _prize else "아레나로" if g.winner == 0 else "다시 도전", _prize.is_empty())
		_offer(out["got"])
		return
	me.met += 1
	me.pitch = choice.foes.after(me.pitch, g.winner)
	var got := me.settle(g.winner, choice.foe.stage)
	_end.bring(got, me.level)
	Tally.match_end(g, choice.foe.stage, choice.deck, me.level)
	_end.open()
	_offer(got)


## Twice the gold of this match for an advertisement; nothing else doubles
func _offer(got: Dictionary) -> void:
	_end.offer(got["gold"], func(more: int) -> void:
		me.receive({"gold": more})
		Tally.note("ad_double", {"gold": more}))


## A lesson is over, won or not. Only the first time it brings something
func _learned() -> Dictionary[String, int]:
	var got: Dictionary[String, int] = {"gold": 0, "gems": 0, "exp": 0, "trophies": 0, "levels": 0}
	var late := me.owed > 0 and _coach.at == Coach.many() - me.owed
	if _coach.at < me.lessons and not late:
		if Trial.on and _coach.at + 1 == Coach.many(): # to look at it once more
			choice.welcome()
		return got
	if late:
		me.owed -= 1
	else:
		me.lessons = _coach.at + 1
	Tally.note("lesson_end", {"lesson": me.lessons})
	for key: String in Coach.data["reward"]:
		got[key] = int(Coach.data["reward"][key])
	if late and not me.owed:
		choice.welcome_guest()
	elif not late and me.lessons == Coach.many():
		choice.welcome()
	got["levels"] = me.receive(got)
	return got
