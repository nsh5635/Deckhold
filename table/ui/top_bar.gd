class_name TopBar
extends Control
## Clock, deck health, gathered tribes, and the banner that tells of great events.

signal stop_pressed
signal eye_pressed
signal auto_pressed
signal turn_pressed

const HIGH := 124.0
const PLATE := 116.0 ## how wide the side of a player is
var _fight: FightView
var _shown: Array[float] = [1.0, 1.0] ## how full the health bars look
var _hurt: Array[float] = [0.0, 0.0]
var _bonds: Array[HFlowContainer] = [HFlowContainer.new(), HFlowContainer.new()]
var _bond_key: Array[String] = ["", ""]
var _pause := IconButton.new("pause", stop_pressed.emit)
var _eye := IconButton.new("eye", eye_pressed.emit)
var _auto := AutoButton.new(auto_pressed.emit)
var _lie := TurnButton.new(turn_pressed.emit)
var switched := BigWord.new()
var _banner := Banner.new()
var _sign := LandSign.new()
var _omen := Omen.new()
var tip: Tip ## what the buttons are for
var wait: float ## seconds until a sign may come, while a rare card is shown
var _flash: float ## the signs of the peoples light up when one of them grows stronger
var _count: int ## the last second that was heard
var _alarm: float ## how red the edge of the screen is


func _init(fight: FightView, me: Profile) -> void:
	_fight = fight
	tip = Tip.new(me, {"eye": _eye, "turn": _lie, "auto": _auto, "pause": _pause})
	_pause.word = "멈춤"
	_pause.lean = 0
	_eye.lean = 1
	set_eye(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	for team in 2:
		_bonds[team].add_theme_constant_override("h_separation", 10)
		_bonds[team].add_theme_constant_override("v_separation", 2)
		_bonds[team].mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_bonds[team])
	_bonds[1].alignment = FlowContainer.ALIGNMENT_END
	for c: Control in [_omen, _banner, _sign, _pause, _eye, _auto, _lie, tip, switched]:
		add_child(c)


func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, HIGH), Vector2(0, HIGH)]),
		PackedColorArray([Color(Style.COAL, 0.88), Color(Style.COAL, 0.88), Color(Style.COAL, 0), Color(Style.COAL, 0)]))
	if _alarm > 0.01: # a land is being taken: the edge of the table glows red
		var end := size.y - HandView.high()
		var red := Color("ff2a10", _alarm * 0.55)
		var none := Color("ff2a10", 0)
		for side: Array in [[Vector2(0, 0), Vector2(0, end), Vector2(46, end), Vector2(46, 0)], [Vector2(size.x, 0), Vector2(size.x, end), Vector2(size.x - 46, end), Vector2(size.x - 46, 0)],
				[Vector2(0, end), Vector2(size.x, end), Vector2(size.x, end - 46), Vector2(0, end - 46)]]:
			draw_polygon(PackedVector2Array(side), PackedColorArray([red, red, none, none]))
	if not _fight.game:
		return
	var mid := size.x / 2
	_plate(0, mid - 46 - PLATE)
	_plate(1, mid + 46)
	_draw_clock(mid)
	_draw_countdown()


## One side: its name, how much its castle still stands, and that as a thin line
func _plate(team: int, x: float) -> void:
	var c := Style.TEAM[team]
	var hurt := _hurt[team]
	var at := Vector2(x, 0) + Vector2(randf_range(-2, 2), randf_range(-2, 2)) * hurt
	Style.write(self, "우리" if team == 0 else "상대", at + Vector2(0 if team == 0 else PLATE, 29), 13, Style.SOFT, team, 0, Style.TEXT)
	Style.write(self, str(points(_fight.game.decks[team])), at + Vector2(PLATE if team == 0 else 0, 26), 23, Style.INK.lerp(Style.CORAL, hurt), 1 - team)
	var bar := Rect2(at + Vector2(0, 44), Vector2(PLATE, 5))
	draw_style_box(Style.box(Color(1, 1, 1, 0.2), 3), bar)
	var part := clampf(_shown[team], 0, 1)
	if part > 0.02:
		var full := Rect2(bar.position, Vector2(PLATE * part, 5))
		if team == 0: # both run dry toward the edges of the screen
			full.position.x = bar.end.x - full.size.x
		draw_style_box(Style.box(c.lerp(Color.WHITE, hurt * 0.8), 3), full)


## The time, and under it the lands: ours from the left, theirs from the right
func _draw_clock(x: float) -> void:
	var g := _fight.game
	Style.write(self, clock(g.ends_at() - g.tick), Vector2(x, 28), 31, Style.CORAL if g.rushing() else Style.INK)
	var ours := g.count(0)
	var all := range(1, 6).filter(g.rules.lies).size()
	var free := all - g.count(1)
	for n in all:
		draw_style_box(Style.box(Style.MINT if n < ours else Style.CORAL if n >= free else Color(1, 1, 1, 0.24), 3), Rect2(x + (n - all / 2.0) * 15.6 + 1.3, 51, 13, 5))
	if g.flow() > 1:
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		Style.write(self, Words.of("%s마나 %d배") % [Words.of("연장 ") if g.extra else "", int(g.flow())], Vector2(x, 72), 17, (Style.SAND if g.extra else Style.SKY).lerp(Color.WHITE, beat))


## The last five seconds in great numbers over the table
func _draw_countdown() -> void:
	var g := _fight.game
	var left := g.ends_at() - g.tick
	if g.winner >= 0 or left > 5 * Rules.TPS or left <= 0:
		return
	var text := str(ceili(left / float(Rules.TPS)))
	var k := fposmod(left / float(Rules.TPS), 1.0) # 1 when the number is new
	var px := 110 + roundi(50 * k)
	var at := Vector2(size.x / 2 - Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, (190 if ScreenFit.wide else 330) + px * 0.36)
	draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 18, Color(Style.COAL, 0.4 * k))
	draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, 0.2 + 0.8 * k))


func fresh() -> void:
	_banner.hush()
	_sign.hush()
	_omen.hush()
	_shown = [1.0, 1.0]
	_auto.lit = _fight.auto
	tip.fresh()


func set_eye(fighting: bool) -> void:
	_eye.sign_ = "table" if fighting else "eye"
	_eye.word = "전체 보기" if fighting else "가까이 보기"


## Whether the match may be turned: the lessons always stand upright
func may_turn(on: bool) -> void:
	_lie.visible = on


## Whether the computer may play for the person: neither in the lessons nor in the arena
func may_auto(on: bool) -> void:
	_auto.visible = on


func set_auto(on: bool) -> void:
	_auto.lit = on


func _own_lands() -> int:
	return _fight.game.lands.filter(func(l: Land) -> bool: return l and l.kind and l.owner == 0).size()


## Whether great words stand over the table just now
func telling() -> bool:
	return _banner.visible or _sign.visible or _omen.visible


func say(team: int, big: String, small: String) -> void:
	_banner.say(team, big, small)


## The great sign of a land: taken, laid, lost, or asked for by a tap
func show_land(n: int, big: String, small: String) -> void:
	var l := _fight.game.lands[n]
	var land: Dictionary = _fight.rules.lands[l.kind]
	_banner.hush()
	_sign.tell(l.kind, 1 if l.owner == 1 else 0, big, land["text"] if l.owner < 0 else land["ours"] if l.owner == 0 else land["theirs"], small, wait)


## A tap on the mark of a land
func ask_land(n: int) -> void:
	var l := _fight.game.lands[n]
	var name_: String = _fight.rules.lands[l.kind]["name"]
	show_land(n, name_, ["우리 땅입니다", "상대 땅입니다. 유닛을 3초 두면 빼앗습니다", "아직 주인이 없습니다. 먼저 놓으면 차지합니다"][l.owner if l.owner >= 0 else 2])


func tell(e: Dictionary) -> void:
	match e["type"]:
		"link":
			say(0, "길이 이어졌습니다", "이제 유닛이 상대 땅으로 건너갑니다")
		"capture" when _fight.game.lands[e["n"]].kind != "":
			var name_ := Words.of(_fight.rules.lands[_fight.game.lands[e["n"]].kind]["name"])
			if e["team"] == 0:
				show_land(e["n"], Words.of("%s 차지!") % name_, Words.of("땅 %d장, 마나가 %d%% 더 빨리 찹니다") % [_own_lands(), roundi((_fight.game.wealth(0) - 1) * 100)])
			else:
				show_land(e["n"], Words.of("%s 빼앗겼습니다") % HandView.object(name_), "유닛을 보내 3초 머물면 되찾습니다")
		"lay":
			if e["team"] == 0 and e["n"] != 3:
				show_land(e["n"], _fight.rules.lands[_fight.game.lands[e["n"]].kind]["name"], Words.of("땅 %d장, 마나가 %d%% 더 빨리 찹니다") % [_own_lands(), roundi((_fight.game.wealth(0) - 1) * 100)])
			elif e["n"] == 3 and e["team"] == 0:
				show_land(3, "가운데 땅 선점!", Words.of("8초마다 카드를 뽑고, 마나가 %d%% 더 빨리 찹니다") % roundi((_fight.game.wealth(0) - 1) * 100))
			elif e["n"] == 3 and e["team"] == 1:
				show_land(3, "상대가 가운데를 선점했습니다", "유닛을 보내 3초 머물면 빼앗습니다")
		"bond":
			if e["team"] == 0:
				var b: Dictionary = _fight.rules.bonds[e["tribe"]]
				_flash = 1
				_sign.tell_bond(e["tribe"], Words.of("%s 시너지!") % Words.of(b["name"]), Words.of(Boons.BOND[e["tribe"]]) % roundi(b["gain"][e["level"] - 1] * 100),
					Words.of("%s 유닛 %d종이 함께 싸웁니다") % [Words.of(_fight.rules.tribes[e["tribe"]]), int(_fight.rules.bonds["need"][e["level"] - 1])], wait)
		"rush":
			Sound.play("horn")
			_blow(int(_fight.rules.rush_mana), "%s · %s" % [Words.of("마지막 %d초") % (_fight.rules.rush_time / Rules.TPS), Words.of("성이 받는 피해 %d배") % int(_fight.rules.rush_deck)])
		"overtime":
			Sound.play("horn")
			_blow(int(_fight.rules.overtime_mana), Words.of("연장전 %d분!") % (_fight.rules.overtime / Rules.TPS / 60))
		"last":
			if e["team"] == 1:
				say(1, "상대가 땅을 모두 잃었습니다", "상대 덱이 더 빨리 쏩니다. 조심하세요")
			else:
				say(0, "마지막 땅을 잃었습니다", "덱 위에 유닛을 놓아 막고 땅을 되찾으세요")


func _blow(times: int, small: String) -> void:
	_banner.hush()
	_sign.hush()
	_omen.blow(times, small)


static func clock(ticks: int) -> String:
	var s := maxi(0, ticks / Rules.TPS)
	return "%d:%02d" % [s / 60, s % 60]


static func points(d: Body) -> int:
	return ceili(maxf(0, d.hp) / 10)


func run(dt: float) -> void:
	var g := _fight.game
	_banner.run(dt, size.x)
	_omen.run(dt)
	var left := ceili((g.ends_at() - g.tick) / float(Rules.TPS))
	if left != _count and left > 0 and left <= 5 and g.winner < 0:
		Sound.play("count")
	_count = left
	_flash = maxf(0, _flash - dt * 0.7)
	if _flash > 0:
		for chip: Control in _bonds[0].get_children():
			chip.queue_redraw()
	_banner.position.y = 84 if ScreenFit.wide else 108
	wait = maxf(0, wait - dt)
	_sign.run(dt, size.x, wait > 0)
	_sign.position.y = 78 if ScreenFit.wide else 100
	var worst := 0
	for n in range(1, 6):
		worst = maxi(worst, LandsView.danger(g, n))
	_alarm = move_toward(_alarm, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012) if worst == 2 and g.winner < 0 else 0.0, dt * 5)
	_pause.position = Vector2(2 + ScreenFit.side, 10)
	_eye.visible = not _fight.camera.fixed
	_eye.position = Vector2(size.x - 50, 10)
	_lie.wide = ScreenFit.wide
	if ScreenFit.wide: # beside the clock, where the table has nothing
		_auto.position = Vector2(_eye.position.x - AutoButton.SIZE.x - 22, 9)
		_lie.position = Vector2(_pause.position.x + 54, 9)
	else:
		_auto.position = Vector2(size.x - AutoButton.SIZE.x - 14, size.y - HandView.high() - AutoButton.SIZE.y - 20)
		_lie.position = Vector2(14, _auto.position.y)
	for team in 2:
		var part := maxf(0, g.decks[team].hp / g.decks[team].max_hp)
		if part < _shown[team] - 0.004:
			_hurt[team] = maxf(_hurt[team], 0.7)
		_shown[team] = move_toward(_shown[team], part, dt * 0.35)
		_hurt[team] = move_toward(_hurt[team], 0, dt * 2.5)
		_show_bonds(g, team)
		_bonds[team].size = Vector2(size.x / 2 - 60, 22)
		_bonds[team].position = Vector2(14 + ScreenFit.side if team == 0 else size.x / 2 + 46, 68)
	queue_redraw()


func _show_bonds(g: MatchSim, team: int) -> void:
	var key := ""
	for tribe: String in g.rules.tribes:
		key += "%d %d " % [g.level(team, tribe), g.bonds[team].get(tribe, 0)]
	if key == _bond_key[team]:
		return
	_bond_key[team] = key
	for old in _bonds[team].get_children():
		old.queue_free()
	for tribe: String in g.rules.tribes:
		var level := g.level(team, tribe)
		var many: int = g.bonds[team].get(tribe, 0)
		if not many:
			continue
		var chip := Control.new() # one kind alone is shown too, so that one sees what is missing
		var text := Words.of(g.rules.bonds[tribe]["name"]) + (" 2" if level > 1 else "") if level else "%d/%d" % [many, int(g.rules.bonds["need"][0])]
		var px := 14 if level else 12
		chip.custom_minimum_size = Vector2(26 + Style.wide(text, px), 24)
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		chip.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		chip.draw.connect(func() -> void:
			var lit := _flash if team == 0 and level else 0.0
			if level:
				Goth.light(chip, Vector2(12, 12), 20 + 16 * lit, 0.5 + 0.5 * lit, Crest.INK[tribe])
			Goth.sign_(chip, tribe, Vector2(12, 12), 24 if level else 18, Color.WHITE if level else Color(0.62, 0.62, 0.66))
			Style.write(chip, text, Vector2(25, 12), px, Crest.INK[tribe].lerp(Color.WHITE, 0.35 + lit * 0.6) if level else Color(1, 1, 1, 0.6), 0, 1))
		_bonds[team].add_child(chip)
