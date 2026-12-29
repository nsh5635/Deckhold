class_name ShopView
extends MenuView
## The shop: packs of cards for gold or gems, then gems, then gold for gems. What there is and what it costs stands in
## data/shop.json. Nothing here takes real money.

signal bought(key: String, packs: Array) ## each pack a list of card, grade, and whether it is the first of its kind

const MANY := 10
const GAP := 8.0
var odds: OddsSheet
var buys: Dictionary[String, Button] = {} ## "human 10", "gold 0" ...
var signs: Dictionary[String, Button] = {} ## the question marks
var _me: Profile
var _packs: Packs
var _purse: Purse
var _dice := RandomNumberGenerator.new()
var _said := "" ## a word over the bar below, and how long it stays
var _said_for: float
var _over := Control.new()


func _init(me: Profile, packs: Packs, rules: Rules) -> void:
	super("", "shop")
	_me = me
	_packs = packs
	column.add_theme_constant_override("separation", int(GAP))
	_heading("카드팩")
	var all: Array = packs.data["packs"]
	_add_pack(column, all[0], Vector2(360, 196))
	var g := grid(2, int(GAP), false)
	for p: Dictionary in all.slice(1):
		_add_pack(g, p, Vector2(204, 274))
	_heading("캐슬")
	_add_castles()
	_heading("보석")
	_add_tiles(packs.data["gems"], "", Color("1f5a3c"), Color("0a1c13"))
	_heading("금화")
	_add_tiles(packs.data["gold"], "gems", Color("6a4a1a"), Color("1f1407"))
	var last := Style.label("값과 확률은 아직 예시입니다", 13, Color("b9ae93"), Style.TEXT)
	last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last.custom_minimum_size.y = 40
	column.add_child(last)
	_purse = Purse.new(me)
	add_child(_purse)
	_purse.go.connect(_from_purse)
	_over.set_anchors_preset(PRESET_FULL_RECT)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_paint_said)
	add_child(_over)
	odds = OddsSheet.new(packs, rules)
	add_child(odds)


func _room() -> Vector2:
	return ScreenFit.column(size.x, 10)


func _place() -> void:
	super()
	var at := ScreenFit.column(size.x, 12)
	lay(_purse, Rect2(at.x, ScreenFit.top, at.y, Purse.HIGH))


func open() -> void:
	super()
	odds.hide()
	_said_for = 0


func _process(dt: float) -> void:
	if _said_for > 0:
		_said_for -= dt
		_over.queue_redraw()


## Down to the shelf with what was asked for
func _from_purse(where: String) -> void:
	if where != "shop":
		go.emit(where)
		return
	var to := _scroll.get_v_scroll_bar().max_value
	create_tween().tween_property(_scroll, "scroll_vertical", int(to), 0.5).set_trans(Tween.TRANS_CUBIC)


func _heading(text: String) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = 42
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: Goth.heading(c, text, c.size / 2, c.size.x - 24))
	column.add_child(c)


## One pack lies beside its words, or, on a narrow panel, below them
func _add_pack(to: Container, p: Dictionary, s: Vector2) -> void:
	var key: String = p["key"]
	var flat := s.x > 300
	var c := Control.new()
	c.custom_minimum_size = s
	c.mouse_filter = MOUSE_FILTER_PASS
	c.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	to.add_child(c)
	var ask := Style.bare(func() -> void: odds.tell(key))
	ask.mouse_filter = MOUSE_FILTER_PASS
	ask.draw.connect(func() -> void:
		var m := ask.size / 2
		if ask.is_pressed():
			Goth.light(ask, m, 26, 0.9)
		for q: Array in [[13.0, Goth.GILT], [11.0, Color("20282b")]]:
			ask.draw_circle(m, q[0], q[1], true, -1, true)
		Style.write(ask, "?", m, 15, Goth.PALE))
	signs[key] = ask
	c.add_child(ask)
	var few: Array[Button] = []
	for n: int in [1, MANY]:
		var b := PriceButton.new(p["pay"], int(p["price"]) * n, _buy.bind(p, n))
		few.append(b)
		buys["%s %d" % [key, n]] = b
		c.add_child(b)
	c.draw.connect(func() -> void:
		var w := c.size.x
		Goth.panel(c, Rect2(Vector2.ZERO, c.size), 52 if flat else 44, Color(p["inside"]), Color(p["outside"]), 0.16)
		var t := Goth.art("pack_" + key)
		if flat:
			Goth.ware(c, t, Rect2(27, 19, 101, 158))
			var x := 146.0
			Goth.serif(c, p["name"], Vector2(x, 40), Style.fit(p["name"], 24, w - x - 60, Goth.SERIF), Goth.PALE, 0)
			Style.write(c, p["tell"], Vector2(x, 66), 13, Color("e2dac5"), 0, 0.6, Style.TEXT)
			Style.write(c, _promise(), Vector2(x, 87), Style.fit(_promise(), 13, w - x - 20, Style.TEXT), Color("e2dac5"), 0, 0.6, Style.TEXT)
		else:
			Goth.serif(c, p["name"], Vector2(w / 2, 35), Style.fit(p["name"], 21, w - 84, Goth.SERIF))
			Style.write(c, p["tell"], Vector2(w / 2, 57), 12, Color("e2dac5"), 0.5, 0.6, Style.TEXT)
			Goth.ware(c, t, Rect2(w / 2 - 45, 69, 90, 132))
		for i in 2:
			Style.write(c, Words.of("%d팩") % [1, MANY][i], few[i].position + Vector2(few[i].size.x / 2, -7 if not flat else -10), 12, Color("d9cba6"), 0.5, 0.6))
	c.resized.connect(func() -> void:
		var w := c.size.x
		lay(ask, Rect2(w - 52, 8, 44, 44) if flat else Rect2(w - 46, 4, 40, 40))
		var x := 142.0 if flat else 15.0
		var half := (w - x - (28.0 if flat else 15.0) - 5) / 2
		for i in 2:
			lay(few[i], Rect2(x + i * (half + 5), 130, half, 44) if flat else Rect2(x + i * (half + 5), 224, half, 36))
		c.queue_redraw())


func _promise() -> String:
	return Words.of("카드 %d장 · %s 이상 1장 보장") % [_packs.size, Words.of(_packs.grades[_packs.least]["name"])]


## pay: what they cost; "" for what will cost real money one day and is not sold now
func _add_tiles(list: Array, pay: String, inside: Color, outside: Color) -> void:
	var g := grid(3, int(GAP), false)
	for i in list.size():
		var ware: Dictionary = list[i]
		var c := Control.new()
		c.custom_minimum_size = Vector2(134, 186)
		c.mouse_filter = MOUSE_FILTER_PASS
		c.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var b := PriceButton.new(pay, int(ware.get("gems", 0)), _change.bind(ware) if pay else _say.bind("보석 판매는 아직 준비 중입니다"))
		buys["%s %d" % ["gold" if pay else "gems", i]] = b
		c.add_child(b)
		c.draw.connect(func() -> void:
			var w := c.size.x
			Goth.panel(c, Rect2(Vector2.ZERO, c.size), 36, inside, outside, 0.12)
			Goth.ware(c, Goth.art(ware["picture"]), Rect2(w / 2 - 52, 16, 104, 84))
			Style.write(c, Profile.number(int(ware["count"])), Vector2(w / 2, 119), 18, Color("fff3d2"), 0.5, 0.8))
		c.resized.connect(func() -> void:
			lay(b, Rect2(12, 137, c.size.x - 24, 36))
			c.queue_redraw())
		g.add_child(c)


## The castles; one that is owned already comes as a double and helps it grow
func _add_castles() -> void:
	var g := grid(2, int(GAP), false)
	for key: String in Castles.keys():
		var c := Control.new()
		c.custom_minimum_size = Vector2(204, 212)
		c.mouse_filter = MOUSE_FILTER_PASS
		c.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var b := PriceButton.new("gold", int(Castles.data["price"]), _build.bind(key))
		buys["castle " + key] = b
		c.add_child(b)
		c.draw.connect(func() -> void:
			var w := c.size.x
			Goth.panel(c, Rect2(Vector2.ZERO, c.size), 36, Color("33413f"), Color("0c1213"), 0)
			Style.picture(c, CastleView.picture(key), Rect2(12, 12, w - 24, 112), 10, Color.WHITE, 1, Vector2(0.5, 0.3))
			Goth.sign_(c, key, Vector2(31, 31), 30)
			var name_ := Castles.name_of(key)
			Style.write(c, name_, Vector2(w / 2, 139), Style.fit(name_, 15, w - 24), Style.CREAM)
			var n: int = _me.castles.get(key, 0)
			Style.write(c, Words.of("가진 수 %d") % n if n else "아직 없음", Vector2(w / 2, 156), 12, Color("d6cdb6"), 0.5, 0, Style.TEXT))
		c.resized.connect(func() -> void:
			lay(b, Rect2(20, 166, c.size.x - 40, 36))
			c.queue_redraw())
		_me.changed.connect(c.queue_redraw)
		g.add_child(c)


func _build(key: String) -> void:
	if not _me.pay("gold", int(Castles.data["price"])):
		_say("금화가 모자랍니다. 전투에서 이기면 모입니다")
		return
	Castles.gain(_me, key)
	Tally.note("castle_gain", {"castle": key})
	_me.keep()
	Sound.play("castle")
	_say(Words.of("%s: 이제 %d개") % [Words.of(Castles.name_of(key)), _me.castles[key]])


func _buy(p: Dictionary, n: int) -> void:
	if not _me.pay(p["pay"], int(p["price"]) * n):
		_say("금화가 모자랍니다. 전투에서 이기면 모입니다" if p["pay"] == "gold" else "보석이 모자랍니다. 전투에서 이기면 모입니다")
		return
	var packs := []
	for i in n: # they are in the collection before the first is torn open: nothing is lost if the game is closed
		var pack: Array[Dictionary] = []
		for id in _packs.open(p["key"], _dice):
			pack.append({"card": id, "grade": _packs.grade(id), "fresh": not _me.cards.has(id)})
			_me.gain([id])
		packs.append(pack)
	_me.opened += n
	_me.keep()
	Sound.play("coin")
	Tally.note("pack_open", {"pack": p["key"], "count": n, "paid": p["pay"], "price": int(p["price"]) * n})
	bought.emit(p["key"], packs)


## Gems into gold
func _change(ware: Dictionary) -> void:
	if not _me.pay("gems", int(ware["gems"])):
		_say("보석이 모자랍니다. 전투에서 이기면 모입니다")
		return
	_me.gold += int(ware["count"])
	_me.keep()
	Sound.play("coin")
	_say(Words.of("금화 %s을 받았습니다") % Profile.number(int(ware["count"])))


func _say(text: String) -> void:
	_said = text
	_said_for = 2.2
	_over.queue_redraw()


func _paint_said() -> void:
	if _said_for <= 0:
		return
	var k := minf(1, _said_for / 0.3)
	var px := Style.fit(_said, 15, size.x - 100)
	var wide := Style.wide(_said, px) + 90
	var r := Rect2((size.x - wide) / 2, size.y - NavBar.HIGH - 62, wide, 46)
	_over.modulate.a = k
	Goth.plate(_over, r, Color("33413f"), Color("0c1213"))
	Style.write(_over, _said, r.get_center(), px, Style.CREAM)
