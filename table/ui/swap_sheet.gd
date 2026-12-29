class_name SwapSheet
extends Overlay
## Which card shall take the place of this one in the own deck: all that are owned and would fit there.

var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _card: String
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _read: GoldButton
var _asked: Callable
var _none := true


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile, asked: Callable) -> void:
	super(620)
	_choice = choice
	_rules = rules
	_faces = faces
	_me = me
	_asked = asked
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.mouse_filter = MOUSE_FILTER_IGNORE
	_scroll.add_child(_grid)
	add_child(_scroll)
	_read = GoldButton.new("이 카드 크게 보기", "", func() -> void: _asked.call(_card))
	add_child(_read)


func ask(card: String) -> void:
	_card = card
	_title = Words.of("%s 대신") % Words.of(_rules.cards[card].name)
	for old in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	var list := _choice.others(card)
	_none = list.is_empty()
	for id: String in list:
		_grid.add_child(CardCell.new(_rules.cards[id], _faces, _take, _me, null, _choice.growth))
	_scroll.scroll_vertical = 0
	show()
	_place()


func _place() -> void:
	super()
	var wide := (frame.size.x - 72 - 18) / 4
	for c: Control in _grid.get_children():
		c.custom_minimum_size = Vector2(wide, wide * 1.4)
	Page.lay(_scroll, Rect2(frame.position + Vector2(36, 92), frame.size - Vector2(72, 186)))
	Page.lay(_read, Rect2(frame.get_center().x - 120, frame.end.y - 84, 240, 50))


func _take(card: String) -> void:
	hide()
	_choice.swap(_card, card)


func _draw() -> void:
	super()
	var low := "바꿔 넣을 카드를 고르세요" if not _none else "바꿔 넣을 카드가 아직 없습니다. 상점에서 카드팩을 열어 보세요"
	Style.write(self, low, frame.position + Vector2(frame.size.x / 2, 74), Style.fit(low, 13, frame.size.x - 56, Style.TEXT), Color("d9cba6"), 0.5, 0, Style.TEXT)
