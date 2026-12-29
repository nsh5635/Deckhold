class_name DeckView
extends PlainPage
## Which deck to play with, and every card that is in it. Cards of the own deck can be changed for others that are owned.

const SIGNS := {Choice.OWN: "cards", Choice.CHANCE: "auto"}
const HIGH := 50.0
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _cards := VBoxContainer.new()
var _picks: Array[Button] = []
var _done: GoldButton
var _shown: String ## the deck whose cards lie here; one that is still locked can be looked at
var swap: SwapSheet


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile) -> void:
	super("덱 고르기")
	_choice = choice
	_rules = rules
	_faces = faces
	_me = me
	_low = 122
	var g := grid(2, 8, false)
	for key: String in choice.decks():
		var b := Style.bare(_pick.bind(key))
		b.custom_minimum_size = Vector2(196, HIGH)
		b.mouse_filter = MOUSE_FILTER_PASS
		b.draw.connect(_paint_pick.bind(b, key))
		_picks.append(b)
		g.add_child(b)
	_cards.add_theme_constant_override("separation", 5)
	column.add_theme_constant_override("separation", 5)
	column.add_child(_cards)
	_done = GoldButton.new("이 덱으로", "", func() -> void:
		if _choice.can(_shown):
			go.emit("back"))
	add_child(_done)
	swap = SwapSheet.new(choice, rules, faces, me, asked.emit)
	add_child(swap)
	choice.changed.connect(_fill)
	_shown = choice.deck
	_fill()


func open() -> void:
	super()
	swap.hide()
	_shown = _choice.deck
	_fill()


## Lays out the cards of this deck without taking it
func look(key: String) -> void:
	_shown = key
	_fill()


func _place() -> void:
	super()
	lay(_done, Rect2(size.x / 2 - 150, size.y - 106, 300, 70))


func _pick(key: String) -> void:
	_shown = key
	if _choice.can(key):
		_choice.take_deck(key)
	else:
		_fill()


func _paint_pick(b: Button, key: String) -> void:
	var on := key == _shown
	var can := _choice.can(key)
	if on:
		Goth.light(b, b.size / 2, b.size.x * 0.6, 0.35)
	Goth.plate(b, Rect2(Vector2.ZERO, b.size), Color("2c5a48") if on else Color("22302f"), Color("0f2a20") if on else Color("0f1617"), 0.12 if b.is_pressed() else 0.0)
	var mid := b.size.y / 2
	if SIGNS.has(key):
		Style.icon(b, SIGNS[key], Vector2(38, mid), 25, Goth.PALE if can else Style.SOFT)
	else:
		Goth.sign_(b, key, Vector2(38, mid), 34, Color.WHITE if can else Color(0.5, 0.5, 0.55))
	Style.write(b, _choice.deck_name(key), Vector2(60, mid), Style.fit(_choice.deck_name(key), 16, b.size.x - 60 - (48 if key == _choice.deck else 22 if can else 64 if _choice.missing(key) else 74)), Style.CREAM if can else Style.SOFT, 0)
	if key == _choice.deck:
		Style.icon(b, "yes", Vector2(b.size.x - 34, mid), 19, Goth.PALE)
	elif not can:
		var n: int = _choice.missing(key).size()
		Style.write(b, "%d/%d" % [_choice.size_of_deck() - n, _choice.size_of_deck()] if n else "잠김", Vector2(b.size.x - 28, mid), 13, Color("b9ae93"), 1)


func _fill() -> void:
	for b in _picks:
		b.queue_redraw()
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()
	_done.disabled = not _choice.can(_shown)
	_done.modulate = Color(0.55, 0.55, 0.6) if _done.disabled else Color.WHITE
	_done.say("카드가 더 필요합니다" if _done.disabled else "이 덱으로")
	var own := column
	column = _cards # heads and rows go there
	if _shown == Choice.CHANCE:
		head("auto", "판마다 새로 섞습니다")
		_tell(Words.of("가진 카드에서 유닛 %d장과 불벼락, 부여마법 %d장, 땅 %d장을 그때그때 받고, 이번 판에만 쓰는 강한 카드가 한 장 더 들어옵니다. 무엇이 나올지는 시작해야 압니다.") % [_rules.hand - 1, _rules.charms, _rules.grounds]
			+ ("" if _choice.can(_shown) else Words.of(" 유닛을 %d장 모으고 그중 마나 5 이상이 한 장 있으면 열립니다.") % (_rules.hand + 2)))
		var g := grid(4)
		for i in _rules.hand:
			var back := Control.new()
			back.custom_minimum_size = CardCell.FACE
			back.mouse_filter = MOUSE_FILTER_IGNORE
			back.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			back.draw.connect(func() -> void: Style.picture(back, FanView.BACK, Rect2(Vector2.ZERO, back.size), 6))
			g.add_child(back)
	else:
		if _shown == Choice.OWN:
			_tell("카드를 누르면 가진 다른 카드로 바꿀 수 있습니다.")
		elif not _choice.can(_shown):
			_tell(Words.of("어두운 카드 %d장을 카드팩에서 얻으면 이 덱이 열립니다.") % _choice.missing(_shown).size())
		var cards := _choice._list(_shown, "cards")
		head("cards", Words.of("손패 %d장") % _rules.hand)
		_row(cards.slice(0, _rules.hand), 4)
		head("magic", Words.of("부여마법 %d장") % _rules.charms)
		_row(cards.slice(_rules.hand), 5)
		head("land", Words.of("땅 %d장") % _rules.grounds, Style.MINT)
		_row(_choice._list(_shown, "lands"), 5)
	column = own
	_fit_grids()


func _tell(text: String) -> void:
	var l := Style.label(text, 15, Color("d6cdb6"), Style.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(l)


func _row(cards: Array, columns: int) -> void:
	var g := grid(columns)
	for id: String in cards:
		g.add_child(CardCell.new(_rules.cards[id], _faces, swap.ask if _shown == Choice.OWN and not _rules.cards[id].spell or _shown == Choice.OWN and _rules.cards[id].aura else asked.emit, _me, null, _choice.growth))
