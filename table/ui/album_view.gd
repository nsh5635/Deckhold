class_name AlbumView
extends MenuView
## The collection: the decks above, then a book of all cards, one for each people and one for the lands and the
## spell. Every card of the game has its place: those that are owned shine, the others lie there without light.

signal drawn(card: String) ## for dust

const ALL := "all"
const COMMON := "" ## the book of the cards without a people
const NIGHT := Color("0b0f12")
var decks: Dictionary[String, Button] = {}
var books: Dictionary[String, Button] = {}
var help: Button
var dust: DustBox
var craft: GoldButton ## leads to where the own deck is made
var truly: Button ## in the trial version: only what was really gathered
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _packs: Packs
var _growth: Growth
var _open := ALL
var _mine := GridContainer.new() ## a few cards of the own deck
var _cards := VBoxContainer.new()
var _book_head := Control.new()


func _init(choice: Choice, rules: Rules, faces: CardFaces, packs: Packs, growth: Growth, dust_: Dust, me: Profile) -> void:
	super("컬렉션", "army")
	_choice = choice
	_rules = rules
	_faces = faces
	_me = me
	_packs = packs
	_growth = growth
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	head("cards", "덱")
	var g := grid(3, 6, false)
	for key: String in choice.decks():
		var b := Style.bare(_look.bind(key))
		b.custom_minimum_size = Vector2(130, 62)
		b.mouse_filter = MOUSE_FILTER_PASS
		b.draw.connect(_paint_deck.bind(b, key))
		decks[key] = b
		g.add_child(b)
	craft = GoldButton.new("덱 편집", "cards", go.emit.bind("craft"))
	craft.mouse_filter = MOUSE_FILTER_PASS
	craft.custom_minimum_size.y = 60
	column.add_child(craft)
	dust = DustBox.new(dust_, packs, me)
	dust.shut.connect(go.emit.bind("craft"))
	dust.drawn.connect(drawn.emit)
	column.add_child(dust)
	head("book", "카드 도감")
	var tabs := grid(6, 5, false)
	for key: String in [ALL] + rules.tribes.keys() + [COMMON]:
		var b := Style.bare(_turn.bind(key))
		b.custom_minimum_size = Vector2(62, 76)
		b.mouse_filter = MOUSE_FILTER_PASS
		b.draw.connect(_paint_book.bind(b, key))
		books[key] = b
		tabs.add_child(b)
	_book_head.custom_minimum_size.y = 44
	_book_head.mouse_filter = MOUSE_FILTER_IGNORE
	_book_head.draw.connect(_paint_head)
	column.add_child(_book_head)
	if Trial.on:
		switch("모은 카드만 켜기", "시험판에만 있습니다", "eye", func() -> bool: return not me.trial_cards, func() -> void:
			me.trial_cards = not me.trial_cards
			choice.check()
			me.keep()
			_fill())
		truly = rows[-1]
	_cards.add_theme_constant_override("separation", 12)
	column.add_child(_cards)
	row("이기는 법", "세 걸음으로 보는 규칙", "play", "book")
	help = rows[-1]
	me.changed.connect(_fresh)
	choice.changed.connect(_fresh)


func open() -> void:
	super()
	_fill()


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_empty() # its pictures go with the page


func _fresh() -> void:
	for b: Control in decks.values() + books.values() + [_book_head]:
		b.queue_redraw()
	for c in _cards.find_children("*", "Button", true, false):
		(c as Control).queue_redraw()


func _look(key: String) -> void:
	go.emit("deck " + key)


func _turn(key: String) -> void:
	_open = key
	_fill()
	_fresh()


## All cards of a book, the best first
func _list(key: String) -> Array:
	var list := _rules.cards.values().filter(func(c: CardDef) -> bool: return key == ALL or c.tribe == key)
	list.sort_custom(func(a: CardDef, b: CardDef) -> bool: return [-_packs.grade(a.id), not a.is_unit(), a.cost, a.id] < [-_packs.grade(b.id), not b.is_unit(), b.cost, b.id])
	return list


func _owned(key: String) -> int:
	return _list(key).filter(func(c: CardDef) -> bool: return _me.count(c.id) > 0).size()


func _empty() -> void:
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()


func _fill() -> void:
	_empty()
	var own := column
	column = _cards
	for key: String in (books.keys().slice(1) if _open == ALL else [_open]):
		if _open == ALL:
			head(key if key else "land", "%s  %d/%d" % [Words.of(_name_of(key)), _owned(key), _list(key).size()], Style.MINT)
		var g := grid(4 if _open == ALL else 3, 10 if _open == ALL else 8)
		g.add_theme_constant_override("v_separation", 20)
		for c: CardDef in _list(key):
			g.add_child(CardCell.new(c, _faces, asked.emit, _me, _packs, _growth, _open != ALL))
	column = own
	_fit_grids()


func _name_of(key: String) -> String:
	return "모든 카드" if key == ALL else str(_rules.tribes[key]) if key else "땅과 주문"


func _paint_deck(b: Button, key: String) -> void:
	var can := _choice.can(key)
	var on := key == _choice.deck
	if on:
		Goth.light(b, b.size / 2, b.size.x * 0.6, 0.35)
	Goth.panel(b, Rect2(Vector2.ZERO, b.size), 16, Color("2c5a48") if on else Color("2a3536"), Color("0f2a20") if on else Color("0f1617"), 0.1)
	if DeckView.SIGNS.has(key):
		Style.icon(b, DeckView.SIGNS[key], Vector2(24, 31), 24, Goth.PALE if can else Style.SOFT)
	else:
		Goth.sign_(b, key, Vector2(24, 31), 34, Color.WHITE if can else Color(0.5, 0.5, 0.55))
	var name_ := _choice.deck_name(key)
	Style.write(b, name_, Vector2(44, 24), Style.fit(name_, 14, b.size.x - 52), Style.CREAM if can else Style.SOFT, 0)
	var n := _choice.size_of_deck()
	var low := "사용 중" if on else "%d/%d" % [n - _choice.missing(key).size(), n] if key != Choice.CHANCE else "고르기" if can else "잠김"
	Style.write(b, low, Vector2(44, 43), Style.fit(low, 12, b.size.x - 52), Style.MINT if on else Color("b9ae93"), 0)


func _paint_book(b: Button, key: String) -> void:
	var on := key == _open
	if on:
		Goth.light(b, b.size / 2, b.size.x * 0.8, 0.5)
	Goth.panel(b, Rect2(Vector2.ZERO, b.size), 16, Color("6b4a1c") if on else Color("2a3536"), Color("241505") if on else Color("0f1617"), 0.1)
	var c := Vector2(b.size.x / 2, 30)
	if key == ALL:
		Style.icon(b, "cards", c, 32, Goth.PALE)
	elif key:
		Goth.sign_(b, key, c, 42)
	else:
		Style.icon(b, "land", c, 34, Style.MINT)
	var text := "%d/%d" % [_owned(key), _list(key).size()]
	Style.write(b, text, Vector2(c.x, 62), Style.fit(text, 13, b.size.x - 6), Goth.PALE if on else Color("b9ae93"))


func _paint_head() -> void:
	var name_ := _name_of(_open)
	Goth.serif(_book_head, name_, Vector2(4, 16), Style.fit(name_, 21, _book_head.size.x - 110, Goth.SERIF), Goth.PALE, 0)
	var all := _list(_open).size()
	var have := _owned(_open)
	Style.write(_book_head, "%d/%d" % [have, all], Vector2(_book_head.size.x - 4, 16), 18, Style.SAND, 1)
	var bar := Rect2(4, 32, _book_head.size.x - 8, 5)
	_book_head.draw_style_box(Style.box(Color(0, 0, 0, 0.55), 3), bar)
	if have:
		_book_head.draw_style_box(Style.box(Goth.LIGHT, 3), Rect2(bar.position, Vector2(maxf(5, bar.size.x * have / all), 5)))
