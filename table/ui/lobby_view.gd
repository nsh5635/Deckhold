class_name LobbyView
extends Page
## The hall: the land that will be fought for floats over the table, and the deck lies fanned below it.

const BACK := preload("res://art/card_back.png")
const CARD := Vector2(80, 112)
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _hall: Texture2D
var _on: GoldButton
var _fan := Style.bare(func() -> void: go.emit("deck"))
var _sides: Array[RoundButton] = []


func _init(choice: Choice, rules: Rules, faces: CardFaces) -> void:
	super()
	_choice = choice
	_rules = rules
	_faces = faces
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for row: Array in [["cards", "덱", "deck"], ["one", "캐릭터", "units"], ["eye", "관전", "watch"], ["book", "도감", "book"]]:
		var b := RoundButton.new(row[0], row[1], func() -> void: go.emit(row[2]))
		_sides.append(b)
		add_child(b)
	add_child(_fan)
	_on = GoldButton.new("전투 시작", "swords", func() -> void: go.emit("versus"), 34)
	add_child(_on)
	choice.changed.connect(_take)
	_take()


func _take() -> void:
	_hall = load("res://art/ui/hall_%s.jpg" % _rules.tables[_choice.table]["start"])
	queue_redraw()


func _place() -> void:
	var y := minf(404, size.y * 0.4)
	for i in 4:
		_sides[i].put(Vector2(44 if i < 2 else size.x - 44, y + 98 * (i % 2)))
	lay(_on, Rect2(size.x / 2 - 140, size.y - 122, 280, 76))
	lay(_fan, Rect2(10, size.y - 306, size.x - 20, 150))


func _draw() -> void:
	var at := Style.cover(self, _hall, Rect2(Vector2.ZERO, size), Vector2(0.5, 0.35))
	Style.fade(self, Rect2(0, 0, size.x, 150), Color("0a1220", 0.6), Color("0a1220", 0))
	Style.fade(self, Rect2(0, size.y - 400, size.x, 401), Color("08130f", 0), Color("08130f", 0.95))
	Style.title(self, "DECKHOLD", Vector2(size.x / 2, 74), 40, 5, Color("1c2a3a"), 12)
	var t: Dictionary = _rules.tables[_choice.table]
	var y := minf(at.position.y + at.size.y * 0.553, size.y - 356)
	Style.write(self, t["name"], Vector2(size.x / 2, y), 24, Style.CREAM, 0.5, 1)
	Style.write(self, "상대 %s" % _rules.tribes[_choice.foe()], Vector2(size.x / 2, y + 27), 15, Style.SAND, 0.5, 1)
	_paint_fan()
	Style.write(self, "내 덱: %s" % _choice.deck_name(), Vector2(size.x / 2, size.y - 145), 15, Style.CREAM, 0.5, 1)


func _paint_fan() -> void:
	var cards := _choice.hand()
	var n := _rules.hand
	for i in n:
		var k := (i - (n - 1) / 2.0) / (n - 1) * 2 # -1 to 1
		draw_set_transform(Vector2(size.x / 2 + k * (size.x / 2 - 62), size.y - 238 + k * k * 20), k * 0.23)
		draw_style_box(Style.box(Color(0, 0, 0, 0.3), 10), Rect2(-CARD / 2 + Vector2(-3, 0), CARD + Vector2(6, 5)))
		if cards:
			draw_texture_rect(_faces.face(cards[i]), Rect2(-CARD / 2, CARD), false)
		else:
			CardCell.frame(self, BACK, Rect2(-CARD / 2, CARD), 9)
	draw_set_transform(Vector2.ZERO)
