class_name TopBar
extends Control
## Clock, deck health, gathered tribes, and the banner that tells of great events.

signal stop_pressed
signal eye_pressed
signal auto_pressed

const HIGH := 104.0
const PLATE := Vector2(126, 46)
var _fight: FightView
var _shown: Array[float] = [1.0, 1.0] ## how full the health bars look
var _hurt: Array[float] = [0.0, 0.0]
var _bonds: Array[HBoxContainer] = [HBoxContainer.new(), HBoxContainer.new()]
var _bond_key: Array[String] = ["", ""]
var _pause := IconButton.new("pause", stop_pressed.emit)
var _eye := IconButton.new("eye", eye_pressed.emit)
var _auto := IconButton.new("auto", auto_pressed.emit, 60, "자동")
var _banner := Banner.new()
var _alarm: float ## how red the edge of the screen is


func _init(fight: FightView) -> void:
	_fight = fight
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	for team in 2:
		_bonds[team].add_theme_constant_override("separation", 4)
		_bonds[team].mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_bonds[team])
	_bonds[1].alignment = BoxContainer.ALIGNMENT_END
	for c: Control in [_banner, _pause, _eye, _auto]:
		add_child(c)


func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, HIGH), Vector2(0, HIGH)]),
		PackedColorArray([Color("140b1a", 0.92), Color("140b1a", 0.92), Color("140b1a", 0), Color("140b1a", 0)]))
	if _alarm > 0.01: # a land is being taken: the edge of the table glows red
		var end := size.y - HandView.HIGH
		var red := Color("ff2a10", _alarm * 0.55)
		var none := Color("ff2a10", 0)
		for side: Array in [[Vector2(0, 0), Vector2(0, end), Vector2(46, end), Vector2(46, 0)], [Vector2(size.x, 0), Vector2(size.x, end), Vector2(size.x - 46, end), Vector2(size.x - 46, 0)],
				[Vector2(0, end), Vector2(size.x, end), Vector2(size.x, end - 46), Vector2(0, end - 46)]]:
			draw_polygon(PackedVector2Array(side), PackedColorArray([red, red, none, none]))
	if not _fight.game:
		return
	var mid := size.x / 2
	_plate(0, Rect2(mid - 38 - PLATE.x, 10, PLATE.x, PLATE.y))
	_plate(1, Rect2(mid + 38, 10, PLATE.x, PLATE.y))
	_draw_clock(Vector2(mid, 35))


## One side: its crown, its name, how much its castle still stands
func _plate(team: int, r: Rect2) -> void:
	var d := _fight.game.decks[team]
	var c := Shapes.TEAM[team]
	var shake := Vector2(randf_range(-2, 2), randf_range(-2, 2)) * _hurt[team]
	r.position += shake
	draw_style_box(Style.frame(c.darkened(0.72), 9), r)
	var bar := Rect2(r.position + Vector2(8, 25), Vector2(r.size.x - 16, 13))
	draw_style_box(Style.box(Color("0c0610"), 6), bar.grow(1.5))
	var part := clampf(_shown[team], 0, 1)
	if part > 0.03:
		var full := Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y))
		if team == 0: # both run dry toward the edges of the screen
			full.position.x = bar.end.x - full.size.x
		draw_style_box(Style.box(c.lerp(Color.WHITE, _hurt[team] * 0.8), 6), full)
		draw_style_box(Style.box(Color(1, 1, 1, 0.28), 3), Rect2(full.position + Vector2(3, 2), Vector2(maxf(0, full.size.x - 6), 3)))
	var word := "우리" if team == 0 else "상대"
	var number := str(points(d))
	var w := Style.BOLD.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var x := r.position.x + 9 if team == 0 else r.end.x - 9 - Style.BOLD.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(Style.BOLD, Vector2(x, r.position.y + 18.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c.lightened(0.55))
	x = r.end.x - 9 - w if team == 0 else r.position.x + 9
	draw_string(Style.BOLD, Vector2(x, r.position.y + 20), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff6dd"))


func _draw_clock(c: Vector2) -> void:
	var g := _fight.game
	var rush := g.tick >= g.rules.match_length - g.rules.rush_time
	var r := 31.0
	draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.4), true, -1, true)
	draw_circle(c, r, Color("6b4a1c"), true, -1, true)
	draw_circle(c, r - 1, Color("f0cd76"), true, -1, true)
	draw_circle(c, r - 4, Color("4a1420") if rush else Color("2a1734"), true, -1, true)
	draw_arc(c, r - 5.5, -PI / 2, -PI / 2 + TAU * maxf(0.001, 1 - g.tick / float(g.rules.match_length)), 48, Style.WARN if rush else Color("7fe0ba"), 3, true)
	var text := clock(g.rules.match_length - g.tick)
	var w := Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(Style.BOLD, c + Vector2(-w / 2, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Style.WARN if rush else Color("fff6dd"))
	for n in range(1, 6): # whose the five lands are
		var l := g.lands[n]
		var p := c + Vector2((n - 3) * 9.5, 13.5 - absf(n - 3) * 1.2)
		var color := Color("56465e") if not l.kind else Color("e9dcc0") if l.owner < 0 else Shapes.TEAM[l.owner]
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4.6), p + Vector2(4, 0), p + Vector2(0, 4.6), p + Vector2(-4, 0)]), color)


func fresh() -> void:
	_banner.hush()
	_shown = [1.0, 1.0]
	_auto.lit = _fight.auto


func set_eye(fighting: bool) -> void:
	_eye.sign_ = "table" if fighting else "eye"


func set_auto(on: bool) -> void:
	_auto.lit = on


func _own_lands() -> int:
	return _fight.game.lands.filter(func(l: Land) -> bool: return l and l.kind and l.owner == 0).size()


func say(team: int, big: String, small: String) -> void:
	_banner.say(team, big, small)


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
	_banner.run(dt, size.x)
	var worst := 0
	for n in range(1, 6):
		worst = maxi(worst, LandsView.danger(g, n))
	_alarm = move_toward(_alarm, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012) if worst == 2 and g.winner < 0 else 0.0, dt * 5)
	_pause.position = Vector2(5, 10)
	_eye.position = Vector2(size.x - 51, 10)
	_auto.position = Vector2(size.x - 70, size.y - HandView.HIGH - 74)
	for team in 2:
		var part := maxf(0, g.decks[team].hp / g.decks[team].max_hp)
		if part < _shown[team] - 0.004:
			_hurt[team] = maxf(_hurt[team], 0.7)
		_shown[team] = move_toward(_shown[team], part, dt * 0.35)
		_hurt[team] = move_toward(_hurt[team], 0, dt * 2.5)
		_show_bonds(g, team)
		_bonds[team].position = Vector2(8, 72)
		_bonds[team].size = Vector2(size.x - 16, 22)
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
