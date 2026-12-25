class_name CardSheet
extends ColorRect
## One card, large, with everything there is to know about it. A tap anywhere closes it.

const FACE := Vector2(230, 322)
var _rules: Rules
var _faces: CardFaces
var _card: CardDef
var _signs := HelpView.new()
var _text := Style.label("", 17, Style.INK, Style.TEXT)


func _init(rules: Rules, faces: CardFaces) -> void:
	_rules = rules
	_faces = faces
	color = Color(Style.COAL, 0.96)
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_signs)
	add_child(_text)
	resized.connect(_place)


func open(card: String) -> void:
	_card = _rules.cards[card]
	_signs.tell("", HelpView.of(_card))
	_text.text = _card.text.get_slice(": ", 1) if _card.aura else _card.text
	visible = true
	_place()
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed:
		visible = false


func _place() -> void:
	var y := _top() + FACE.y
	Page.lay(_signs, Rect2(20, y + 88, size.x - 40, 28))
	Page.lay(_text, Rect2(50, y + 130, size.x - 100, 90))


func _top() -> float:
	return maxf(50, (size.y - FACE.y - 230) / 2)


func _draw() -> void:
	if not _card:
		return
	var r := Rect2(Vector2((size.x - FACE.x) / 2, _top()), FACE)
	if _faces.has(_card.id):
		draw_texture_rect(_faces.face(_card.id), r, false)
	else:
		CardCell.frame(self, CardCell.picture_of(_card), r, 20)
		Style.write(self, _card.name, Vector2(size.x / 2, r.end.y + 32), 27, Style.CREAM) # a whole face already has it
	Style.write(self, _kind(), Vector2(size.x / 2, r.end.y + 63), 15, Style.SOFT, 0.5, 0, Style.TEXT)


func _kind() -> String:
	if _card.land:
		return "땅, 마나 없이 깝니다"
	if _card.spell:
		return "주문, 마나 %d" % _card.cost
	if _card.aura:
		return "%s 부여마법, 마나 %d (다른 세력에는 %d)" % [_rules.tribes[_card.tribe], _rules.aura_cost[0], _rules.aura_cost[1]]
	return "%s, 마나 %d" % [_rules.tribes[_card.tribe], _card.cost]
