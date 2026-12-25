class_name VersusView
extends Page
## The opponent above, our knight below, and between them the choice of whom to fight with which deck.

const LEVELS: Array[String] = ["쉬움", "보통", "어려움"]
const KNIGHT := preload("res://art/ui/knight.jpg")
const FOES := {"goblin": preload("res://art/ui/foe_goblin.jpg"), "elf": preload("res://art/ui/foe_elf.jpg"), "dark": preload("res://art/ui/foe_dark.jpg")}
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
var _side := 1.0 ## where the next one comes from
var _t := 1.0


func _init(choice: Choice, rules: Rules) -> void:
	super()
	_choice = choice
	_rules = rules
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dark := Color(0.1, 0.02, 0.05, 0.6)
	_back = RoundButton.new("left", "", func() -> void: go.emit("lobby"), Color(0, 0, 0, 0), Color(0, 0, 0, 0))
	_left = RoundButton.new("left", "", _turn.bind(-1), dark, Style.CREAM)
	_right = RoundButton.new("right", "", _turn.bind(1), dark, Style.CREAM)
	_deck = Style.button("덱 바꾸기", func() -> void: go.emit("deck"))
	_deck.add_theme_font_size_override("font_size", 15)
	for state: String in ["normal", "hover", "pressed"]:
		_deck.add_theme_stylebox_override(state, Style.box(Color(TEAL, 0.95 if state == "pressed" else 0.7), 12, Style.MINT, 2))
	_on = GoldButton.new("대결 시작", "swords", func() -> void: go.emit("match"))
	for c: Control in [_row, _back, _left, _right, _deck, _on]:
		add_child(c)
	choice.changed.connect(queue_redraw)


func _place() -> void:
	_back.put(Vector2(34, 62))
	_left.put(Vector2(42, 148))
	_right.put(Vector2(size.x - 42, 148))
	lay(_deck, Rect2(size.x - 120, size.y - 276, 100, 40))
	lay(_row, Rect2(20, size.y - 222, size.x - 40, 62))
	lay(_on, Rect2(20, size.y - 136, size.x - 40, 78))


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
	var foot := a.y + LOW + size.x * KNIGHT.get_height() / KNIGHT.get_width()
	draw_rect(Rect2(0, foot - 60, size.x, maxf(0, size.y - foot + 60)), TEAL)
	var points := PackedVector2Array([a, b, Vector2(size.x, foot), Vector2(0, foot)])
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(Vector2(p.x / size.x, (p.y - a.y - LOW) / (foot - a.y - LOW)))
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, KNIGHT)
	for line: Array in [[26, 0.16], [14, 0.35], [6, 1.0]]:
		draw_line(a - Vector2(20, 10.7 * size.y / 956), b + Vector2(20, 10.7 * size.y / 956), Color("fff1c9", line[1]), line[0], true)
	Style.fade(self, Rect2(0, size.y - 380, size.x, 200), Color(TEAL, 0), Color(TEAL, 0.9))
	Style.fade(self, Rect2(0, size.y - 180, size.x, 181), Color(TEAL, 0.9), Color("021a1b"))
	var shade: Color = SHADES[foe]
	var y := maxf(208, size.y * 0.222)
	_word(_rules.tribes[foe], Vector2(20, y), 32, shade)
	_word("%s, %s" % [_rules.tables[_choice.table]["name"], LEVELS[_choice.table]], Vector2(21, y + 30), 16, shade)
	draw_set_transform_matrix(Transform2D(Vector2(1, -0.06), Vector2(-0.2, 1), (a + b) / 2 + Vector2(0, -2)))
	Style.title(self, "VS", Vector2.ZERO, 54, 0, Color("33190a"), 15, 4)
	draw_set_transform(Vector2.ZERO)
	_word("내 덱: %s" % _choice.deck_name(), Vector2(20, size.y - 256), 23, TEAL)
	var wide := (size.x - 40 - 7 * 7) / 8
	var cards := _choice.hand()
	for i in _rules.hand:
		var picture: Texture2D = CardCell.picture_of(_rules.cards[cards[i]]) if cards else LobbyView.BACK
		CardCell.frame(self, picture, Rect2(20 + i * (wide + 7), size.y - 222, wide, 60), 7)


func _paint_foe(who: String, x: float, up: float) -> void:
	var t: Texture2D = FOES[who]
	draw_texture_rect(t, Rect2(x, up, size.x, size.x * t.get_height() / t.get_width()), false)


func _word(text: String, at: Vector2, px: int, edge: Color) -> void:
	draw_string_outline(Style.BOLD, at + Vector2(0, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9 if px > 20 else 6, Color(edge, 0.85))
	Style.write(self, text, at, px, Style.CREAM, 0)
