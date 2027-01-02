class_name ArenaView
extends PlainPage
## The practice arena: its five stages one below the other, what each one brings, and the way in.

signal entered(stage: int, tribe: String)

const HIGH := 142.0
const PICK := 74.0 ## the row in which a people is chosen
var stages: Array[Control] = []
var picks: Dictionary[String, Button] = {} ## the four peoples of the last stage
var _last: Control
var _me: Profile
var _top := Control.new()
var _skip: Button ## only in the trial version, where everything is open


func _init(me: Profile) -> void:
	super("아레나")
	_me = me
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.custom_minimum_size.y = 74
	_top.mouse_filter = MOUSE_FILTER_IGNORE
	_top.draw.connect(_paint_top)
	column.add_child(_top)
	_skip = Style.button("시험용: 바로 전투하기", func() -> void: go.emit("seek"))
	column.add_child(_skip)
	for i in Arena.stages.size():
		var b: Control = Style.bare(func() -> void:
			if Arena.reached(_me, i):
				entered.emit(i, Arena.stages[i]["people"]))
		if not Arena.stages[i]["people"]: # here one chooses
			b = Control.new()
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size.y = HIGH
		b.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.draw.connect(_paint_stage.bind(b, i))
		stages.append(b)
		column.add_child(b)
		if not Arena.stages[i]["people"]:
			for tribe: String in Arena.data["lends"]:
				var p := Style.bare(func() -> void: entered.emit(i, tribe))
				p.draw.connect(_paint_pick.bind(p, tribe))
				picks[tribe] = p
				b.add_child(p)
			b.resized.connect(func() -> void:
				var wide := (b.size.x - 28) / picks.size()
				for n in picks.size():
					lay(picks.values()[n], Rect2(14 + n * wide + 3, HIGH - 4, wide - 6, PICK - 8)))
			_last = b
	me.changed.connect(_fresh)
	_fresh()


func _fresh() -> void:
	_skip.visible = Arena.opened(_me) and not Arena.done(_me)
	var choose := Arena.reached(_me, Arena.stages.size() - 1)
	_last.custom_minimum_size.y = HIGH + (PICK if choose else 0.0)
	for p: Button in picks.values():
		p.visible = choose
	for c: Control in [_top] + stages + picks.values():
		c.queue_redraw()


func _paint_top() -> void:
	var wide := _top.size.x
	var opens := int(Arena.data["opens"])
	var great := "전투가 열렸습니다" if Arena.done(_me) else Words.of("%d단계를 깨면 전투가 열립니다") % opens
	Goth.serif(_top, great, Vector2(wide / 2, 20), Style.fit(great, 21, wide, Goth.SERIF), Goth.PALE)
	var small := "모든 단계를 깼습니다. 이제 로비에서 전투를 누르세요" if Arena.done(_me) else "져도 잃는 것이 없습니다. 몇 번이든 다시 도전하세요"
	Style.write(_top, small, Vector2(wide / 2, 50), Style.fit(small, 14, wide, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)


func _paint_stage(b: Control, i: int) -> void:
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
	_paint_peoples(b, Vector2(90, 52), room, s, open_)
	Style.write(b, s["tell"], Vector2(90, 82), Style.fit(s["tell"], 15, r.size.x - 104, Style.TEXT), Color("e4dbc4"), 0, 0, Style.TEXT)
	if open_ and not s["people"]:
		pass # the four peoples below are the way in
	elif open_:
		if won:
			Goth.plate(b, gate, Color("2f6b56") if (b as Button).is_pressed() else Color("245445"), Color("0f2a20"))
		else:
			Goth.gold(b, gate, (b as Button).is_pressed())
		var word := "다시 하기" if won else "도전"
		Style.write(b, word, gate.get_center(), Style.fit(word, 18 if next else 15, gate.size.x - 24), Style.CREAM if won else Goth.INK)
	else:
		Style.icon(b, "lock", gate.get_center() - Vector2(0, 8), 22, Color("8d8674"))
		Style.write(b, "잠김", gate.get_center() + Vector2(0, 14), 13, Color("b9ae93"))
	_paint_prize(b, Vector2(90, 112), r.size.x - 104, s, won)


## "[sign] 인간  대  [sign] 고블린": whose deck is borrowed, and who is fought
func _paint_peoples(b: Control, at: Vector2, room: float, s: Dictionary, open_: bool) -> void:
	var px := 17
	var parts := [[s["people"], Words.of(CraftView.SHORT[s["people"]] if s["people"] else "내가 고른 종족")], ["", Words.of("대")], [s["foe"], Words.of(CraftView.SHORT[s["foe"]] if s["foe"] else "용의 왕")]]
	var wide := func(size_: int) -> float: return parts.reduce(func(sum: float, p: Array) -> float: return sum + Style.wide(p[1], size_) + 8 + (27 if p[0] else 0), 0.0)
	while px > 9 and wide.call(px) > room:
		px -= 1
	var x := at.x
	for i in 3:
		if parts[i][0]:
			Goth.sign_(b, parts[i][0], Vector2(x + 12, at.y), 25, Color.WHITE if open_ else Color(0.65, 0.65, 0.7))
			x += 27
		Style.write(b, parts[i][1], Vector2(x, at.y), px if i != 1 else maxi(9, px - 3), [Style.MINT, Style.SOFT, Style.CORAL][i], 0)
		x += Style.wide(parts[i][1], px) + 8


func _paint_pick(b: Button, tribe: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	Goth.gold(b, r, b.is_pressed())
	Goth.sign_(b, tribe, Vector2(r.get_center().x, 22), 30)
	var text := Words.of(CraftView.SHORT[tribe])
	Style.write(b, text, Vector2(r.get_center().x, r.size.y - 18), Style.fit(text, 16, r.size.x - 24), Goth.INK)


## What the first victory brings, in one line; after it only that it was taken
func _paint_prize(b: Control, at: Vector2, room: float, s: Dictionary, won: bool) -> void:
	if won:
		var text := Words.of("보상과 배지를 받았습니다") + " · " + Words.of("다시 이기면 경험치 %d") % int(Arena.data["again"]["exp"])
		Style.icon(b, "yes", at + Vector2(8, 0), 17, Style.MINT)
		Style.write(b, text, at + Vector2(24, 0), Style.fit(text, 13, room - 24, Style.TEXT), Style.SOFT, 0, 0, Style.TEXT)
		return
	var parts: Array[Array] = [["coin", Profile.number(int(s["gold"]))], ["dust", str(int(s["dust"]))], ["up", Words.of("레벨 +1")]]
	if s["packs"]:
		parts.push_front(["cards", Words.of("카드팩 %d개") % (s["packs"] as Array).size()])
	var px := 14
	var wide := func(size_: int) -> float: return parts.reduce(func(sum: float, p: Array) -> float: return sum + 22 + Style.wide(p[1], size_) + 11, -11.0)
	while px > 9 and wide.call(px) > room:
		px -= 1
	var x := at.x
	for p in parts:
		if p[0] == "dust":
			DustBox.heap(b, Vector2(x + 9, at.y), 9)
		else:
			Style.icon(b, p[0], Vector2(x + 9, at.y), 18, Goth.PALE if p[0] in ["cards", "up"] else Color.WHITE)
		Style.write(b, p[1], Vector2(x + 22, at.y), px, Style.CREAM, 0)
		x += 22 + Style.wide(p[1], px) + 11
