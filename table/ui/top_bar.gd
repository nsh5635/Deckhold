class_name TopBar
extends Control
## Clock, deck health, gathered tribes, and the banner that tells of great events.

signal stop_pressed
signal eye_pressed

const HIGH := 92.0
var _fight: FightView
var _clock := Style.label("3:00", 24)
var _hp: Array[Label] = [Style.label("300", 18, Color("7fe0ba")), Style.label("300", 18, Color("ffa27a"))]
var _bonds: Array[HBoxContainer] = [HBoxContainer.new(), HBoxContainer.new()]
var _bond_key: Array[String] = ["", ""]
var _eye: Button
var _banner := PanelContainer.new()
var _big := Style.label("", 21)
var _small := Style.words("", 14)
var _banner_for: float
var _alarm: float ## how red the edge of the screen is


func _init(fight: FightView) -> void:
	_fight = fight
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, 8)
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(Style.button("멈춤", stop_pressed.emit, 13, 42))
	_clock.custom_minimum_size.x = 52
	row.add_child(_clock)
	_eye = Style.button("싸움 보기", eye_pressed.emit, 13, 42)
	row.add_child(_eye)
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	space.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(space)
	for l: Label in [Style.label("우리", 13, Style.SOFT, Style.TEXT), _hp[0], Style.label(":", 16), _hp[1], Style.label("상대", 13, Style.SOFT, Style.TEXT)]:
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(l)
	row.add_theme_constant_override("separation", 7)
	for team in 2:
		_bonds[team].add_theme_constant_override("separation", 5)
		_bonds[team].mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_bonds[team])
	_bonds[1].alignment = BoxContainer.ALIGNMENT_END
	_make_banner()


func _make_banner() -> void:
	var col := VBoxContainer.new()
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_small.autowrap_mode = TextServer.AUTOWRAP_OFF
	_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_small.add_theme_color_override("font_color", Style.INK)
	col.add_child(_big)
	col.add_child(_small)
	_banner.add_child(col)
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	col.mouse_filter = MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)


func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, HIGH), Vector2(0, HIGH)]),
		PackedColorArray([Color("1a0f20", 0.88), Color("1a0f20", 0.88), Color("1a0f20", 0), Color("1a0f20", 0)]))
	if _alarm > 0.01: # a land is being taken: the edge of the table glows red
		var end := size.y - HandView.HIGH
		var red := Color("ff2a10", _alarm * 0.55)
		var none := Color("ff2a10", 0)
		for side: Array in [[Vector2(0, 0), Vector2(0, end), Vector2(46, end), Vector2(46, 0)], [Vector2(size.x, 0), Vector2(size.x, end), Vector2(size.x - 46, end), Vector2(size.x - 46, 0)],
				[Vector2(0, end), Vector2(size.x, end), Vector2(size.x, end - 46), Vector2(0, end - 46)]]:
			draw_polygon(PackedVector2Array(side), PackedColorArray([red, red, none, none]))


func fresh() -> void:
	_banner_for = 0
	_banner.visible = false


func set_eye(fighting: bool) -> void:
	_eye.text = "전체 보기" if fighting else "싸움 보기"


func _own_lands() -> int:
	return _fight.game.lands.filter(func(l: Land) -> bool: return l and l.kind and l.owner == 0).size()


func say(team: int, big: String, small: String) -> void:
	_big.text = big
	_small.text = small
	var look := Style.box(Color(Style.RUST if team else Style.JADE, 0.95), 14)
	look.content_margin_top = 12
	look.content_margin_bottom = 12
	_banner.add_theme_stylebox_override("panel", look)
	_banner.visible = true
	_banner_for = 2.6


func tell(e: Dictionary) -> void:
	match e["type"]:
		"link":
			say(0, "길이 이어졌습니다", "이제 유닛이 상대 땅으로 건너갑니다")
		"capture":
			var name_: String = _fight.rules.lands[_fight.game.lands[e["n"]].kind]["name"]
			if e["team"] == 0:
				say(0, "%s 차지!" % name_, "이제 우리 땅이 %d장입니다" % _own_lands())
			else:
				say(1, "%s 빼앗겼습니다" % HandView._object(name_), "유닛을 보내 3초 머물면 되찾습니다")
		"rush":
			say(1, "마지막 1분", "덱이 받는 피해가 %d배가 됩니다" % int(_fight.rules.rush_deck))
		"last":
			if e["team"] == 1:
				say(1, "상대가 땅을 모두 잃었습니다", "상대 덱이 더 빨리 쏩니다. 조심하세요")
			else:
				say(0, "마지막 땅을 잃었습니다", "덱 위에 유닛을 놓아 막고 땅을 되찾으세요")


static func clock(ticks: int) -> String:
	var s := maxi(0, ticks / Rules.TPS)
	return "%d:%02d" % [s / 60, s % 60]


static func points(d: Body) -> int:
	return ceili(maxf(0, d.hp) / 10)


func run(dt: float) -> void:
	var g := _fight.game
	_banner_for -= dt
	_banner.visible = _banner_for > 0
	_banner.position = Vector2(20, 100)
	_banner.size = Vector2(size.x - 40, 0)
	var worst := 0
	for n in range(1, 6):
		worst = maxi(worst, LandsView.danger(g, n))
	_alarm = move_toward(_alarm, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012) if worst == 2 and g.winner < 0 else 0.0, dt * 5)
	queue_redraw()
	var left := clock(g.rules.match_length - g.tick)
	if _clock.text != left:
		_clock.text = left
		_clock.add_theme_color_override("font_color", Style.WARN if g.tick >= g.rules.match_length - g.rules.rush_time else Style.INK)
	for team in 2:
		_hp[team].text = str(points(g.decks[team]))
		_show_bonds(g, team)
		_bonds[team].position = Vector2(8, 58)
		_bonds[team].size = Vector2(size.x - 16, 22)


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
		if not level:
			continue
		var chip := Style.label("%s %d%s" % [g.rules.bonds[tribe]["name"], g.bonds[team][tribe], " 2단계" if level > 1 else ""], 12)
		var look := Style.box(Shapes.TRIBE_DARK[tribe], 9, Shapes.TEAM[team], 1)
		look.content_margin_left = 7
		look.content_margin_right = 7
		look.content_margin_top = 2
		look.content_margin_bottom = 2
		chip.add_theme_stylebox_override("normal", look)
		_bonds[team].add_child(chip)
