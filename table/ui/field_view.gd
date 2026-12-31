class_name FieldView
extends PlainPage
## Before a match: on how many lands it is fought. A tap on one of the tables, and the search begins.

const GAP := 12.0
const FOOT := 96.0 ## of each table: its name and what is special there
var tables: Dictionary[String, Button] = {}
var _choice: Choice
var _rules: Rules


func _init(choice: Choice, rules: Rules) -> void:
	super("전장 고르기")
	_choice = choice
	_rules = rules
	column.add_theme_constant_override("separation", int(GAP))
	for key: String in choice.fields():
		var b := Style.bare(_take.bind(key))
		b.clip_contents = true
		b.draw.connect(_paint.bind(b, key))
		tables[key] = b
		column.add_child(b)


func open() -> void:
	super()
	for b: Button in tables.values():
		b.queue_redraw()


func _take(key: String) -> void:
	if not _choice.opens(key):
		Sound.play("no")
		return
	_choice.take_field(key)
	Sound.play("horn")
	go.emit("seek")


func _place() -> void:
	super()
	var all := size.y - ScreenFit.top - _high - ScreenFit.top * 0.5 - 12
	for b: Button in tables.values():
		b.custom_minimum_size.y = clampf((all - GAP * (tables.size() - 1)) / tables.size(), 250, 440)


func _paint(b: Button, key: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var map: Dictionary = _rules.maps[key]
	var open_ := _choice.opens(key)
	var last := key == _choice.field()
	var t := art("scene/field_" + key)
	var inner := r.grow(-3)
	Style.picture(b, t, inner, 14, Color.WHITE if open_ else Color(0.32, 0.33, 0.38), 1, Vector2(0.5, 0.3))
	Style.fade(b, Rect2(inner.position.x, inner.end.y - FOOT - 46, inner.size.x, 46), Color("0a0d12", 0), Color("0a0d12", 0.93))
	b.draw_rect(Rect2(inner.position.x, inner.end.y - FOOT, inner.size.x, FOOT), Color("0a0d12", 0.93))
	b.draw_style_box(Style.box(Color.TRANSPARENT, 16, Color("ffd873") if last or b.is_pressed() else Color("8a7440"), 3 if last else 2), r)
	var y := inner.end.y - FOOT + 12
	Goth.serif(b, map["name"], Vector2(20, y), 27, Goth.PALE, 0)
	var wide := r.size.x - 40
	if open_:
		var word := Words.of("여기서 싸우기")
		var px := Style.fit(word, 17, 150)
		var w := Style.wide(word, px) + 34
		var plate := Rect2(r.size.x - 16 - w, y - 19, w, 38)
		Goth.gold(b, plate, b.is_pressed())
		Style.write(b, word, plate.get_center(), px, Goth.INK)
	else:
		Style.write(b, Words.of("레벨 %d부터 고를 수 있습니다") % int(map["level"]), Vector2(r.size.x - 20, y), 15, Color("ffd873"), 1)
	_tell(b, Words.of(map["tell"]), Rect2(20, y + 24, wide, 46))


## At most two lines
func _tell(b: Button, text: String, r: Rect2) -> void:
	var px := 15
	while px > 11 and Style.TEXT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px).y > r.size.y:
		px -= 1
	b.draw_multiline_string(Style.TEXT, r.position + Vector2(0, px), text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px, 2, Style.SAND)
