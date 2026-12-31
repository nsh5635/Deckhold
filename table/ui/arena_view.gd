class_name ArenaView
extends PlainPage
## The practice arena: its five stages one below the other, what each one brings, and the way in.

signal entered(stage: int)

const HIGH := 128.0
const WAYS := {"attack": "공격 유닛", "bow": "활 유닛", "magic": "마법 유닛", "fly": "공중 유닛", "": "모든 유닛"} ## Arena.WAYS in words
const LANDS := {"three": 3, "four": 4, "five": 5}
var stages: Array[Button] = []
var _me: Profile
var _top := Control.new()


func _init(me: Profile) -> void:
	super("아레나")
	_me = me
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.custom_minimum_size.y = 74
	_top.mouse_filter = MOUSE_FILTER_IGNORE
	_top.draw.connect(_paint_top)
	column.add_child(_top)
	for i in Arena.stages.size():
		var b := Style.bare(func() -> void:
			if Arena.reached(_me, i):
				entered.emit(i))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size.y = HIGH
		b.draw.connect(_paint_stage.bind(b, i))
		stages.append(b)
		column.add_child(b)
	me.changed.connect(_fresh)


func _fresh() -> void:
	for c: Control in [_top] + stages:
		c.queue_redraw()


func _paint_top() -> void:
	var wide := _top.size.x
	var opens := int(Arena.data["opens"])
	var all := Arena.stages.size()
	var great := "모든 단계를 깼습니다" if _me.arena >= all else "전투가 열렸습니다" if _me.arena >= opens else Words.of("%d단계를 깨면 전투가 열립니다") % opens
	Goth.serif(_top, great, Vector2(wide / 2, 20), Style.fit(great, 21, wide, Goth.SERIF), Goth.PALE)
	var small := "져도 잃는 것이 없습니다. 몇 번이든 다시 도전하세요"
	Style.write(_top, small, Vector2(wide / 2, 50), Style.fit(small, 14, wide, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)


func _paint_stage(b: Button, i: int) -> void:
	var s: Dictionary = Arena.stages[i]
	var won := Arena.won(_me, i)
	var open_ := Arena.reached(_me, i)
	var next := open_ and not won
	var r := Rect2(Vector2.ZERO, b.size)
	if next:
		Goth.light(b, r.get_center(), r.size.x * 0.62, 0.4)
	Goth.panel(b, r, 24, Color("6a4a1a") if next else Color("22443a") if won else Color("2a3536"), Color("1f1407") if next else Color("0b1a16") if won else Color("0f1617"), 0.1)
	Deeds.paint(b, Vector2(46, 48), 78, int(s["medal"]), s["sign"], won)
	var number := Words.of("%d단계") % (i + 1)
	Style.write(b, number, Vector2(46, 103), Style.fit(number, 15, 74), Goth.PALE if open_ else Style.SOFT, 0.5, 1)
	var ink := Style.CREAM if open_ else Color("c8c0ac")
	var gate := Rect2(r.end.x - 108, 20, 94, 44)
	var room := gate.position.x - 90 - 8
	Style.write(b, s["name"], Vector2(90, 25), Style.fit(s["name"], 20, room), ink, 0)
	var facts := Words.of(WAYS[s["way"]]) + " · " + Words.of("땅 %d칸") % LANDS[s["map"]]
	Style.write(b, facts, Vector2(90, 49), Style.fit(facts, 14, room), Style.SAND if open_ else Style.SOFT, 0)
	Style.write(b, s["tell"], Vector2(90, 73), Style.fit(s["tell"], 13, r.size.x - 104, Style.TEXT), Color("d6cdb6"), 0, 0, Style.TEXT)
	if open_:
		if won:
			Goth.plate(b, gate, Color("2f6b56") if b.is_pressed() else Color("245445"), Color("0f2a20"))
		else:
			Goth.gold(b, gate, b.is_pressed())
		var word := "다시 하기" if won else "도전"
		Style.write(b, word, gate.get_center(), Style.fit(word, 18 if next else 15, gate.size.x - 24), Style.CREAM if won else Goth.INK)
	else:
		Style.icon(b, "lock", gate.get_center() - Vector2(0, 8), 22, Color("8d8674"))
		Style.write(b, "잠김", gate.get_center() + Vector2(0, 14), 13, Color("b9ae93"))
	_paint_prize(b, Vector2(90, 103), r.size.x - 104, s, won)


## What the first victory brings, in one line; after it only that it was taken
func _paint_prize(b: Button, at: Vector2, room: float, s: Dictionary, won: bool) -> void:
	if won:
		var text := Words.of("보상과 배지를 받았습니다") + " · " + Words.of("다시 이기면 경험치 %d") % int(Arena.data["again"]["exp"])
		Style.icon(b, "yes", at + Vector2(8, 0), 17, Style.MINT)
		Style.write(b, text, at + Vector2(24, 0), Style.fit(text, 13, room - 24, Style.TEXT), Style.SOFT, 0, 0, Style.TEXT)
		return
	var parts: Array[Array] = [["cards", Words.of("카드팩 %d개") % (s["packs"] as Array).size()], ["coin", Profile.number(int(s["gold"]))], ["gem", str(int(s["gems"]))], ["up", Words.of("레벨 +1")]]
	var px := 14
	var wide := func(size_: int) -> float: return parts.reduce(func(sum: float, p: Array) -> float: return sum + 22 + Style.wide(p[1], size_) + 11, -11.0)
	while px > 9 and wide.call(px) > room:
		px -= 1
	var x := at.x
	for p in parts:
		Style.icon(b, p[0], Vector2(x + 9, at.y), 18, Goth.PALE if p[0] in ["cards", "up"] else Color.WHITE)
		Style.write(b, p[1], Vector2(x + 22, at.y), px, Style.CREAM, 0)
		x += 22 + Style.wide(p[1], px) + 11
