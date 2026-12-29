class_name SummonSheet
extends ColorRect
## A legend comes only once in a match, so it is asked before it comes. The match waits meanwhile.
## Yes is where the thumb is; a tap beside the frame means not yet.

signal answered(yes: bool)

const HIGH := 236.0
const CARD := Vector2(98, 137)

var slot: int
var at: Vector2 ## where on the table it was let go
var yes := GoldButton.new("부르기", "", _say.bind(true))
var no := Style.button("아직이에요", _say.bind(false))
var _words := Style.label("", 22, Goth.PALE, Goth.SERIF)
var _small := Style.label("전설은 한 판에 한 번만 부를 수 있어요", 14, Style.SOFT, Style.TEXT)
var _faces: CardFaces
var _face: Texture2D
var _small_yet := false ## its large picture is still on its way
var _card: CardDef
var _frame: Rect2
var _t: float


func _init(faces: CardFaces) -> void:
	_faces = faces
	color = Color(0.02, 0.03, 0.05, 0.5)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	z_index = 110 # over the raised cards of the hand
	for l: Label in [_words, _small]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for c: Control in [_words, _small, yes, no]:
		add_child(c)
	resized.connect(_place)


func ask(card: CardDef, slot_: int, at_: Vector2) -> void:
	_card = card
	slot = slot_
	at = at_
	_face = _faces.face(card.id)
	_small_yet = true
	_faces.ask(card.id, "full")
	_words.text = Words.of("지금 %s 부르시겠습니까?") % HandView.object(card.name)
	_t = 0
	Sound.play("focus")
	_place()


func _say(which: bool) -> void:
	if visible:
		answered.emit(which)


func _place() -> void:
	var wide := minf(size.x - 24, 420)
	_frame = Rect2((size.x - wide) / 2, size.y * 0.46 - HIGH / 2, wide, HIGH)
	var left := 26 + CARD.x + 14
	Page.lay(_words, Rect2(_frame.position + Vector2(left, 18), Vector2(wide - left - 22, 84)))
	Page.lay(_small, Rect2(_frame.position + Vector2(left, 106), Vector2(wide - left - 22, 42)))
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var x := _frame.position.x + 24
	var half := (wide - 48 - 10) / 2
	Page.lay(no, Rect2(x, _frame.end.y - 68, half - 14, 48))
	Page.lay(yes, Rect2(x + half - 4, _frame.end.y - 72, half + 14, 56))
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed and not _frame.has_point(e.position) and _t > 0.3:
		_say(false)


func _process(dt: float) -> void:
	if visible:
		_t += dt
		if _small_yet:
			var large := _faces.got(_card.id, "full")
			if large:
				_face = large
				_small_yet = false
		queue_redraw()


func _draw() -> void:
	if not _card:
		return
	Goth.light(self, _frame.get_center(), _frame.size.x * 0.75, 0.35 + 0.08 * sin(_t * 3), Style.SAND)
	Goth.panel(self, _frame, 44, Color("33413f"), Color("0c1213"), 0.12)
	var card := Rect2(_frame.position + Vector2(26, -26), CARD)
	draw_style_box(Style.box(Style.SAND, 12), card.grow(2))
	draw_texture_rect(_face, card, false)
