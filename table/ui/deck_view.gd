class_name DeckView
extends PlainPage
## Which deck to play with, and every card that is in it. The own deck is made on a page of its own.

const SIGNS := {Choice.OWN: "cards", Choice.CHANCE: "auto"}
const HIGH := 50.0
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _cards := VBoxContainer.new()
var _picks: Array[Button] = []
var _done: GoldButton
var _shown: String ## the deck whose cards lie here; one that is still locked can be looked at
var craft: GoldButton ## leads to where the own deck is made
var _castle: Button
var slots: Array[Button] = []


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile) -> void:
	super("나의 군단")
	_choice = choice
	_rules = rules
	_faces = faces
	_me = me
	_low = 122
	var g := grid(2, 8, false)
	for key: String in choice.decks():
		var b := Style.bare(_pick.bind(key))
		b.custom_minimum_size = Vector2(196, HIGH)
		b.mouse_filter = MOUSE_FILTER_PASS
		b.draw.connect(_paint_pick.bind(b, key))
		_picks.append(b)
		g.add_child(b)
	_cards.add_theme_constant_override("separation", 5)
	column.add_theme_constant_override("separation", 5)
	column.add_child(_castle_row())
	column.add_child(_cards)
	_done = GoldButton.new("이 덱으로", "", func() -> void:
		if Gate.stage(me, "craft"): # only to be looked at
			go.emit("craft")
			return
		if _choice.can(_shown):
			go.emit("back"))
	add_child(_done)
	choice.changed.connect(_fill)
	me.changed.connect(func() -> void: _castle.queue_redraw())
	_shown = choice.deck
	_fill()


func open() -> void:
	super()
	_shown = _choice.deck
	_fill()


## Lays out the cards of this deck without taking it
func look(key: String) -> void:
	_shown = key
	_fill()


func _place() -> void:
	super()
	lay(_done, Rect2(size.x / 2 - 150, size.y - 106, 300, 70))


func _pick(key: String) -> void:
	_shown = key
	if _choice.can(key):
		_choice.take_deck(key)
	else:
		_fill()


func _paint_pick(b: Button, key: String) -> void:
	var on := key == _shown
	var can := _choice.can(key)
	if on:
		Goth.light(b, b.size / 2, b.size.x * 0.6, 0.35)
	Goth.plate(b, Rect2(Vector2.ZERO, b.size), Color("2c5a48") if on else Color("22302f"), Color("0f2a20") if on else Color("0f1617"), 0.12 if b.is_pressed() else 0.0)
	var mid := b.size.y / 2
	if SIGNS.has(key):
		Style.icon(b, SIGNS[key], Vector2(38, mid), 25, Goth.PALE if can else Style.SOFT)
	else:
		Goth.sign_(b, key, Vector2(38, mid), 34, Color.WHITE if can else Color(0.5, 0.5, 0.55))
	Style.write(b, _choice.deck_name(key), Vector2(60, mid), Style.fit(_choice.deck_name(key), 16, b.size.x - 60 - (48 if key == _choice.deck else 22 if can else 64 if _choice.missing(key) else 74)), Style.CREAM if can else Style.SOFT, 0)
	if key == _choice.deck:
		Style.icon(b, "yes", Vector2(b.size.x - 34, mid), 19, Goth.PALE)
	elif not can:
		var n: int = _choice.missing(key).size()
		Style.write(b, "%d/%d" % [_choice.size_of_deck() - n, _choice.size_of_deck()] if n else "잠김", Vector2(b.size.x - 28, mid), 13, Color("b9ae93"), 1)


func _fill() -> void:
	for b in _picks:
		b.queue_redraw()
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()
	_done.disabled = not _choice.can(_shown)
	_done.modulate = Color(0.55, 0.55, 0.6) if _done.disabled else Color.WHITE
	_done.say("카드가 더 필요합니다" if _done.disabled else "이 덱으로")
	var own := column
	column = _cards # heads and rows go there
	if _shown == Choice.CHANCE:
		head("auto", "판마다 새로 섞습니다")
		_tell(Words.of("가진 카드에서 유닛 %d장과 공격 마법 1장, 부여마법 %d장, 땅 %d장을 그때그때 받고, 이번 판에만 쓰는 강한 카드가 한 장 더 들어옵니다. 무엇이 나올지는 시작해야 압니다.") % [_rules.hand - 1, _rules.charms, _rules.grounds]
			+ ("" if _choice.can(_shown) else Words.of(" 유닛을 %d장 모으고 그중 마나 5 이상이 한 장 있으면 열립니다.") % (_rules.hand + 2)))
		var g := grid(4)
		for i in _rules.hand:
			var back := Control.new()
			back.custom_minimum_size = CardCell.FACE
			back.mouse_filter = MOUSE_FILTER_IGNORE
			back.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			back.draw.connect(func() -> void: Style.picture(back, CardBack.now(), Rect2(Vector2.ZERO, back.size), 6))
			g.add_child(back)
	else:
		if _shown == Choice.OWN:
			_slots()
			craft = GoldButton.new("덱 편집", "cards", go.emit.bind("craft"))
			craft.mouse_filter = MOUSE_FILTER_PASS
			craft.custom_minimum_size.y = 60
			column.add_child(craft)
		elif not _choice.can(_shown):
			_tell(Words.of("어두운 카드 %d장을 카드팩에서 얻으면 이 덱이 열립니다.") % _choice.missing(_shown).size())
		var cards := _choice._list(_shown, "cards")
		_bonds(cards + _choice._list(_shown, "lands"))
		var magic := cards.filter(_choice._is_charm)
		var others := cards.filter(func(id: String) -> bool: return id not in magic)
		head("cards", Words.of("손패 %d장") % others.size())
		_row(others, 4)
		head("magic", Words.of("부여마법 %d장") % magic.size())
		_row(magic, 5)
		head("land", Words.of("땅 %d장") % _rules.grounds, Style.MINT)
		_row(_choice._list(_shown, "lands"), 5)
	column = own
	_fit_grids()


## The own decks side by side; the levels of the account open more of them
func _slots() -> void:
	slots.clear()
	var g := grid(3, 8, false)
	var opens := [1] + Ranks.slot_levels()
	for i in opens.size():
		var free := i < Ranks.slots(_me)
		var b := Style.bare(func() -> void:
			if free:
				_choice.turn_to(i)
			else:
				go.emit("ranks"))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(128, 44)
		b.draw.connect(func() -> void:
			var on := i == _me.slot
			Goth.plate(b, Rect2(Vector2.ZERO, b.size), Color("ffe9a6") if on else Color("22302f"), Color("c78f35") if on else Color("0f1617"), 0.12 if b.is_pressed() else 0.0)
			var text := Words.of("%d번 덱") % (i + 1) if free else Words.of("레벨 %d") % int(opens[i])
			var mid := b.size / 2 + Vector2(0 if free else 10, 0)
			Style.write(b, text, mid, Style.fit(text, 15, 88), Goth.INK if on else Style.CREAM if free else Color("b9ae93"))
			if not free:
				Style.icon(b, "lock", Vector2(mid.x - Style.wide(text, 15) / 2 - 14, mid.y), 15, Color("b9ae93")))
		slots.append(b)
		g.add_child(b)


## The castle that goes with the deck; a tap leads to the others
func _castle_row() -> Button:
	_castle = Style.bare(func() -> void: go.emit("castle"))
	_castle.mouse_filter = MOUSE_FILTER_PASS
	_castle.custom_minimum_size.y = 62
	_castle.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, _castle.size)
		Goth.panel(_castle, r, 20, Color("6a4a1a") if _castle.is_pressed() else Color("33413f"), Color("0c1213"), 0)
		Style.picture(_castle, CastleView.picture(_me.castle), Rect2(9, 8, 66, 46), 8, Color.WHITE, 1, Vector2(0.5, 0.3))
		Style.write(_castle, "캐슬", Vector2(88, 20), 12, Goth.GILT, 0)
		var name_ := Castles.name_of(_me.castle)
		Style.write(_castle, name_, Vector2(88, 40), Style.fit(name_, 17, r.size.x - 200), Style.CREAM, 0)
		Style.write(_castle, Words.of("레벨 %d") % _me.castle_level(_me.castle), Vector2(r.size.x - 48, 31), 14, Goth.PALE, 1)
		Style.icon(_castle, "right", Vector2(r.size.x - 26, 31), 20, Style.SAND))
	return _castle


## Which peoples of this deck can grow stronger together: how many kinds there are, and what two and three of them give
func _bonds(cards: Array) -> void:
	head("swords", "덱의 성향")
	var lean := Control.new()
	lean.custom_minimum_size.y = 44
	lean.mouse_filter = MOUSE_FILTER_IGNORE
	lean.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, lean.size)
		Goth.panel(lean, r, 16, Color("2a3536"), Color("0f1617"), 0.1)
		Lean.paint(lean, r.grow_individual(-14, 0, -14, 0), cards, _rules))
	column.add_child(lean)
	head("up", "종족 시너지")
	for tribe: String in _rules.tribes:
		var n := cards.filter(func(id: String) -> bool: return _rules.cards[id].is_unit() and _rules.cards[id].tribe == tribe).size()
		if not n:
			continue
		var row := Control.new()
		row.custom_minimum_size.y = 58
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var need: Array = _rules.bonds["need"]
		var level := 2 if n >= need[1] else 1 if n >= need[0] else 0
		var ink: Color = Crest.INK[tribe]
		row.draw.connect(func() -> void:
			var r := Rect2(Vector2.ZERO, row.size)
			Goth.panel(row, r, 18, ink.darkened(0.62) if level else Color("22282a"), Color("0b1011"), 0)
			if level:
				Goth.light(row, Vector2(32, 29), 34, 0.45, ink)
			Goth.sign_(row, tribe, Vector2(32, 29), 42, Color.WHITE if level else Color(0.5, 0.5, 0.55))
			var title := "%s · %s" % [Words.of(_rules.bonds[tribe]["name"]), Words.of(_rules.tribes[tribe])]
			Style.write(row, title, Vector2(60, 19), Style.fit(title, 15, r.size.x - 160), Style.CREAM if level else Style.SOFT, 0)
			var line := Boons.bond_line(_rules, tribe)
			Style.write(row, line, Vector2(60, 40), Style.fit(line, 13, r.size.x - 76, Style.TEXT), ink if level else Style.SOFT, 0, 0, Style.TEXT)
			var kinds := Words.of("%d종") % n
			for i in 3: # how many are there of the three that it takes
				row.draw_circle(Vector2(r.size.x - 58 - Style.wide(kinds, 13) + i * 14, 19), 5, ink if i < n else Color(1, 1, 1, 0.16), true, -1, true)
			Style.write(row, kinds, Vector2(r.size.x - 14, 19), 13, Style.CREAM, 1))
		column.add_child(row)
	_tell("같은 종족의 서로 다른 유닛이 전장에 2종, 3종 함께 있으면 켜집니다.")


func _tell(text: String) -> void:
	var l := Style.label(text, 15, Color("d6cdb6"), Style.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(l)


func _row(cards: Array, columns: int) -> void:
	var g := grid(columns)
	for id: String in cards:
		g.add_child(CardCell.new(_rules.cards[id], _faces, asked.emit, _me, null, _choice.growth))
