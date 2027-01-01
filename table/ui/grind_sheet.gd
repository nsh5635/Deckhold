class_name GrindSheet
extends ColorRect
## Asks how many of the spare copies of a card are to be ground to dust, and grinds them only after a yes.

signal ground(card: String, many: int, dust: int)

const HIGH := 262.0

var less := Style.button("-", _step.bind(-1))
var more := Style.button("+", _step.bind(1))
var all := Style.button("모두", _step.bind(9999999))
var no := Style.button("취소", hide)
var yes := GoldButton.new("분해", "", _grind)
var many := 1
var _dust: Dust
var _growth: Growth
var _me: Profile
var _card: CardDef
var _frame: Rect2


func _init(dust: Dust, growth: Growth, me: Profile) -> void:
	_dust = dust
	_growth = growth
	_me = me
	color = Color(0.02, 0.03, 0.05, 0.66)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	for c: Control in [less, more, all, no, yes]:
		add_child(c)
	resized.connect(_place)


## It begins with those that the next level does not need
func ask(card: CardDef) -> void:
	_card = card
	var spare := Dust.spare(_me, card.id)
	many = clampi(spare - _growth.copies(card.id, _me.level_of(card.id)), 1, spare)
	show()
	_place()


func _step(by: int) -> void:
	many = clampi(many + by, 1, Dust.spare(_me, _card.id))
	queue_redraw()


func _grind() -> void:
	var got := _dust.grind(_me, _card.id, many)
	hide()
	if got:
		ground.emit(_card.id, many, got)


func _place() -> void:
	var wide := minf(size.x - 24, 420)
	_frame = Rect2((size.x - wide) / 2, size.y * 0.5 - HIGH / 2, wide, HIGH)
	var x := _frame.position.x
	var y := _frame.position.y + 66
	Page.lay(less, Rect2(x + 28, y, 58, 50))
	Page.lay(more, Rect2(x + wide - 172, y, 58, 50))
	Page.lay(all, Rect2(x + wide - 108, y, 80, 50))
	var half := (wide - 58) / 2
	Page.lay(no, Rect2(x + 24, _frame.end.y - 68, half - 14, 48))
	Page.lay(yes, Rect2(x + 24 + half - 4, _frame.end.y - 72, half + 14, 56))
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed and not _frame.has_point(e.position):
		hide()


func _draw() -> void:
	if not _card:
		return
	Goth.light(self, _frame.get_center(), _frame.size.x * 0.75, 0.35, DustBox.TINT)
	Goth.panel(self, _frame, 44, Color("33413f"), Color("0c1213"), 0.12)
	var x := _frame.get_center().x
	var y := _frame.position.y
	var ask_ := Words.of("%s 분해하기") % Words.of(_card.name)
	Goth.serif(self, ask_, Vector2(x, y + 38), Style.fit(ask_, 23, _frame.size.x - 60, Goth.SERIF))
	var left := less.position.x + less.size.x
	Style.write(self, Words.of("%d장") % many, Vector2((left + more.position.x) / 2, y + 91), 26, Style.CREAM)
	var got := Words.of("페어리 가루 %s") % ("+" + Profile.number(many * _dust.gives(_card.id)))
	Style.write(self, got, Vector2(x, y + 140), 20, DustBox.TINT)
	var spare := Dust.spare(_me, _card.id)
	var need := _growth.copies(_card.id, _me.level_of(_card.id))
	var tell := "레벨을 올릴 때 쓸 카드가 줄어듭니다" if need and spare - many < need else "마지막 한 장은 늘 남습니다"
	Style.write(self, tell, Vector2(x, y + 166), Style.fit(tell, 14, _frame.size.x - 50, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
