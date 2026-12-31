class_name RulesView
extends ColorRect
## The rules before the first lesson, one at a time: a small table from above on which each thing is shown again and again.

signal done

const ROUND := 5.0 ## seconds for showing one thing
const WIDE := 400.0
const SWIPE := 45.0 ## a finger that moves so far sideways turns the page
const HIGH := 400.0 ## of the small table
const CARD := Vector2(78, 107)
const UNIT := "paladin"
const LAND := "land_forest"
const SPOTS: Array[Vector2] = [Vector2(112, 330), Vector2(200, 264), Vector2.ZERO, Vector2(200, 180), Vector2.ZERO, Vector2(200, 96), Vector2(288, 30)] ## as on the map of the lessons: 0 our castle, 1, 3 and 5 the lands, 6 the other castle
const LANDS := {1: LAND, 3: "land_crystal", 5: "land_canyon"}
const TILE := Vector2(236, 76)
const EMPTY := -1
const FREE := 2 ## a land without an owner
const PAGES: Array[Array] = [
	["상대 성을 부수면 이깁니다", "아래가 우리 성, 위가 상대 성입니다. 시간이 다 되면 땅이 더 많은 쪽이 이깁니다."],
	["먼저 땅을 깝니다", "땅 카드를 빈 자리에 끌어 놓으세요. 유닛은 우리 땅에만 부를 수 있습니다."],
	["마나가 차야 카드를 냅니다", "파란 마나는 시간이 지나면 저절로 찹니다. 카드 왼쪽 위의 숫자만큼 차면 유닛을 부를 수 있습니다."],
	["땅을 빼앗고 지킵니다", "유닛이 상대 땅에 3초 서 있으면 우리 땅이 됩니다. 적이 우리 땅에 오면 유닛을 보내 막으세요."],
]

var at: int
var next: GoldButton
var _rules: Rules
var _faces: CardFaces
var _t: float
var _from := Vector2.INF ## where the finger came down
var _pull := 0.0 ## how far the page is drawn aside
var _origin: Vector2
var _pictures: Dictionary[String, Texture2D] = {}


func _init(rules: Rules, faces: CardFaces) -> void:
	_rules = rules
	_faces = faces
	color = Color(Color("0b0d12"), 0.93)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	z_index = 110 # over the raised cards of the hand
	next = GoldButton.new("다음", "", on)
	add_child(next)
	resized.connect(_place)


func open() -> void:
	at = 0
	_pull = 0
	_from = Vector2.INF
	_turn()
	visible = true


## To the next rule, or into the lesson
func on() -> void:
	Sound.play("tap")
	if at + 1 < PAGES.size():
		at += 1
		_turn()
	else:
		done.emit()


## On or back by one as with the leaf of a book
func turn(way: int) -> void:
	if way < 0 and at == 0:
		return
	_pull = signf(way) * size.x * 0.6 # the next one comes from the side
	if way > 0:
		on()
	else:
		Sound.play("tap")
		at -= 1
		_turn()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_from = e.position
		elif _from.is_finite():
			var way: Vector2 = e.position - _from
			_from = Vector2.INF
			if absf(way.x) > SWIPE and absf(way.x) > absf(way.y):
				turn(-1 if way.x > 0 else 1)
	elif e is InputEventMouseMotion and _from.is_finite():
		_pull = e.position.x - _from.x


func _turn() -> void:
	_t = 0
	next.say("다음" if at + 1 < PAGES.size() else "직접 해 보기")
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_pictures.clear()


func _place() -> void:
	var whole := 30 + 70 + HIGH + 100 + 70
	var top := maxf(ScreenFit.top, (size.y - whole) / 2)
	_origin = Vector2((size.x - WIDE) / 2, top + 88)
	Page.lay(next, Rect2(size.x / 2 - 120, _origin.y + HIGH + 104, 240, 62))


func _process(dt: float) -> void:
	if is_visible_in_tree():
		run(dt)


func run(dt: float) -> void:
	_t += dt
	if not _from.is_finite():
		_pull *= exp(-14 * dt)
	queue_redraw()


# ---- the small table

func _draw() -> void:
	Goth.light(self, _origin + Vector2(WIDE, HIGH) / 2, 330, 0.28)
	var mid := size.x / 2
	for i in PAGES.size():
		draw_circle(Vector2(mid + (i - 1.5) * 20, _origin.y - 72), 5, Goth.LIGHT if i == at else Color(1, 1, 1, 0.25), true, -1, true)
	draw_set_transform(Vector2(_pull, 0))
	var title: String = PAGES[at][0]
	Goth.serif(self, Words.of(title), Vector2(mid, _origin.y - 34), Style.fit(title, 28, size.x - 30, Goth.SERIF))
	draw_style_box(Style.box(Color("171b26"), 18, Color("6b5523"), 2), Rect2(_origin, Vector2(WIDE, HIGH)))
	var t := fposmod(_t, ROUND) / ROUND
	match at:
		0: _show_goal(t)
		1: _show_land(t)
		2: _show_unit(t)
		3: _show_take(t)
	var lines := Coach._fold(Words.of(PAGES[at][1]), 17, minf(size.x - 40, 410))
	for i in lines.size():
		Style.write(self, lines[i], Vector2(mid, _origin.y + HIGH + 26 + i * 24), 17, Style.CREAM, 0.5)


func _show_goal(t: float) -> void:
	_board(0, 0, 1)
	var way: Array[Vector2] = [_spot(0), _spot(1), _spot(3), _spot(5), _spot(6)]
	var go := smoothstep(0.08, 0.62, t)
	var hit := t > 0.64
	_castles(0, 1 - 0.9 * smoothstep(0.64, 0.85, t), sin(t * 190) * 4 if hit and t < 0.85 else 0.0)
	for i in 29: # dot by dot from castle to castle
		draw_circle(_along(way, i / 28.0), 3, Goth.LIGHT if i / 28.0 <= go else Color(1, 1, 1, 0.35), true, -1, true)
	_unit(UNIT, _along(way, go * 0.86), 0)


func _show_land(t: float) -> void:
	var down := smoothstep(0.15, 0.5, t)
	var lies := t > 0.52
	_board(0 if lies else EMPTY, FREE, 1)
	_castles()
	if lies:
		var k := smoothstep(0.52, 0.72, t)
		draw_style_box(Style.box(Color.TRANSPARENT, 12, Color(Style.MINT, 1 - k), 4), _tile(1).grow(4 + 16 * k))
		_word("우리 땅!", _spot(1), Style.MINT)
	else:
		var p := Vector2(_origin.x + WIDE / 2, _origin.y + HIGH - 40).lerp(_spot(1), down)
		_card(LAND, p, lerpf(1.0, 0.62, down))
		_finger(p + Vector2(8, 16))


func _show_unit(t: float) -> void:
	_board(0, FREE, 1)
	_castles()
	var cost: int = _rules.cards[UNIT].cost
	var full := smoothstep(0, 0.32, t) * cost
	var r := Rect2(_origin.x + 20, _origin.y + HIGH - 32, WIDE - 40, 20)
	var paid := t > 0.62
	Goth.light(self, r.get_center(), 190, 0.0 if paid else 0.3 + 0.2 * sin(_t * 6), Style.SKY)
	Style.icon(self, "mana", r.position + Vector2(4, 10), 28, Style.SKY)
	for i in 10:
		var cell := Rect2(r.position.x + 22 + i * (r.size.x - 22) / 10, r.position.y, (r.size.x - 22) / 10 - 4, r.size.y)
		draw_style_box(Style.box(ManaBar.BLUE.lerp(Color.WHITE, clampf(1 - absf(full - i - 0.5), 0, 1) * 0.6) if i < full and not paid else Color(1, 1, 1, 0.16), 5), cell)
	if not paid:
		var down := smoothstep(0.38, 0.6, t)
		var p := Vector2(_origin.x + WIDE / 2 - 10, _origin.y + HIGH - 100).lerp(_spot(1), down)
		_card(UNIT, p, lerpf(1.15, 0.6, down))
		if t > 0.33:
			_finger(p + Vector2(8, 16))
		else: # the number that is meant
			draw_arc(p + Vector2(-CARD.x, -CARD.y) * 0.44 * 1.15, 15 + 3 * sin(_t * 7), 0, TAU, 32, Goth.LIGHT, 3, true)
	else:
		_unit(UNIT, _spot(1).lerp(_spot(3), smoothstep(0.7, 0.95, t)), 0)


func _show_take(t: float) -> void:
	var ours := t > 0.72
	_board(0, 0, 0 if ours else 1)
	_castles()
	var go := smoothstep(0.02, 0.24, t)
	_unit(UNIT, _spot(3).lerp(_spot(5), go), 0)
	var hold := clampf((t - 0.26) / 0.46, 0, 1)
	if hold > 0 and not ours:
		draw_arc(_spot(5), 38, -PI / 2, -PI / 2 + TAU * hold, 48, Style.MINT, 6, true)
		_word(str(3 - floori(hold * 2.99)), _spot(5) + Vector2(-54, 0), Color.WHITE)
	if ours:
		var k := smoothstep(0.72, 0.9, t)
		draw_style_box(Style.box(Color.TRANSPARENT, 12, Color(Style.MINT, 1 - k), 4), _tile(5).grow(4 + 16 * k))
		_word("우리 땅!", _spot(5) + Vector2(0, 46), Style.MINT)


# ---- its parts

func _spot(n: int) -> Vector2:
	return _origin + SPOTS[n]


func _tile(n: int) -> Rect2:
	return Rect2(_spot(n) - TILE / 2, TILE)


func _picture(what: String) -> Texture2D:
	if not _pictures.has(what):
		_pictures[what] = load(what) if ResourceLoader.exists(what) else null
	return _pictures[what]


## Whose our land, the middle and their land are: 0 ours, 1 theirs, FREE or EMPTY
func _board(near: int, middle: int, far: int) -> void:
	for n: int in LANDS:
		var r := _tile(n)
		var who: int = {1: near, 3: middle, 5: far}[n]
		if who == EMPTY:
			draw_style_box(Style.box(Color(1, 1, 1, 0.05), 12, Color(1, 1, 1, 0.3), 2), r)
			continue
		var t := _picture("res://art/cards/%s.jpg" % LANDS[n])
		if t:
			Style.picture(self, t, r, 12)
		draw_style_box(Style.box(Color.TRANSPARENT, 12, [Style.MINT, Style.CORAL, Color(1, 1, 1, 0.45)][who], 4), r)


func _castles(ours: float = 1, theirs: float = 1, shake: float = 0) -> void:
	for i in 2:
		var c := _spot([0, 6][i]) + Vector2(shake * i, 0)
		var r := Rect2(c - Vector2(46, 28), Vector2(92, 56))
		var t := _picture("res://art/castle/%s/card.webp" % ["human", "goblin"][i])
		if t:
			Style.picture(self, t, r, 10, Color.WHITE, 1.15, Vector2(0.5, 0.35))
		draw_style_box(Style.box(Color.TRANSPARENT, 10, [Style.MINT, Style.CORAL][i], 3), r)
		var bar := Rect2(r.position.x + 8, r.end.y - 11, r.size.x - 16, 5)
		draw_style_box(Style.box(Color(Style.COAL, 0.8), 4), bar.grow(2))
		draw_style_box(Style.box([Style.MINT, Style.CORAL][i], 3), Rect2(bar.position, Vector2(bar.size.x * [ours, theirs][i], 5)))
		var side := 1 if i == 0 else -1
		Style.write(self, ["우리 성", "상대 성"][i], c + Vector2(side * 56, 0), 16, [Style.MINT, Style.CORAL][i], 0.0 if i == 0 else 1.0, 1)


func _unit(card: String, p: Vector2, who: int) -> void:
	var t := CardFaces.portrait(card)
	if t:
		LobbyHead.round_picture(self, t, p, 25, [Style.MINT, Style.CORAL][who])
	else:
		draw_circle(p, 25, [Style.MINT, Style.CORAL][who], true, -1, true)


func _card(card: String, mid: Vector2, k: float) -> void:
	var t := _faces.face(card)
	if t:
		draw_texture_rect(t, Rect2(mid - CARD * k / 2, CARD * k), false)


func _word(text: String, at_: Vector2, color_: Color) -> void:
	Style.write(self, text, at_, 22, color_, 0.5, 1)


func _finger(p: Vector2) -> void:
	draw_circle(p, 22, Color(1, 1, 1, 0.26), true, -1, true)
	draw_circle(p, 12, Color(1, 1, 1, 0.94), true, -1, true)


func _along(way: Array[Vector2], k: float) -> Vector2:
	var i := mini(floori(k * (way.size() - 1)), way.size() - 2)
	return way[i].lerp(way[i + 1], k * (way.size() - 1) - i)
