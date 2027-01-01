class_name CraftView
extends PlainPage
## The own deck is made here. Its places lie above in three groups, each with its name and how many it holds: units and
## attack magic, enchantments, lands. Below is a shelf with all other owned cards, one tab for each kind. A card is touched
## and then put in with a button, or drawn up with the finger; out the same way. What is missing is always said in words.
## The deck is kept at once whenever it is whole; while a place is free the last whole one stays.

const GAP := 6.0
const LABEL := 24.0 ## a line with the name of a group
const BETWEEN := 14.0 ## enchantments and lands
const START := 12.0 ## so far a finger moves before it is known what it wants
const KINDS: Array[String] = ["unit", "magic", "aura", "land"]
const NAMES := {"unit": ["유닛", "swords"], "magic": ["공격 마법", "magic"], "aura": ["부여마법", "star"], "land": ["땅", "land"]}
const INKS := {"unit": Goth.PALE, "magic": Style.CORAL, "aura": Color("c9a6ff"), "land": Style.MINT}
const SHORT := {"human": "인간", "elf": "엘프", "goblin": "고블린", "dark": "어둠"}
const LIFT := Vector2(118, 165) ## a card in the hand
const FLOW := 5.0 ## how fast the shelf comes to rest

enum {REST, DOWN, SLIDE, CARRY}

var table: Array = [] ## what lies at each place, "" for nothing; the last ones are for lands
var tabs: Dictionary[String, Button] = {}
var peoples: Dictionary[String, Button] = {} ## "" for all of them
var done: GoldButton
var fill: GoldButton ## puts in what is missing
var put_in: GoldButton ## the three for the touched card
var take_out: GoldButton
var tell: GoldButton
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _board := Control.new() ## the places
var _big := Vector2.ONE ## a place for a unit
var _small := Vector2.ONE ## one of the others
var _strip := Control.new() ## what the deck comes to
var _shelf := Control.new()
var _row := Control.new() ## what moves on the shelf
var _over := Control.new() ## lights, above the cards
var _cells: Dictionary[String, CardCell] = {}
var _on_shelf: Array = []
var _kind := KINDS[0]
var _people := ""
var _held := "" ## the touched card
var _state := REST
var _from := Vector2() ## where the finger came down
var _was := 0.0 ## where the shelf was then
var _speed := 0.0
var _card := "" ## the one under the finger
var _seat := -1 ## the place it came from, -1 for the shelf
var _aim := -1 ## the place it would take now
var _finger := Vector2()
var _time := 0.0
var _lit := -1 ## the place that was filled last
var _glow := 0.0


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile) -> void:
	super("덱 편집")
	_choice = choice
	_rules = rules
	_faces = faces
	_me = me
	home = "deck"
	_scroll.hide()
	_shelf.clip_contents = true
	_shelf.add_child(_row)
	for c: Control in [_board, _strip, _shelf, _row, _over]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if c != _row:
			add_child(c)
	_board.draw.connect(_paint_board)
	_strip.draw.connect(_paint_strip)
	_shelf.draw.connect(_paint_shelf)
	_over.draw.connect(_paint_over)
	for key in KINDS:
		var b := Style.bare(_turn.bind(key))
		b.draw.connect(_paint_tab.bind(b, key))
		tabs[key] = b
		add_child(b)
	for tribe: String in [""] + rules.tribes.keys():
		var b := Style.bare(_only.bind(tribe))
		b.draw.connect(_paint_people.bind(b, tribe))
		peoples[tribe] = b
		add_child(b)
	done = GoldButton.new("이 덱으로", "", func() -> void:
		if whole():
			_choice.take_deck(Choice.OWN)
			go.emit("back"))
	add_child(done)
	fill = GoldButton.new("자동으로 채우기", "", _fill_up)
	put_in = GoldButton.new("덱에 넣기", "", func() -> void: put(_held, _place_for(_held)))
	take_out = GoldButton.new("덱에서 빼기", "", func() -> void: take(table.find(_held)))
	tell = GoldButton.new("카드 설명", "", func() -> void: asked.emit(_held))
	for b: Button in [fill, put_in, take_out, tell]:
		add_child(b)
	move_child(_over, -1)
	_over.z_index = 2
	choice.changed.connect(func() -> void:
		if visible and whole() and not _same():
			_begin())


func open() -> void:
	super()
	_begin()


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_clear() # its pictures go with the page


func whole() -> bool:
	return "" not in table


func _same() -> bool:
	return table.all(func(id: String) -> bool: return id in _me.own_cards or id in _me.own_lands)


func _clear() -> void:
	for c: CardCell in _cells.values():
		c.get_parent().remove_child(c)
		c.queue_free()
	_cells.clear()


## Lays the deck out as it was kept last
func _begin() -> void:
	_clear()
	table = _me.own_cards + _me.own_lands
	_state = REST
	_card = ""
	_held = ""
	_lit = -1
	_glow = 0
	_turn(_kind)


func _turn(key: String) -> void:
	_kind = key
	_back_to_start()


func _only(tribe: String) -> void:
	_people = tribe
	_back_to_start()


func _back_to_start() -> void:
	_row.position.x = 0
	_speed = 0
	if _held not in table:
		_held = ""
	_sort_out()


func _kind_of(id: String) -> String:
	var c := _rules.cards[id]
	return "land" if c.land else "aura" if c.aura else "magic" if c.spell else "unit"


## The group of a place: 0 units and attack magic, 1 enchantments, 2 lands
func _group(seat: int) -> int:
	return 0 if seat < _rules.hand else 1 if seat < _rules.hand + _rules.charms else 2


func _group_of(id: String) -> int:
	return [0, 0, 1, 2][KINDS.find(_kind_of(id))]


## Whether the card may lie there. An enchantment stays among its like; a unit may take one of their places if enough are left
func _takes(seat: int, id: String) -> bool:
	return _choice.fits(table, seat, id) and _group_of(id) <= _group(seat)


## The free place in the card's own group, -1 for none
func _place_for(id: String) -> int:
	for i in table.size():
		if not table[i] and _group(i) == _group_of(id) and _takes(i, id):
			return i
	return -1


func _free_in(group: int) -> int:
	return range(table.size()).filter(func(i: int) -> bool: return not table[i] and _group(i) == group).size()


## The owned cards that are not in the deck, the cheapest first
func _free(key: String) -> Array:
	var list: Array = _me.owned(_rules.cards.keys()).filter(func(id: String) -> bool:
		return id not in table and _kind_of(id) == key and (not _people or not _by_people(key) or _rules.cards[id].tribe == _people))
	list.sort_custom(func(a: String, b: String) -> bool: return [_rules.cards[a].cost, a] < [_rules.cards[b].cost, b])
	return list


func _by_people(key: String) -> bool:
	return key in ["unit", "aura"]


## Every card to where it belongs now
func _sort_out() -> void:
	_on_shelf = _free(_kind)
	var seen := table.filter(func(id: String) -> bool: return id != "") + _on_shelf
	for id: String in _cells.keys():
		if id not in seen:
			_cells[id].queue_free()
			_cells[id].get_parent().remove_child(_cells[id])
			_cells.erase(id)
	for id: String in seen:
		if not _cells.has(id):
			var c := CardCell.new(_rules.cards[id], _faces, asked.emit, _me, null, _choice.growth)
			c.mouse_filter = MOUSE_FILTER_IGNORE # the page itself feels the finger
			c.custom_minimum_size = Vector2.ZERO # as small as its place
			_cells[id] = c
		var home_: Control = _board if id in table else _row
		if _cells[id].get_parent() != home_:
			if _cells[id].get_parent():
				_cells[id].get_parent().remove_child(_cells[id])
			home_.add_child(_cells[id])
	_offer()
	_place()


## Which buttons stand at the foot: those of the touched card, or the way on
func _offer() -> void:
	var held := _held != ""
	done.visible = whole() and not held
	fill.visible = not whole() and not held
	put_in.visible = held and _held not in table and _place_for(_held) >= 0
	take_out.visible = held and _held in table
	tell.visible = held


func _place() -> void:
	super()
	var at := ScreenFit.column(size.x, 12)
	var y := ScreenFit.top + HEAD + 2
	var foot := size.y - 74
	var mid := size.x / 2
	lay(done, Rect2(mid - 130, foot, 260, 60))
	lay(fill, Rect2(mid - 130, foot, 260, 60))
	var two := put_in.visible or take_out.visible
	for b: Button in [put_in, take_out]:
		lay(b, Rect2(mid - 178, foot + 3, 172, 54))
	lay(tell, Rect2(mid + 6 if two else mid - 86, foot + 3, 172, 54))
	var room := size.y - 82 - y - 26 - 46 - 38
	var line := ceili(_rules.hand / 2.0) # two rows of units, and one of all the others
	var last := _rules.charms + _rules.grounds
	var fixed := GAP * 2 + LABEL * 2 + 4
	var grow := 1.4 * (2.0 / line + 1.0 / last) # the height that comes with each point of width
	var wide := minf(at.y, (room * 0.56 - fixed) / grow + GAP * line)
	_big = Vector2(1, 1.4) * (wide - GAP * (line - 1)) / line
	_small = Vector2(1, 1.4) * (wide - GAP * (last - 2) - BETWEEN) / last
	lay(_board, Rect2(mid - wide / 2, y, wide, fixed + _big.y * 2 + _small.y))
	for i in table.size():
		if table[i]:
			lay(_cells[table[i]], _seat_rect(i))
	y = _board.position.y + _board.size.y + 2
	lay(_strip, Rect2(at.x, y, at.y, 24))
	y += 28
	var part := at.y / KINDS.size()
	for i in KINDS.size():
		lay(tabs[KINDS[i]], Rect2(at.x + part * i + 2, y, part - 4, 42))
	y += 46
	part = at.y / peoples.size()
	for i in peoples.size():
		var b: Button = peoples.values()[i]
		b.visible = _by_people(_kind)
		lay(b, Rect2(at.x + part * i + 2, y, part - 4, 32))
	if _by_people(_kind):
		y += 36
	lay(_shelf, Rect2(0, y, size.x, size.y - 82 - y))
	var rows := 2 if _shelf.size.y > 190 else 1
	var tall := minf((_shelf.size.y - 34 - GAP * (rows - 1)) / rows, 150)
	var each := Vector2(tall / 1.4, tall)
	var column_ := at.x
	for i in _on_shelf.size():
		lay(_cells[_on_shelf[i]], Rect2(column_ + i / rows * (each.x + GAP), 4 + i % rows * (tall + GAP), each.x, each.y))
	_row.size = Vector2(column_ * 2 + ceilf(_on_shelf.size() / float(rows)) * (each.x + GAP) - GAP, _shelf.size.y)
	_slide(_row.position.x)
	lay(_over, Rect2(Vector2.ZERO, size))
	_renew()


func _renew() -> void:
	for c: Control in [_board, _strip, _shelf, _over] + tabs.values() + peoples.values():
		c.queue_redraw()


## Units in two rows, below them the enchantments and, a little apart, the lands
func _seat_rect(i: int) -> Rect2:
	if _group(i) == 0:
		var line := ceili(_rules.hand / 2.0)
		return Rect2(Vector2(i % line * (_big.x + GAP), LABEL + i / line * (_big.y + GAP)), _big)
	var n := i - _rules.hand
	return Rect2(Vector2(n * (_small.x + GAP) + (BETWEEN - GAP if _group(i) == 2 else 0.0), LABEL * 2 + _big.y * 2 + GAP + 4), _small)


func seat_at(i: int) -> Rect2:
	var r := _seat_rect(i)
	return Rect2(_board.global_position + r.position, r.size)


# ---- the finger

func _slide(x: float) -> void:
	_row.position.x = clampf(x, minf(0, size.x - _row.size.x), 0)


## The card under this point: its name and its place, -1 for the shelf
func _under(p: Vector2) -> Array:
	for i in table.size():
		if table[i] and seat_at(i).has_point(global_position + p):
			return [table[i], i]
	if _shelf.get_rect().has_point(p):
		for id: String in _on_shelf:
			if _cells[id].get_global_rect().has_point(global_position + p):
				return [id, -1]
	return ["", -1]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var hit := _under(e.position)
			_card = hit[0]
			_seat = hit[1]
			_from = e.position
			_finger = e.position
			_was = _row.position.x
			_speed = 0
			_state = DOWN
		elif _state != REST:
			_let_go()
	elif e is InputEventMouseMotion and _state != REST:
		_finger = e.position
		var way := _finger - _from
		if _state == DOWN and way.length() > START:
			if _card and (_seat >= 0 or absf(way.y) > absf(way.x) * 0.8):
				_carry()
			elif _shelf.get_rect().has_point(_from):
				_state = SLIDE
		if _state == SLIDE:
			_slide(_was + way.x)
			_speed = e.velocity.x
		elif _state == CARRY:
			_seek()
			_renew()


func _carry() -> void:
	_state = CARRY
	_cells[_card].modulate.a = 0.25
	Sound.play("flick")
	_feel(12)


## Which place the card in the hand would take: the nearest that fits, once it is over the deck
func _seek() -> void:
	var was := _aim
	_aim = -1
	if _seat < 0 and _finger.y < _strip.position.y + _strip.size.y:
		var near := INF
		for i in table.size():
			if _takes(i, _card):
				var far := seat_at(i).get_center().distance_to(global_position + _finger) - (1000.0 if not table[i] and _never_near() else 0.0)
				if far < near:
					near = far
					_aim = i
	if _aim != was and _aim >= 0:
		_feel(8)


## Not right over a card: then a free place comes first
func _never_near() -> bool:
	return not range(table.size()).any(func(i: int) -> bool: return table[i] and _takes(i, _card) and seat_at(i).grow(-4).has_point(global_position + _finger))


func _let_go() -> void:
	var state := _state
	_state = REST
	if state == CARRY:
		_cells[_card].modulate.a = 1
		if _aim >= 0:
			put(_card, _aim)
		elif _seat >= 0 and _finger.y > _strip.position.y:
			take(_seat)
		_aim = -1
		_renew()
	elif state == DOWN and _card and _finger.distance_to(_from) < START:
		_touch(_card)
	elif state == DOWN and _finger.distance_to(_from) < START:
		_touch_free(global_position + _finger)
	_card = ""


## A card is touched: one of the deck while a card of the shelf is held changes places with it, otherwise it is the held one
func _touch(id: String) -> void:
	var seat := table.find(id)
	if seat >= 0 and _held and _held not in table and _takes(seat, _held):
		put(_held, seat)
		return
	_held = "" if id == _held else id
	Sound.play("tap")
	_sort_out()


## A free place is touched: the held card goes there, or the shelf shows what belongs there
func _touch_free(p: Vector2) -> void:
	for i in table.size():
		if not table[i] and seat_at(i).has_point(p):
			if _held and _held not in table and _takes(i, _held):
				put(_held, i)
			else:
				_held = ""
				_turn(["unit", "aura", "land"][_group(i)])
			return
	if _held:
		_held = ""
		_sort_out()


## Puts owned cards into all free places: of the people that the deck has most of, the higher levels first
func _fill_up() -> void:
	var count := func(tribe: String) -> int: return table.filter(func(id: String) -> bool: return id and _rules.cards[id].tribe == tribe).size()
	for i in table.size():
		if table[i]:
			continue
		var all: Array = _me.owned(_rules.cards.keys()).filter(func(id: String) -> bool: return _kind_of(id) != "magic" and _takes(i, id))
		var list := all.filter(func(id: String) -> bool: return _group_of(id) == _group(i))
		if not list: # who has no more enchantments gets a unit there
			list = all
		list.sort_custom(func(a: String, b: String) -> bool:
			return [count.call(_rules.cards[a].tribe), _me.level_of(a), a] > [count.call(_rules.cards[b].tribe), _me.level_of(b), b])
		if list:
			table[i] = list[0]
	Sound.play("lay")
	_feel(30)
	_held = ""
	_sort_out()
	if whole():
		_choice.settle(table)


## A card of the shelf takes this place; the one that lay there goes back to the shelf
func put(card: String, seat: int) -> void:
	if seat < 0 or not _takes(seat, card):
		return
	table[seat] = card
	_held = ""
	_lit = seat
	_glow = 1
	Sound.play("lay")
	_feel(30)
	_sort_out()
	if whole():
		_choice.settle(table)


## Leaves its place empty
func take(seat: int) -> void:
	_kind = _kind_of(table[seat]) # the shelf shows what can come instead
	table[seat] = ""
	_held = ""
	Sound.play("tap")
	_feel(12)
	_sort_out()


func _feel(ms: int) -> void:
	if _me.buzz:
		Input.vibrate_handheld(ms, 0.5)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_time += dt
	if _state == REST and absf(_speed) > 5:
		_slide(_row.position.x + _speed * dt)
		_speed *= exp(-FLOW * dt)
		_shelf.queue_redraw()
	if _state == CARRY or _glow > 0 or _held or not whole():
		_glow = maxf(0, _glow - dt * 1.6)
		_over.queue_redraw()


# ---- what is seen

func _paint_board() -> void:
	var here := table.filter(func(id: String) -> bool: return id != "")
	var spells := here.filter(func(id: String) -> bool: return _kind_of(id) == "magic").size()
	var units := here.filter(func(id: String) -> bool: return _kind_of(id) == "unit").size()
	var all := _board.size.x
	_head(Rect2(0, 0, all, LABEL), 0, "%s %d + %s %d" % [Words.of(NAMES["unit"][0]), units, Words.of(NAMES["magic"][0]), spells], "swords", INKS["unit"])
	var y := _seat_rect(_rules.hand).position.y - LABEL
	var left := _seat_rect(_rules.hand + _rules.charms - 1).end.x
	var right := _seat_rect(_rules.hand + _rules.charms).position.x
	_head(Rect2(0, y, left, LABEL), 1, Words.of(NAMES["aura"][0]), "star", INKS["aura"])
	_head(Rect2(right, y, all - right, LABEL), 2, Words.of(NAMES["land"][0]), "land", INKS["land"])
	for i in table.size():
		if table[i]:
			continue
		var key: String = ["unit", "aura", "land"][_group(i)]
		var r := _seat_rect(i)
		_board.draw_style_box(Style.box(Color(0, 0, 0, 0.45), 7, Color(INKS[key], 0.75), 2), r)
		Style.icon(_board, "plus", r.get_center() - Vector2(0, r.size.y * 0.12), r.size.x * 0.36, Color(INKS[key], 0.9))
		var text: String = NAMES[key][0]
		Style.write(_board, text, r.get_center() + Vector2(0, r.size.y * 0.24), Style.fit(text, 14, r.size.x - 8), Style.CREAM)


## The name of a group and how many of its places are taken: green when none is free, red while one is
func _head(r: Rect2, group: int, text: String, sign_: String, ink: Color) -> void:
	var all: int = [_rules.hand, _rules.charms, _rules.grounds][group]
	var free := _free_in(group)
	var y := r.get_center().y - 1
	var count := "%d/%d" % [all - free, all]
	Style.icon(_board, sign_, Vector2(r.position.x + 9, y), 17, ink)
	var room := r.size.x - 24 - Style.wide(count, 17) - 8
	var px := Style.fit(text, 15, room)
	Style.write(_board, text, Vector2(r.position.x + 22, y), px, Style.CREAM, 0)
	Style.write(_board, count, Vector2(r.end.x - 2, y), 17, Style.CORAL if free else Style.MINT, 1)


func _paint_strip() -> void:
	Lean.paint(_strip, Rect2(4, 0, _strip.size.x - 8, _strip.size.y), table.filter(func(id: String) -> bool: return id != ""), _rules)


func _paint_tab(b: Button, key: String) -> void:
	var on := key == _kind
	var r := Rect2(Vector2.ZERO, b.size)
	Goth.panel(b, r, 12, Color("6b4a1c") if on else Color("2a3536"), Color("241505") if on else Color("0f1617"), 0.1)
	var text := Words.of(NAMES[key][0])
	var px := Style.fit(text, 16, r.size.x - 38)
	var x := (r.size.x - Style.wide(text, px) - 22) / 2
	Style.icon(b, NAMES[key][1], Vector2(x + 9, r.get_center().y), 18, INKS[key])
	Style.write(b, text, Vector2(x + 22, r.get_center().y), px, Style.CREAM if on else Style.SOFT, 0)
	var group := KINDS.find(key)
	if key != "magic" and _free_in(maxi(group - 1, 0)): # here something is missing
		LobbyHead.dot(b, Vector2(r.size.x - 6, 6))


func _paint_people(b: Button, tribe: String) -> void:
	var on := tribe == _people
	var r := Rect2(Vector2.ZERO, b.size)
	b.draw_style_box(Style.box(Color("6b4a1c") if on else Color(0, 0, 0, 0.4), 9, Goth.GILT if on else Color(Goth.GILT, 0.35), 1), r)
	var text := Words.of(SHORT[tribe] if tribe else "모두")
	var sign_ := 22.0 if tribe else 0.0
	var px := Style.fit(text, 14, r.size.x - sign_ - 12)
	var x := (r.size.x - Style.wide(text, px) - sign_) / 2
	if tribe:
		Goth.sign_(b, tribe, Vector2(x + 9, r.get_center().y), 20)
	Style.write(b, text, Vector2(x + sign_, r.get_center().y), px, Style.CREAM if on else Style.SOFT, 0)


func _paint_shelf() -> void:
	_shelf.draw_style_box(Style.box(Color(0, 0, 0, 0.35), 0), Rect2(Vector2.ZERO, _shelf.size))
	if not _on_shelf:
		var text := "여기에는 더 가진 카드가 없습니다"
		Style.write(_shelf, text, _shelf.size / 2, Style.fit(text, 17, size.x - 60), Style.SOFT)


func _paint_over() -> void:
	var o := _over
	var beat := 0.5 + 0.5 * sin(_time * 6)
	if _state != CARRY:
		if _glow > 0 and _lit >= 0:
			var r := _local(_lit)
			Goth.light(o, r.get_center(), r.size.y * (1.2 - 0.4 * _glow), _glow)
			o.draw_style_box(Style.box(Color.TRANSPARENT, 7, Color(Goth.LIGHT, _glow), 3), r.grow(2 + 10 * (1 - _glow)))
		for i in table.size():
			if not table[i]:
				o.draw_style_box(Style.box(Color.TRANSPARENT, 7, Color(Goth.LIGHT, 0.3 + 0.5 * beat), 2), _local(i).grow(1))
	if _state == CARRY and _seat < 0:
		for i in table.size():
			var r := _local(i)
			if i == _aim:
				Goth.light(o, r.get_center(), r.size.y * 0.95, 0.9)
				o.draw_style_box(Style.box(Color(Goth.LIGHT, 0.22), 7, Goth.LIGHT, 4), r.grow(4))
			elif _takes(i, _card):
				o.draw_style_box(Style.box(Color.TRANSPARENT, 7, Color(Goth.LIGHT, 0.35 + 0.4 * beat), 2), r.grow(1))
			else:
				o.draw_style_box(Style.box(Color(0.02, 0.03, 0.04, 0.72), 7), r)
	elif _state == CARRY and _finger.y > _strip.position.y:
		o.draw_style_box(Style.box(Color(Goth.LIGHT, 0.1), 10, Color(Goth.LIGHT, 0.5 + 0.4 * beat), 3), _shelf.get_rect().grow_individual(-4, -2, -4, -2))
	if _state == CARRY:
		var r := Rect2(_finger - LIFT * Vector2(0.5, 0.8), LIFT)
		Goth.light(o, r.get_center(), LIFT.y * 0.8, 0.6)
		o.draw_style_box(Style.box(Color(0, 0, 0, 0.5), 10), r.grow(4))
		var face := _cells[_card].face()
		if face:
			o.draw_texture_rect(face, r, false)
	elif _held and _cells.has(_held):
		var r := _local(table.find(_held)) if _held in table else Rect2(_cells[_held].global_position - global_position, _cells[_held].size)
		if _held not in table:
			for i in table.size():
				if _takes(i, _held) and _group(i) == _group_of(_held):
					o.draw_style_box(Style.box(Color.TRANSPARENT, 7, Color(Goth.LIGHT, 0.55 + 0.45 * beat), 3), _local(i).grow(1))
		o.draw_style_box(Style.box(Color(Goth.LIGHT, 0.14), 7, Goth.LIGHT, 4), r.grow(3))
	var hint := "카드를 누르거나 위로 끌어 덱에 넣으세요"
	if _state == CARRY and _seat < 0:
		hint = "빛나는 자리에 놓으세요"
	elif _held and _held not in table:
		hint = "덱에 넣기를 누르세요" if put_in.visible else "자리가 다 찼습니다. 바꿀 카드를 위에서 누르세요"
	elif not whole():
		hint = _missing()
	var line := Rect2(0, _shelf.get_rect().end.y - 26, size.x, 26)
	o.draw_style_box(Style.box(Color("070a0c", 0.8), 0), line)
	Style.write(o, hint, line.get_center(), Style.fit(hint, 15, size.x - 30, Style.TEXT), Style.CREAM, 0.5, 0, Style.TEXT)


## "유닛 2장, 땅 1장 더 필요합니다"
func _missing() -> String:
	var parts := []
	for group in 3:
		if _free_in(group):
			parts.append("%s %d" % [Words.of(NAMES[["unit", "aura", "land"][group]][0]), _free_in(group)])
	return Words.of("더 필요한 카드: %s") % ", ".join(parts)


func _local(i: int) -> Rect2:
	var r := _seat_rect(i)
	return Rect2(_board.position + r.position, r.size)
