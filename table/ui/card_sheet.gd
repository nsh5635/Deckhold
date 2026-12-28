class_name CardSheet
extends ColorRect
## One card, as large as the screen allows, with all its words. A tap anywhere closes it.

const SHAPE := 750.0 / 1050
var _rules: Rules
var _faces: CardFaces
var _card: CardDef
var _face: Texture2D


func _init(rules: Rules, faces: CardFaces) -> void:
	_rules = rules
	_faces = faces
	color = Color(Style.COAL, 0.92)
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	set_process(false)


func open(card: String) -> void:
	_card = _rules.cards[card]
	_face = null
	_faces.ask(card, "full")
	visible = true
	set_process(true)
	queue_redraw()


func _process(_dt: float) -> void:
	_face = _faces.got(_card.id, "full")
	if _face:
		set_process(false)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_face = null
		set_process(false)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed:
		visible = false


func _draw() -> void:
	if not _face:
		return
	var wide := minf(size.x - 40, (size.y - 200) * SHAPE)
	var r := Rect2((size.x - wide) / 2, (size.y - wide / SHAPE) / 2 - 16, wide, wide / SHAPE)
	draw_texture_rect(_face, r, false)
	var low := "아무 곳이나 누르면 닫힙니다"
	if _card.aura:
		low = "%s 유닛에게는 마나 %d, 다른 세력에게는 %d" % [_rules.tribes[_card.tribe], _rules.aura_cost[0], _rules.aura_cost[1]]
	Style.write(self, low, Vector2(size.x / 2, r.end.y + 34), 15, Style.SOFT, 0.5, 0, Style.TEXT)
