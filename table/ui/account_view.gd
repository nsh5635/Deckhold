class_name AccountView
extends MenuView
## The player: name, picture, level, how strong the deck is, the way into an account, medals and what was reached so far.

const FACE := 60.0
const DOORS := {"google": ["Google 로그인", Color("f4f4f4"), Color("d8dade"), Color("26292e")], "apple": ["Apple 로그인", Color("2a2c30"), Color("08090a"), Color("ffffff")]}
const SAYS := {"off": "준비 중", "out": "", "busy": "연결 중", "in": "연결됨"}
var picks: Dictionary[String, Button] = {}
var medals: Dictionary[String, Button] = {}
var badges: Dictionary[String, Button] = {}
var pen: Button
var naming: NameSheet
var _me: Profile
var _choice: Choice
var _faces: Dictionary[String, Texture2D] = {} ## only while the page is seen
var _top := Control.new()
var _power := Control.new()
var _facts := Control.new()
var _doors: Array[Button] = []


func _init(me: Profile, rules: Rules, choice: Choice) -> void:
	super("플레이어 프로필", "battle")
	_me = me
	_choice = choice
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.custom_minimum_size.y = 108
	_top.draw.connect(_paint_top)
	column.add_child(_top)
	pen = RoundButton.new("pen", "", func() -> void: naming.open(), 42)
	_top.add_child(pen)
	_top.resized.connect(func() -> void: pen.put(Vector2(_top.size.x - 26, 28)))
	_power.custom_minimum_size.y = 74
	_power.draw.connect(_paint_power)
	column.add_child(_power)
	var g := grid(2, 8, false)
	for which: String in DOORS:
		var b := Style.bare(func() -> void: SignIn.ask(which))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(196, 50)
		b.draw.connect(_paint_door.bind(b, which))
		_doors.append(b)
		g.add_child(b)
	row("레벨 보상", "레벨이 오를 때마다 선물과 꾸미기를 받습니다", "gift", "ranks")
	head("star", "아레나 배지")
	g = grid(5, 8, false)
	for i in Arena.stages.size():
		var key := str(i + 1)
		var b := Style.bare(func() -> void: _wear(key))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(73, 100)
		b.draw.connect(_paint_badge.bind(b, key))
		badges[key] = b
		g.add_child(b)
	head("cup", "업적과 메달")
	g = grid(3, 8, false)
	for key: String in Deeds.list:
		var b := Style.bare(_take.bind(key))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(128, 156)
		b.draw.connect(_paint_medal.bind(b, key))
		medals[key] = b
		g.add_child(b)
	head("flag", "기록")
	_facts.custom_minimum_size.y = 132
	_facts.draw.connect(_paint_facts)
	column.add_child(_facts)
	for c: Control in [_top, _power, _facts]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	head("one", "캐릭터 얼굴")
	g = grid(6)
	for c: CardDef in rules.cards.values():
		if c.is_unit():
			var b := Style.bare(_pick.bind(c.id))
			b.mouse_filter = MOUSE_FILTER_PASS
			b.custom_minimum_size = Vector2.ONE * FACE
			b.draw.connect(func() -> void:
				LobbyHead.round_picture(b, _faces.get(c.id), b.size / 2, b.size.x / 2, Style.GOLD if _me.face == c.id else Color("3a5a55")))
			picks[c.id] = b
			g.add_child(b)
	naming = NameSheet.new(me)
	add_child(naming)
	me.changed.connect(_fresh)
	choice.changed.connect(_fresh)


func open() -> void:
	super()
	naming.hide()
	if SignIn.one and not SignIn.one.changed.is_connected(_fresh):
		SignIn.one.changed.connect(_fresh)


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_faces.clear()
		if visible:
			for unit in picks:
				_faces[unit] = CardFaces.portrait(unit)


func _fresh() -> void:
	for c: Control in [_top, _power, _facts] + _doors + medals.values() + badges.values() + picks.values():
		c.queue_redraw()


func _pick(unit: String) -> void:
	_me.face = unit
	_me.keep()


func _take(key: String) -> void:
	if Deeds.take(_me, key):
		Sound.play("medal")
		if _me.buzz:
			Input.vibrate_handheld(120, 1.0)


## Beside the name from now on, or no longer; the arena for one that is not won
func _wear(key: String) -> void:
	if key not in Arena.badges(_me):
		go.emit("arena")
		return
	_me.badge = "" if _me.badge == key else key
	_me.keep()
	Sound.play("lay")


func _paint_badge(b: Button, key: String) -> void:
	var has := key in Arena.badges(_me)
	var on := has and _me.badge == key
	var r := Rect2(Vector2.ZERO, b.size)
	if on:
		Goth.light(b, r.get_center(), r.size.x * 0.8, 0.5)
	Goth.panel(b, r, 16, Color("2c5a48") if on else Color("2a3536"), Color("0f2a20") if on else Color("0f1617"), 0.1)
	Deeds.badge(b, Vector2(r.size.x / 2, 41), 62, key, has)
	var low := "달고 있음" if on else Words.of("%d단계") % int(key)
	Style.write(b, low, Vector2(r.size.x / 2, r.size.y - 15), Style.fit(low, 13, r.size.x - 10), Style.CREAM if has else Color("b9ae93"))


## A bar that fills
static func gauge(on: CanvasItem, r: Rect2, part: float, color: Color) -> void:
	on.draw_style_box(Style.box(Color("0b1112"), r.size.y / 2, Goth.GILT, 2), r)
	var inner := r.grow(-3)
	if part > 0:
		inner.size.x = maxf(inner.size.y, inner.size.x * minf(1, part))
		on.draw_style_box(Style.box(color, inner.size.y / 2), inner)
		on.draw_style_box(Style.box(Color(1, 1, 1, 0.25), 2), Rect2(inner.position + Vector2(5, 2), Vector2(maxf(0, inner.size.x - 10), 2.5)))


func _paint_top() -> void:
	LobbyHead.rim(_top, Rect2(-2, 4, 100, 100), _me.rim)
	LobbyHead.round_picture(_top, _faces.get(_me.face), Vector2(48, 54), 35)
	var name_ := Words.who(_me.name)
	var x := 112.0
	var px := Style.fit(name_, 24, _top.size.x - x - 58 - (40 if _me.badge else 0))
	Style.write(_top, name_, Vector2(x, 28), px, Style.CREAM, 0)
	if _me.badge:
		Deeds.badge(_top, Vector2(x + Style.wide(name_, px) + 24, 26), 40, _me.badge)
	var level := Words.of("레벨 %d") % _me.level + ("  " + Words.of(Ranks.name_of("title", _me.title)) if _me.title else "")
	Style.write(_top, level, Vector2(x, 58), Style.fit(level, 16, _top.size.x - x - 110), Goth.PALE, 0)
	Style.write(_top, Words.of("경험치 %d/%d") % [_me.experience, _me.goal()], Vector2(_top.size.x - 6, 58), 13, Style.SAND, 1, 0, Style.TEXT)
	gauge(_top, Rect2(x, 72, _top.size.x - x - 4, 18), float(_me.experience) / _me.goal(), Color("9a5cf0"))


func _paint_power() -> void:
	var r := Rect2(Vector2.ZERO, _power.size)
	Goth.panel(_power, r, 24, Color("5a2a18"), Color("1d0b06"), 0.14)
	Style.icon(_power, "swords", Vector2(40, 37), 32, Goth.PALE)
	Style.write(_power, "덱 전투력", Vector2(72, 26), 18, Style.CREAM, 0)
	var deck := Words.of(_choice.deck_name())
	Style.write(_power, deck, Vector2(72, 50), Style.fit(deck, 14, r.size.x - 220, Style.TEXT), Color("d6cdb6"), 0, 0, Style.TEXT)
	var n := _choice.power()
	Goth.serif(_power, Profile.number(n) if n else Words.of("판마다 다름"), Vector2(r.size.x - 24, 37), 32 if n else 18, Color("ffe27a"), 1)


func _paint_door(b: Button, which: String) -> void:
	var look: Array = DOORS[which]
	var state := SignIn.state(which)
	var r := Rect2(Vector2.ZERO, b.size)
	var dull := state == "off"
	b.draw_style_box(Style.box(Goth.GILT.darkened(0.3 if dull else 0.0), 14), r)
	b.draw_style_box(Style.box((look[2] if b.is_pressed() else look[1]) as Color if not dull else (look[1] as Color).darkened(0.35), 12), r.grow(-2))
	var c := Vector2(28, r.size.y / 2)
	if which == "google": # a plain letter; the true sign comes with the true door
		b.draw_circle(c, 14, Color("ffffff") if not dull else Color("c4c6ca"), true, -1, true)
		Style.write(b, "G", c, 19, Color("3f7be8"))
	else:
		b.draw_circle(c, 14, Color("ffffff") if not dull else Color("9a9ca0"), true, -1, true)
		Style.write(b, "A", c, 18, Color("111111"))
	var say: String = SAYS[state]
	var mid := r.size.y / 2 - (9 if say else 0)
	Style.write(b, look[0], Vector2(50, mid), Style.fit(look[0], 15, r.size.x - 62), look[3], 0)
	if say:
		Style.write(b, say, Vector2(50, mid + 19), Style.fit(say, 12, r.size.x - 62, Style.TEXT), Color(look[3], 0.75), 0, 0, Style.TEXT)


func _paint_medal(b: Button, key: String) -> void:
	var d: Dictionary = Deeds.list[key]
	var w := b.size.x
	var ready_ := Deeds.ready(_me, key)
	var won := Deeds.taken(_me, key)
	if ready_:
		Goth.light(b, b.size / 2, w * 0.9, 0.55)
	Goth.panel(b, Rect2(Vector2.ZERO, b.size), 28, Color("6a4a1a") if ready_ else Color("2a3536"), Color("1f1407") if ready_ else Color("0f1617"), 0.1)
	Deeds.paint(b, Vector2(w / 2, 42), 70, int(d["medal"]), d["sign"], won or ready_)
	Style.write(b, d["name"], Vector2(w / 2, 86), Style.fit(d["name"], 15, w - 18), Style.CREAM if won or ready_ else Color("c8c0ac"))
	Style.write(b, d["text"], Vector2(w / 2, 106), Style.fit(d["text"], 12, w - 16, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
	if ready_:
		var r := Rect2(14, 120, w - 28, 26)
		Goth.gold(b, r, b.is_pressed())
		var n := str(int(d["gems"]))
		Style.icon(b, "gem", Vector2(w / 2 - 14, 133), 17)
		Style.write(b, n, Vector2(w / 2 + 2, 133), 14, Goth.INK, 0)
	elif won:
		Style.icon(b, "yes", Vector2(w / 2, 133), 20, Style.MINT)
	else:
		var need := int(d["need"])
		var n := mini(need, Deeds.value(_me, d["count"]))
		gauge(b, Rect2(16, 128, w - 32, 13), float(n) / need, Color("d09a35"))
		Style.write(b, "%s/%s" % [Profile.number(n), Profile.number(need)], Vector2(w / 2, 134.5), 11, Color.WHITE, 0.5, 1)


func _paint_facts() -> void:
	var all: Array[Array] = [["승리", _me.wins], ["패배", _me.losses], ["무승부", _me.draws], ["연승", _me.streak], ["트로피", _me.trophies], ["최고 트로피", _me.best]]
	var wide := (_facts.size.x - 16) / 3
	for i in all.size():
		var r := Rect2(i % 3 * (wide + 8), i / 3 * 68, wide, 60)
		Goth.panel(_facts, r, 18, Color("2a3536"), Color("0f1617"), 0)
		Style.write(_facts, Profile.number(all[i][1]), Vector2(r.get_center().x, r.position.y + 22), 20, Style.CREAM)
		Style.write(_facts, all[i][0], Vector2(r.get_center().x, r.position.y + 45), Style.fit(all[i][0], 13, wide - 12, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
