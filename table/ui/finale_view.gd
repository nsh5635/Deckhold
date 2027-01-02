class_name FinaleView
extends Control
## The words over the last scene: a great title, how it was decided, and the two ways on.

const TITLES: Array[String] = ["승리", "패배", "무승부"]
const PX := 104
const TOP := 176.0 ## the foot of the letters
const WIDE_TOP := 108.0
var _fight: FightView
var _scene := LastScene.new()
var _words := Control.new()
var _metal := ShaderMaterial.new()
var _fill := Control.new()
var _buttons := VBoxContainer.new()
var double: GoldButton ## an advertisement for twice the gold
var _again: Button
var _menu: Button
var _t: float ## seconds since the winners came
var _title: String
var _how: String
var _small: String
var _tips: Array[String] = [] ## after a lost match: what would have helped
var _got: Array[Array] = [] ## what the match brought: a sign, a number and its name
var _up: String
var _give := Callable() ## hands out the gold that an advertisement adds
var _more := 0


func _init(fight: FightView, again: Callable, menu: Callable) -> void:
	_fight = fight
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	add_child(_scene)
	_words.set_anchors_preset(PRESET_FULL_RECT)
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_words.draw.connect(_draw_words)
	add_child(_words)
	_metal.shader = preload("res://shaders/title.gdshader")
	_metal.set_shader_parameter("tall", float(PX))
	_fill.material = _metal
	_fill.mouse_filter = MOUSE_FILTER_IGNORE
	_fill.draw.connect(func() -> void:
		_fill.draw_string(Style.BOLD, Vector2(0, PX * 0.86), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX))
	add_child(_fill)
	_buttons.add_theme_constant_override("separation", 10)
	double = GoldButton.new("광고 보고 금화 두 배", "play", func() -> void: Ads.play(_doubled))
	double.custom_minimum_size.y = 62
	double.visible = false
	_buttons.add_child(double)
	_again = Style.button("한 판 더", again, true, 58)
	_buttons.add_child(_again)
	_menu = Style.button("로비로 돌아가기", menu)
	_buttons.add_child(_menu)
	add_child(_buttons)


## Called while the last blow still falls
func open() -> void:
	var g := _fight.game
	_title = Words.of(TITLES[g.winner])
	var lands := Words.of("땅 %d 대 %d") % [g.count(0), g.count(1)]
	match g.why:
		"deck":
			_how = ["상대 성을 무너뜨렸습니다", "우리 성이 무너졌습니다", "두 성이 함께 무너졌습니다"][g.winner]
		"lands":
			_how = Words.of("연장 끝에 ") + lands if g.extra else Words.of("2분 종료, ") + lands
		_:
			_how = "땅이 같아 성 체력으로 정했습니다" if g.winner < 2 else "땅도 성 체력도 같습니다"
	_small = Words.of("%s   성 체력 %d 대 %d   시간 %s") % [lands, TopBar.points(g.decks[0]), TopBar.points(g.decks[1]), TopBar.clock(g.tick)]
	_tips.clear()
	if g.winner == 1:
		for q: Array in _fight.why.tell(g):
			_tips.append(Words.of(q[0]) % q[1] if q[1] >= 0 else Words.of(q[0]))
	_metal.set_shader_parameter("high", [Color("ffffff"), Color("ffffff"), Color("ffffff")][g.winner])
	_metal.set_shader_parameter("low", [Color("ffdc96"), Color("b9bccb"), Color("c9ccd8")][g.winner])
	_t = -1
	_scene.visible = false
	double.visible = false
	_again.text = "한 판 더"
	_menu.visible = true
	visible = true
	run()


## After a lesson: the only way is on, unless the player knows the game already
func teach(on: String, free: bool) -> void:
	_again.text = on
	_menu.visible = free


## What the match brought, from Profile.settle
func bring(got: Dictionary[String, int], level: int) -> void:
	_got.clear()
	for q: Array in [["exp", "exp", "경험치"], ["coin", "gold", "금화"], ["gem", "gems", "보석"], ["dust", "dust", "페어리 가루"], ["cup", "trophies", "트로피"]]:
		if got.get(q[1], 0):
			_got.append([q[0], got[q[1]], q[2]])
	_up = Words.of("레벨 %d 달성") % level + " · " + Words.of("보상이 기다립니다") if got["levels"] else ""


## Offers twice the gold for an advertisement, once; give(gold) hands it out. The gold itself is already there
func offer(gold: int, give: Callable) -> void:
	_give = give
	_more = Ads.more(gold)
	double.visible = _more > 0 and Ads.ready()
	double.note = "+%s" % Profile.number(_more)


func _doubled(seen: bool) -> void:
	if not seen or not double.visible:
		return
	double.visible = false
	_give.call(_more)
	for q in _got:
		if q[0] == "coin":
			q[1] += _more
	_up = Words.of("금화가 두 배가 되었습니다")
	Sound.play("coin")


## The middle of the words and how wide they may be: a wide match has those who are seen beside them
func _mid() -> float:
	return size.x * 0.25 if ScreenFit.wide else size.x / 2


func _room() -> float:
	return size.x * 0.47 if ScreenFit.wide else size.x


func _foot() -> float:
	return WIDE_TOP if ScreenFit.wide else TOP


func close() -> void:
	visible = false
	_fight.camera.resting = false


func run() -> void:
	if not visible or not _fight.finale:
		return
	_t = _fight.finale.t - Finale.TURN
	var won := _fight.game.winner == 0
	if _t >= 0: # the table rests while the pictures play
		if not _scene.visible:
			_scene.open(_fight.game)
			Sound.tune(["win", "lose", ""][_fight.game.winner])
			_scene.visible = true
			_fight.camera.resting = true
		_scene.run(_t)
	var late := _t - (LastScene.BREAK if _fight.game.winner == 1 else 0.4) # the words wait for the pictures
	_buttons.visible = late > 1.1
	var extra := 72.0 if double.visible else 0.0
	_buttons.size = Vector2(minf(340, _room() - 60), 0)
	var rise := 1 - pow(1 - clampf((late - 1.1) / 0.45, 0, 1), 3)
	_buttons.position = Vector2(_mid() - _buttons.size.x / 2, size.y - (148 if ScreenFit.wide else 170) - extra + (1 - rise) * (190 + extra))
	var w := Style.BOLD.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
	var k := clampf((late - 0.15) / 0.34, 0, 1)
	var room := minf(1, (_room() - 50) / w) # a long word is drawn smaller
	var big := room * lerpf(2.6, 1.0, 1 - pow(1 - k, 3)) if won else room # strikes like a stamp; a lost one sinks down
	var drop := 0.0 if won else -170 * pow(1 - k, 2)
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 7 * maxf(0, 1 - absf(late - 0.52) / 0.16)
	_fill.visible = k > 0
	_fill.modulate.a = k
	_fill.scale = Vector2.ONE * big
	_fill.position = Vector2(_mid() - w * big / 2, _foot() - PX * 0.86 * (0.6 + 0.4 * big) + drop) + shake
	_metal.set_shader_parameter("gleam", fmod(maxf(0, late - 0.7) * 260, 900.0) - 60 if late > 0.7 else -200.0)
	_fill.queue_redraw()
	_words.queue_redraw()


func _draw_words() -> void:
	var won := _fight.game.winner == 0
	var late := _t - (LastScene.BREAK if _fight.game.winner == 1 else 0.4)
	if late > 0:
		_draw_dark(smoothstep(0, 0.6, late) * (0.45 if won else 0.8))
	if _fill.visible: # the rim of the letters
		_words.draw_set_transform(_fill.position, 0, _fill.scale)
		var at := Vector2(0, PX * 0.86)
		_words.draw_string_outline(Style.BOLD, at + Vector2(0, 6), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 30, Color(Style.COAL, 0.28 * _fill.modulate.a))
		_words.draw_string_outline(Style.BOLD, at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 12, Color(Style.COAL, 0.4 * _fill.modulate.a))
		_words.draw_set_transform(Vector2.ZERO)
	var open_ := 1 - pow(1 - clampf((late - 0.6) / 0.35, 0, 1), 3)
	if open_ > 0:
		_line(_how, 21, _foot() + 34, Color(1, 1, 1, open_))
		_line(_small, 14, _foot() + 64, Color(1, 1, 1, 0.75 * open_))
		_draw_got(_foot() + 118, open_)
		if _tips:
			_draw_tips(_foot() + 118 + (80 if _up else 46), open_)
	var cover := smoothstep(-0.28, -0.04, _t) * smoothstep(0.45, 0.02, _t) # the picture changes behind it
	if cover > 0:
		_words.draw_rect(Rect2(Vector2.ZERO, size), Color(Color("fff4d4") if won else Color("0a0610"), cover))


## Why it was lost
func _draw_tips(y: float, k: float) -> void:
	var room := minf(_room() - 32, 400)
	var rows: Array[PackedStringArray] = []
	var high := 46.0
	for t in _tips:
		rows.append(Coach._fold(t, 17, room - 62))
		high += 23 * rows[-1].size() + 10
	var box := Rect2(_mid() - room / 2, y, room, high)
	_words.draw_style_box(Style.box(Color(Style.COAL, 0.88 * k), 16, Color(Style.SAND, 0.9 * k), 2), box)
	Style.write(_words, "왜 졌을까요?", Vector2(box.get_center().x, y + 24), 20, Color(Style.SAND, k), 0.5)
	y += 54
	for i in rows.size():
		_words.draw_circle(Vector2(box.position.x + 28, y + 1), 11, Color(Style.SAND, k), true, -1, true)
		Style.write(_words, str(i + 1), Vector2(box.position.x + 28, y + 1), 15, Color(Style.COAL, k), 0.5)
		for row in rows[i]:
			Style.write(_words, row, Vector2(box.position.x + 48, y), 17, Color(1, 1, 1, k), 0)
			y += 23
		y += 10


func _draw_got(y: float, k: float) -> void:
	const PX_ := 19
	var texts := _got.map(func(q: Array) -> String: return ("+" if q[1] > 0 else "") + Profile.number(q[1]))
	var wide: Array[float] = []
	var all := 0.0
	for i in _got.size():
		wide.append(maxf(30 + Style.wide(texts[i], PX_), Style.wide(_got[i][2], 13)) + 22)
		all += wide[i]
	var fit := minf(1, (_room() - 24) / (all + 12)) # four long words on a narrow phone
	_words.draw_set_transform(Vector2(_mid(), y), 0, Vector2.ONE * fit)
	_words.draw_style_box(Style.box(Color(Style.COAL, 0.66 * k), 18, Color(Goth.GILT, 0.5 * k), 1), Rect2(-all / 2 - 6, -29, all + 12, 58))
	var x := -all / 2
	for i in _got.size():
		var mid := x + wide[i] / 2
		var left := mid - (30 + Style.wide(texts[i], PX_)) / 2
		if _got[i][0] == "exp":
			Goth.gem_of_level(_words, Vector2(left + 12, -9), 12, k)
		elif _got[i][0] == "dust":
			DustBox.heap(_words, Vector2(left + 12, -9), 12)
		else:
			Style.icon(_words, _got[i][0], Vector2(left + 12, -9), 24, Color(Style.SAND if _got[i][0] == "cup" else Color.WHITE, k))
		Style.write(_words, texts[i], Vector2(left + 30, -9), PX_, Color(Style.CREAM if _got[i][1] > 0 else Style.CORAL, k), 0)
		Style.write(_words, _got[i][2], Vector2(mid, 16), 13, Color(Style.SAND, 0.9 * k))
		x += wide[i]
	_words.draw_set_transform(Vector2.ZERO)
	if _up:
		_line(_up, 17, y + 48, Color(Style.SAND, k))


## The words stand on a darker sky
func _draw_dark(k: float) -> void:
	var ink := Style.COAL
	_words.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 320), Vector2(0, 320)]),
		PackedColorArray([Color(ink, k), Color(ink, k), Color(ink, 0), Color(ink, 0)]))
	_words.draw_polygon(PackedVector2Array([Vector2(0, size.y - 300), Vector2(size.x, size.y - 300), size, Vector2(0, size.y)]),
		PackedColorArray([Color(ink, 0), Color(ink, 0), Color(ink, minf(1, k * 1.6)), Color(ink, minf(1, k * 1.6))]))


func _line(text: String, px: int, y: float, color: Color) -> void:
	text = Words.of(text)
	var w := Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > _room() - (30 if ScreenFit.wide else 100) and px > 10:
		px -= 1
		w = Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	Style.write(_words, text, Vector2(_mid(), y), px, color, 0.5, 0.8)
