class_name LobbyView
extends Page
## The hall: the account above, an island in the window, and the deck as a wheel of cards over the way to the match.

const TITLE := 129.0 ## below the first line
## the upper and the lower colour of its glass, its letters, and its sign until the painted one is there
const KINDS: Array[Array] = [["unit", "유닛", Color("33404d"), Color("151b22"), Color("e2e8ee"), "swords"], ["spell", "공격 마법", Color("6a2a16"), Color("2a0f08"), Color("ffd0bd"), "fire"],
	["aura", "부여마법", Color("43297f"), Color("180d36"), Color("e2d0ff"), "magic"], ["land", "땅", Color("2a6135"), Color("0d2413"), Color("cdf0c6"), "land"], ["castle", "캐슬", Color("6a4a1a"), Color("241604"), Color("ffe6b4"), "castle"]]
const CHIP := Vector2(78, 54)
const CASTLE := 4 ## the one of KINDS that is no part of the wheel: it leads to its own page
var nav := NavBar.new("battle")
var head: LobbyHead
var gift := GiftView.new() ## the first pack, while it has not been opened
var fan: FanView
var chips: Array[Button] = []
var sides: Dictionary[String, Button] = {} ## the round ones and the pass
var _me: Profile
var _choice: Choice
var _rules: Rules
var _on: BattleButton
var _hall := HallScene.new()
var _island: Button ## a tap on the castle
var _way := Control.new() ## shows who is new the only way on
var _kind := 0
var _dealt: Array = []


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile) -> void:
	super()
	_choice = choice
	_rules = rules
	_me = me
	add_child(_hall)
	_island = Style.bare(func() -> void: go.emit("castle"))
	_island.draw.connect(_paint_island)
	add_child(_island)
	var words := Control.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.draw.connect(func() -> void: Style.logo(words, Vector2(size.x / 2, ScreenFit.top + TITLE), 50))
	add_child(words)
	for i in KINDS.size():
		var b := Style.bare(_choose.bind(i))
		b.draw.connect(_paint_chip.bind(b, i))
		chips.append(b)
		add_child(b)
	fan = FanView.new(faces)
	fan.opened.connect(func(card: String) -> void:
		if card:
			asked.emit(card)
		else:
			go.emit("deck"))
	fan.turned.connect(func() -> void:
		if _me.buzz:
			Input.vibrate_handheld(60, 1.0)) # as strong as the phone can
	add_child(fan)
	for row: Array in [["day", "출석", "calendar"], ["event", "이벤트", "gift"], ["road", "트로피 길", "cup"], ["deck", "나의 군단", "cards"]]:
		var painted := Goth.maybe("side_" + row[0]) # the two beside the large button
		sides[row[0]] = RoundButton.new(row[2], row[1], func() -> void: go.emit(row[0]), 76.0 if painted else RoundButton.WIDE)
		(sides[row[0]] as RoundButton).art = painted
	if OpeningView.has_film():
		sides["film"] = RoundButton.new("play", "시네마틱 다시보기", func() -> void: go.emit("film"))
	sides["season"] = Style.bare(func() -> void: go.emit("season"))
	sides["season"].draw.connect(_paint_pass.bind(sides["season"]))
	for b: Button in sides.values():
		add_child(b)
	_on = BattleButton.new(func() -> void: go.emit("play"))
	add_child(_on)
	head = LobbyHead.new(me)
	for c: Control in [head, nav]:
		add_child(c)
	head.go.connect(go.emit)
	nav.go.connect(go.emit)
	gift.taken.connect(go.emit.bind("gift"))
	add_child(gift)
	choice.changed.connect(_tell)
	me.changed.connect(_tell)
	_way.mouse_filter = MOUSE_FILTER_IGNORE
	_way.draw.connect(_paint_way)
	add_child(_way)
	_tell()


func open() -> void:
	super()
	gift.visible = not _me.parcel.is_empty()
	_dealt = _cards(_kind)
	fan.deal(_dealt)


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and fan:
		fan.rest()


func _place() -> void:
	var w := size.x
	var low := size.y - 956 # what a longer or shorter screen gives or takes
	var side := minf(w, ScreenFit.WIDE) / 2
	lay(head, Rect2(0, ScreenFit.top, w, LobbyHead.HIGH))
	lay(nav, Rect2(0, size.y - NavBar.HIGH, w, NavBar.HIGH))
	lay(fan, Rect2(0, 464 + low, w, FanView.HIGH))
	lay(_on, Rect2(w / 2 - 104, 768 + low, 208, 66))
	lay(_way, Rect2(w / 2 - 150, 524 + low, 300, 238))
	(sides["deck"] as RoundButton).put(Vector2(w / 2 - side + 45, 782 + low))
	(sides["road"] as RoundButton).put(Vector2(w / 2 + side - 45, 782 + low))
	var up := (ScreenFit.top - 58) * 0.7 + low * 0.35
	var chips_at := 412 + low
	var last := minf(352 + up, chips_at - 58) # their words end above the row of signs
	(sides["event"] as RoundButton).put(Vector2(w / 2 - side + 41, last - 8))
	var apart := 82.0 if "film" in sides else 90.0
	(sides["day"] as RoundButton).put(Vector2(w / 2 - side + 41, last - 8 - apart))
	if "film" in sides:
		(sides["film"] as RoundButton).put(Vector2(w / 2 - side + 41, last - 8 - apart * 2))
	lay(sides["season"], Rect2(w / 2 + side - 86, last - 164, 82, 132))
	var x := (w - 414) / 2
	for i in chips.size():
		lay(chips[i], Rect2(Vector2(x + i * (CHIP.x + 6), chips_at), CHIP))
	lay(_island, Rect2(w / 2 - 118, 212 + up, 236, minf(chips_at - 2, 386 + low * 0.5) - 212 - up)) # its name at the foot of the island


## The cards of one kind in the deck; "" for each that is not known before the match
func _cards(kind: int) -> Array:
	if _choice.deck == Choice.CHANCE:
		var none := []
		none.resize([_rules.hand - 1, 1, _rules.charms, _rules.grounds][kind])
		none.fill("")
		return none
	return (_choice.hand() + _choice.charms() + _choice.lands()).filter(func(id: String) -> bool:
		var c := _rules.cards[id]
		return [c.is_unit(), c.spell, c.aura > 0, c.land != ""][kind])


func _choose(kind: int) -> void:
	if kind == CASTLE:
		go.emit("castle")
		return
	if kind == _kind:
		return
	_kind = kind
	fan.change(_cards(kind))
	for b in chips:
		b.queue_redraw()


func _tell() -> void:
	_hall.stand(_me.castle)
	var done := Arena.done(_me) # the one large button: the arena first, and the battle once it is won
	_on.word = "전투" if done else "아레나"
	_on.note = "" if done else _step()
	_way.visible = Gate.stage(_me, "deck") > 0
	_shut()
	_island.queue_redraw()
	for b in chips:
		b.queue_redraw()


## Locks on everything that the arena has yet to open
func _shut() -> void:
	for key: String in sides:
		Gate.put(sides[key], Gate.stage(_me, key) > 0, Vector2(62, 92) if key == "season" else Vector2(56, 56))
	Gate.dress(nav, _me)
	for i in chips.size():
		Gate.put(chips[i], i == CASTLE and Gate.stage(_me, "castle") > 0, Vector2(60, 16), 15)
	for q: Array in [["plate", "account", Vector2(50, 50)], ["news", "news", Vector2(40, 40)]]:
		Gate.put(head.buttons[q[0]], Gate.stage(_me, q[1]) > 0, q[2], 15)


func _process(_dt: float) -> void:
	if _way.is_visible_in_tree():
		_way.queue_redraw()


## A finger's width over the large button: what to do, and an arrow that jumps
func _paint_way() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var at := Vector2(_way.size.x / 2, _way.size.y - 10 - absf(sin(t * 4)) * 12)
	var text := Words.of("아레나부터 시작하세요!")
	var px := Style.fit(text, 19, _way.size.x - 40)
	var wide := Style.wide(text, px) + 30
	var r := Rect2(_way.size.x / 2 - wide / 2, 154, wide, 38)
	var lock := Vector2(_way.size.x / 2 + 82, 12)
	_way.draw_circle(lock, 15, Color(0.03, 0.05, 0.06, 0.9), true, -1, true)
	_way.draw_arc(lock, 15, 0, TAU, 32, Goth.GILT, 1.5, true)
	Style.icon(_way, "lock", lock, 18, Style.CREAM)
	Goth.light(_way, r.get_center(), wide * 0.6, 0.5)
	_way.draw_style_box(Style.box(Color("ffe9a6"), 14, Color("8a5a1c"), 2), r)
	Style.write(_way, text, r.get_center(), px, Goth.INK)
	for q: Array in [[9.0, Color(Style.COAL, 0.8)], [5.0, Goth.LIGHT]]:
		_way.draw_polyline(PackedVector2Array([at + Vector2(-16, -16), at, at + Vector2(16, -16)]), q[1], q[0], true)


## "1단계 · 인간": what comes next in the arena, and with which people
func _step() -> String:
	var tribe: String = Arena.stages[_me.arena]["people"]
	return Words.of("%d단계") % (_me.arena + 1) + " · " + Words.of(CraftView.SHORT[tribe] if tribe else "종족 고르기")


func _paint_chip(b: Button, i: int) -> void:
	var r := Rect2(Vector2(0, 2), CHIP - Vector2(0, 4))
	var on := i == _kind
	if on or b.is_pressed():
		Goth.light(b, r.get_center(), CHIP.x * 0.8, 0.5)
	Goth.panel(b, r, 17, Color("ffe9a6") if on else KINDS[i][2], Color("c78f35") if on else KINDS[i][3], 0)
	var ink: Color = Goth.INK if on else KINDS[i][4]
	var c := Vector2(CHIP.x / 2, 20)
	var t := Goth.maybe("kind_" + KINDS[i][0])
	if t:
		b.draw_texture_rect(t, Rect2(c - Vector2.ONE * 16, Vector2.ONE * 32), false)
	else:
		Style.icon(b, KINDS[i][5], c, 24, ink)
	var text := Words.of(KINDS[i][1]) + ("" if i == CASTLE else " %d" % _cards(i).size())
	Style.write(b, text, Vector2(c.x, 41), Style.fit(text, 12, CHIP.x - 14), ink)


## The name of the castle on a small plate at its foot
func _paint_island() -> void:
	var name_ := Words.of(Castles.name_of(_me.castle))
	var level := Words.of("레벨 %d") % _me.castle_level(_me.castle)
	var px := Style.fit(name_, 14, 130)
	var wide := Style.wide(name_, px) + Style.wide(level, 12) + 66
	var r := Rect2((_island.size.x - wide) / 2, _island.size.y - 44, wide, 30)
	if _island.is_pressed():
		Goth.light(_island, _island.size / 2, _island.size.x * 0.6, 0.6)
	Goth.plate(_island, r, Purse.NIGHT, Purse.DUSK)
	Goth.sign_(_island, _me.castle, Vector2(r.position.x + 24, r.get_center().y), 24)
	Style.write(_island, name_, Vector2(r.position.x + 40, r.get_center().y), px, Style.CREAM, 0)
	Style.write(_island, level, Vector2(r.end.x - 18, r.get_center().y), 12, Goth.PALE, 1)


## A window of violet glass
func _paint_pass(b: Button) -> void:
	Goth.light(b, Vector2(41, 60), 76, 0.75 if b.is_pressed() else 0.35, Color("a550ff"))
	Goth.ware(b, Goth.art("pass"), Rect2(3, 0, 76, 111))
	Style.write(b, "별빛 패스", Vector2(41, 121), Style.fit("별빛 패스", 13, 90), Style.CREAM, 0.5, 1)
