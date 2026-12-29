class_name OddsSheet
extends Overlay
## How likely each grade is in a pack, for the first cards and for the last, and which cards can come.

var _packs: Packs
var _rules: Rules
var _key := Packs.ANY


func _init(packs: Packs, rules: Rules) -> void:
	super(450)
	_packs = packs
	_rules = rules


func tell(key: String) -> void:
	_key = key
	_high = 520 if key == Packs.ANY else 450 # all the cards have more names
	_title = Words.of("%s 확률") % Words.of(_packs.pack(key)["name"])
	show()
	_place()
	var need := 0.0 # other languages need more lines
	for i in _packs.grades.size():
		need += _names_high(i) + 6
	_high = maxf(_high, 84 + 34 * (_packs.grades.size() + 1) + 12 + need + 58)
	_place()


## The cards of one grade that can come out of this pack
func _names(grade: int) -> String:
	var names := _packs.pool(_key, grade)
	if _key != Packs.ANY:
		names += _packs.pool("", grade)
	return "%s: %s" % [Words.of(_packs.grades[grade]["name"]), Words.of(", ").join(names.map(func(id: String) -> String: return Words.of(_rules.cards[id].name)))]


func _names_high(grade: int) -> float:
	return Style.TEXT.get_multiline_string_size(_names(grade), HORIZONTAL_ALIGNMENT_LEFT, frame.size.x - 88, 12).y


static func part(odds: float) -> String:
	return String.num(odds * 100, 1).trim_suffix(".0") + "%"


func _draw() -> void:
	super()
	var x := frame.position.x
	var w := frame.size.x
	var y := frame.position.y + 84
	var first := _packs.odds()
	var last := _packs.odds(true)
	Style.write(self, Words.of("카드 %d장") % (_packs.size - _packs.sure(_key)), Vector2(x + w * 0.52, y), 14, Color("d9cba6"))
	Style.write(self, Words.of("보장 카드 %d장") % _packs.sure(_key), Vector2(x + w * 0.8, y), 14, Color("d9cba6"))
	for i in range(_packs.grades.size() - 1, -1, -1):
		y += 34
		var color := Color(_packs.grades[i]["color"])
		Style.write(self, _packs.grades[i]["name"], Vector2(x + 44, y), 19, color, 0)
		Style.write(self, part(first[i]), Vector2(x + w * 0.52, y), 19, color)
		Style.write(self, part(last[i]) if last[i] else "없음", Vector2(x + w * 0.8, y), 19, color)
	y += 34
	draw_rect(Rect2(x + 40, y, w - 80, 1), Color(Goth.GILT, 0.5))
	y += 12
	for i in range(_packs.grades.size() - 1, -1, -1): # who can come
		var text := _names(i)
		var high := _names_high(i)
		draw_multiline_string(Style.TEXT, Vector2(x + 44, y + 12), text, HORIZONTAL_ALIGNMENT_LEFT, w - 88, 12, -1, Color(_packs.grades[i]["color"], 0.9))
		y += high + 6
	var low := Words.of("종족 없는 카드가 %d장 섞이고, 그중 1장은 희귀 이상입니다") % _packs.neutral if _key != Packs.ANY else "카드마다 등급을 먼저 뽑고, 그 등급에서 고르게 나옵니다"
	Style.write(self, low, Vector2(x + w / 2, frame.end.y - 40), Style.fit(low, 13, w - 60, Style.TEXT), Color("d9cba6"), 0.5, 0, Style.TEXT)
