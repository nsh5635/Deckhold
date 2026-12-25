class_name DeckView
extends PlainPage
## Which deck to play with, and every card that is in it.

const SIGNS := {"own": "cards", Choice.CHANCE: "auto"}
const HIGH := 48.0
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _cards := VBoxContainer.new()
var _picks: Array[Button] = []
var _done: GoldButton


func _init(choice: Choice, rules: Rules, faces: CardFaces) -> void:
	super("덱 고르기")
	_choice = choice
	_rules = rules
	_faces = faces
	_low = 122
	var g := grid(2)
	for key: String in choice.decks():
		var b := Style.bare(func() -> void: _choice.take_deck(key))
		b.custom_minimum_size = Vector2(196, HIGH)
		b.mouse_filter = MOUSE_FILTER_PASS
		b.draw.connect(_paint_pick.bind(b, key))
		_picks.append(b)
		g.add_child(b)
	_cards.add_theme_constant_override("separation", 5)
	column.add_theme_constant_override("separation", 5)
	column.add_child(_cards)
	_done = GoldButton.new("이 덱으로", "", func() -> void: go.emit("back"))
	add_child(_done)
	choice.changed.connect(_fill)
	_fill()


func _place() -> void:
	super()
	lay(_done, Rect2(size.x / 2 - 140, size.y - 106, 280, 68))


func _paint_pick(b: Button, key: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var on := key == _choice.deck
	b.draw_style_box(Style.box(Color(1, 1, 1, 0.2 if on or b.is_pressed() else 0.08), 13, Style.SAND if on else Color.TRANSPARENT, 2), r)
	var mid := b.size.y / 2
	if Crest.INK.has(key):
		Crest.paint(b, key, Vector2(28, mid), 25)
	else:
		Style.icon(b, SIGNS[key], Vector2(28, mid), 25, Style.SAND)
	Style.write(b, _choice.deck_name(key), Vector2(50, mid), 17, Style.INK, 0)
	if on:
		Style.icon(b, "yes", Vector2(b.size.x - 22, mid), 20, Style.SAND)


func _fill() -> void:
	for b in _picks:
		b.queue_redraw()
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()
	var own := column
	column = _cards # heads and rows go there
	if _choice.deck == Choice.CHANCE:
		head("auto", "판마다 새로 섞습니다")
		var tell := Style.label("유닛 7장과 불벼락, 부여마법 3장, 땅 5장을 그때그때 받고, 이번 판에만 쓰는 강한 카드가 한 장 더 들어옵니다. 무엇이 나올지는 시작해야 압니다.", 15, Style.SOFT, Style.TEXT)
		tell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cards.add_child(tell)
		var g := grid(4)
		for i in _rules.hand:
			var back := Control.new()
			back.custom_minimum_size = CardCell.FACE
			back.mouse_filter = MOUSE_FILTER_IGNORE
			back.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			back.draw.connect(func() -> void: CardCell.frame(back, LobbyView.BACK, Rect2(Vector2.ZERO, back.size), 10))
			g.add_child(back)
	else:
		head("cards", "손패 8장")
		_row(_choice.hand(), 4, false)
		head("magic", "부여마법 3장")
		_row(_choice.charms(), 3, true)
		head("land", "땅 5장", Style.MINT)
		_row(_choice.lands(), 5, true)
	column = own


func _row(cards: Array, columns: int, small: bool) -> void:
	var g := grid(columns)
	for id: String in cards:
		var c := CardCell.new(_rules.cards[id], _faces, asked.emit, small)
		if small:
			c.custom_minimum_size = Vector2((400 - 8 * (columns - 1)) / float(columns), 50)
		g.add_child(c)
