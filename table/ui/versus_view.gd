class_name VersusView
extends Page
## The opponent above, our knight below, and between them the choice of whom to fight with which deck.

const LEVELS: Array[String] = ["쉬움", "보통", "어려움"]
const SHADES := {"goblin": Color("4a1504"), "elf": Color("1c1147"), "dark": Color("4a0508")} ## behind the words over each of them
const TEAL := Color("04302f")
const LOW := 52.0 ## the knight stands so much below the line, so that the letters do not hide the eyes
var _choice: Choice
var _rules: Rules
var _on: GoldButton
var _back: RoundButton
var _left: RoundButton
var _right: RoundButton
var _deck: Button
var _row := Style.bare(func() -> void: go.emit("deck"))
var _before: String ## who leaves
var _faces: Dictionary[String, Texture2D] = {} ## of the cards in the row, only while the page is seen
var _side := 1.0 ## where the next one comes from
var _t := 1.0


func _init(choice: Choice, rules: Rules) -> void:
	super()
	_choice = choice
	_rules = rules
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back = RoundButton.new("left", "", func() -> void: go.emit("lobby"), 48)
	_left = RoundButton.new("left", "", _turn.bind(-1), 54)
	_right = RoundButton.new("right", "", _turn.bind(1), 54)
	_deck = Style.bare(func() -> void: go.emit("deck"))
	_deck.draw.connect(func() -> void:
		Goth.plate(_deck, Rect2(Vector2.ZERO, _deck.size), Color("1c4a39"), Color("0a1d18"), 0.15 if _deck.is_pressed() else 0.0)
		Style.write(_deck, "덱 바꾸기", _deck.size / 2, Style.fit("덱 바꾸기", 15, _deck.size.x - 28), Style.CREAM))
	_on = GoldButton.new("대결 시작", "swords", func() -> void: go.emit("match"))
	for c: Control in [_row, _back, _left, _right, _deck, _on]:
		add_child(c)
	choice.changed.connect(queue_redraw)


func _place() -> void:
	var at := ScreenFit.column(size.x, 20)
	_back.put(Vector2(at.x + 14, ScreenFit.top + 6))
	_left.put(Vector2(at.x + 22, ScreenFit.top + 92))
	_right.put(Vector2(at.x + at.y - 22, ScreenFit.top + 92))
	lay(_deck, Rect2(at.x + at.y - 122, size.y - 228 - at.y * 0.155, 126, 42))
	var high := at.y * 0.155
	lay(_row, Rect2(at.x, size.y - 172 - high, at.y, high))
	lay(_on, Rect2(size.x / 2 - 200, size.y - 136, 400, 82))


func _turn(by: int) -> void:
	_before = _choice.foe()
	_side = by
	_t = 0
	_choice.take_table(_choice.table + by)


func _process(dt: float) -> void:
	if _t < 1 and is_visible_in_tree():
		_t = minf(_t + dt * 3.4, 1)
		queue_redraw()


func _draw() -> void:
	var k := 1 - pow(1 - _t, 3)
	var foe := _choice.foe()
	var up := minf(0, (size.y - 956) * 0.25) # on a short screen the face moves up with the line
	if _t < 1:
		_paint_foe(_before, -_side * k * size.x, up)
	_paint_foe(foe, _side * (1 - k) * size.x, up)
	var a := Vector2(0, size.y * 0.28)
	var b := Vector2(size.x, size.y * 0.515)
	var knight := art("knight")
	var foot := a.y + LOW + size.x * knight.get_height() / knight.get_width()
	draw_rect(Rect2(0, foot - 60, size.x, maxf(0, size.y - foot + 60)), TEAL)
	var points := PackedVector2Array([a, b, Vector2(size.x, foot), Vector2(0, foot)])
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(Vector2(p.x / size.x, (p.y - a.y - LOW) / (foot - a.y - LOW)))
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, knight)
	for line: Array in [[26, 0.16], [14, 0.35], [6, 1.0]]:
		draw_line(a - Vector2(20, 10.7 * size.y / 956), b + Vector2(20, 10.7 * size.y / 956), Color("fff1c9", line[1]), line[0], true)
	Style.fade(self, Rect2(0, size.y - 380, size.x, 200), Color(TEAL, 0), Color(TEAL, 0.9))
	Style.fade(self, Rect2(0, size.y - 180, size.x, 181), Color(TEAL, 0.9), Color("021a1b"))
	var shade: Color = SHADES[foe]
	var y := maxf(208, size.y * 0.222)
	_word(_rules.tribes[foe], Vector2(ScreenFit.column(size.x, 20).x, y), 32, shade)
	_word("%s · %s" % [Words.of(_rules.tables[_choice.table]["name"]), Words.of(LEVELS[_choice.table])], Vector2(ScreenFit.column(size.x, 21).x, y + 30), 16, shade)
	draw_set_transform_matrix(Transform2D(Vector2(1, -0.06), Vector2(-0.2, 1), (a + b) / 2 + Vector2(0, -2)))
	Style.title(self, "VS", Vector2.ZERO, 54, 0, Color("33190a"), 15, 4)
	draw_set_transform(Vector2.ZERO)
	var at := ScreenFit.column(size.x, 20)
	_word(_choice.deck_name() if _choice.deck == Choice.OWN else Words.of("내 덱: %s") % Words.of(_choice.deck_name()), Vector2(at.x, size.y - 256), 23, TEAL)
	var wide := (at.y - 7 * 7) / 8
	var cards := _choice.hand()
	for i in _rules.hand:
		var picture: Texture2D = _face(cards[i]) if cards else FanView.BACK
		CardCell.frame(self, picture, Rect2(at.x + i * (wide + 7), size.y - 222, wide, wide * 1.4), 7)


func _face(card: String) -> Texture2D:
	if not _faces.has(card):
		_faces[card] = CardCell.picture_of(_rules.cards[card])
	return _faces[card]


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_faces.clear()


func _paint_foe(who: String, x: float, up: float) -> void:
	var t: Texture2D = art("foe_" + who)
	draw_texture_rect(t, Rect2(x, up, size.x, size.x * t.get_height() / t.get_width()), false)


func _word(text: String, at: Vector2, px: int, edge: Color) -> void:
	text = Words.of(text)
	draw_string_outline(Style.BOLD, at + Vector2(0, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9 if px > 20 else 6, Color(edge, 0.85))
	Style.write(self, text, at, px, Style.CREAM, 0)
