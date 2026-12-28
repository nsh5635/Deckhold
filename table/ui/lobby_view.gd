class_name LobbyView
extends Page
## The hall: the account above, an island in the window, and the deck as a wheel of cards over the way to the match.

const TITLE := 187.0
const KINDS: Array[Array] = [["unit", "유닛", Color("f4c95d"), 92], ["spell", "스킬", Color("ff8458"), 86], ["aura", "부여마법", Color("bd95ff"), 118], ["land", "땅", Color("86d67c"), 76]]
var nav := NavBar.new("battle")
var head: LobbyHead
var fan: FanView
var chips: Array[Button] = []
var sides: Dictionary[String, Button] = {} ## the round ones and the pass
var _me: Profile
var _choice: Choice
var _rules: Rules
var _on: GoldButton
var _kind := 0
var _dealt: Array = []


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile) -> void:
	super()
	_choice = choice
	_rules = rules
	_me = me
	add_child(HallScene.new())
	var words := Control.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.draw.connect(func() -> void: Style.logo(words, Vector2(size.x / 2, TITLE), 50))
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
	for row: Array in [["day", "출석", "calendar"], ["event", "이벤트", "gift"], ["watch", "관전", "eye"], ["road", "트로피 길", "cup"]]:
		sides[row[0]] = RoundButton.new(row[2], row[1], func() -> void: go.emit(row[0]))
	sides["season"] = Style.bare(func() -> void: go.emit("season"))
	sides["season"].draw.connect(_paint_pass.bind(sides["season"]))
	for b: Button in sides.values():
		add_child(b)
	_on = GoldButton.new("전투", "", func() -> void: go.emit("versus"), 22)
	add_child(_on)
	head = LobbyHead.new(me)
	for c: Control in [head, nav]:
		add_child(c)
	head.go.connect(go.emit)
	nav.go.connect(go.emit)
	choice.changed.connect(_tell)
	_tell()


func open() -> void:
	super()
	_dealt = _cards(_kind)
	fan.deal(_dealt)


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and fan:
		fan.rest()


func _place() -> void:
	var w := size.x
	var low := size.y - 956 # what a longer or shorter screen gives or takes
	lay(head, Rect2(0, 0, w, LobbyHead.HIGH))
	lay(nav, Rect2(0, size.y - NavBar.HIGH, w, NavBar.HIGH))
	lay(fan, Rect2(0, 468 + low, w, FanView.HIGH))
	lay(_on, Rect2((w - 276) / 2, 776 + low, 276, 74))
	(sides["watch"] as RoundButton).put(Vector2(46, 802 + low))
	(sides["road"] as RoundButton).put(Vector2(w - 46, 802 + low))
	(sides["day"] as RoundButton).put(Vector2(36, 249 + low * 0.5))
	(sides["event"] as RoundButton).put(Vector2(36, 327 + low * 0.5))
	lay(sides["season"], Rect2(w - 86, 226 + low * 0.5, 78, 66))
	var x := (w - 396) / 2
	for i in chips.size():
		lay(chips[i], Rect2(x, 430 + low, KINDS[i][3], 44))
		x += KINDS[i][3] + 8


## The cards of one kind in the deck; "" for each that is not known before the match
func _cards(kind: int) -> Array:
	if _choice.deck == Choice.CHANCE:
		var none := []
		none.resize([_rules.hand - 1, 1, 3, 5][kind])
		none.fill("")
		return none
	return (_choice.hand() + _choice.charms() + _choice.lands()).filter(func(id: String) -> bool:
		var c := _rules.cards[id]
		return [c.is_unit(), c.spell, c.aura > 0, c.land != ""][kind])


func _choose(kind: int) -> void:
	if kind == _kind:
		return
	_kind = kind
	fan.change(_cards(kind))
	for b in chips:
		b.queue_redraw()


func _tell() -> void:
	_on.note = "%s · 상대 %s" % [_rules.tables[_choice.table]["name"], _rules.tribes[_choice.foe()]]
	_on.queue_redraw()
	for b in chips:
		b.queue_redraw()


func _paint_chip(b: Button, i: int) -> void:
	var on := i == _kind
	var color: Color = KINDS[i][2]
	b.draw_style_box(Style.box(color if on else Color(LobbyHead.GLASS, 0.82), 14, color, 2), Rect2(0, 8, b.size.x, 28))
	var text := "%s %d" % [KINDS[i][1], _cards(i).size()]
	var ink := Style.CARD if on else Style.INK
	var x := (b.size.x - Style.wide(text, 14) - 15) / 2
	b.draw_style_box(Style.box(ink if on else color, 3), Rect2(x, 17.5, 9, 9))
	Style.write(b, text, Vector2(x + 15, 22), 14, ink, 0)


func _paint_pass(b: Button) -> void:
	b.draw_style_box(Style.box(Color("4a3290").lightened(0.12 if b.is_pressed() else 0.0), 14, Style.SAND, 2), Rect2(Vector2.ZERO, b.size))
	Style.icon(b, "star", Vector2(39, 25), 28, Color("ffdf7e"))
	Style.write(b, "별빛 패스", Vector2(39, 49), 13, Style.CREAM)
