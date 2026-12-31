class_name CraftView
extends PlainPage
## The own deck is made here with the finger: its places lie above, all other owned cards on a shelf below. A card drawn
## up takes a place, one drawn down leaves it. The shelf moves sideways, so up and down always means a card.
## The deck is kept at once whenever it is whole; while a place is free the last whole one stays.

const ACROSS := 6 ## places side by side
const GAP := 6.0
const START := 12.0 ## so far a finger moves before it is known what it wants
const KINDS: Array[String] = ["all", "human", "elf", "goblin", "dark", "magic", "land"]
const SIGNS := {"all": "cards", "magic": "magic", "land": "land"}
const LIFT := Vector2(118, 165) ## a card in the hand
const FLOW := 5.0 ## how fast the shelf comes to rest

enum {REST, DOWN, SLIDE, CARRY}

var table: Array = [] ## what lies at each place, "" for nothing; the last ones are for lands
var tabs: Dictionary[String, Button] = {}
var done: GoldButton
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _board := Control.new() ## the places
var _strip := Control.new() ## what the deck comes to
var _shelf := Control.new()
var _row := Control.new() ## what moves on the shelf
var _over := Control.new() ## lights, above the cards
var _cells: Dictionary[String, CardCell] = {}
var _on_shelf: Array = []
var _kind := KINDS[0]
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
	super("내 덱 고치기")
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
	done = GoldButton.new("이 덱으로", "", func() -> void:
		if whole():
			_choice.take_deck(Choice.OWN)
			go.emit("back"))
	add_child(done)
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
	_lit = -1
	_glow = 0
	_turn(_kind)


func _turn(key: String) -> void:
	_kind = key
	_row.position.x = 0
	_speed = 0
	for b: Button in tabs.values():
		b.queue_redraw()
	_sort_out()


func _is_kind(id: String, key: String) -> bool:
	var c := _rules.cards[id]
	match key:
		"all": return true
		"magic": return c.spell
		"land": return c.land != ""
	return c.tribe == key and c.is_unit()


## The owned cards that are not in the deck, the cheapest first
func _free(key: String) -> Array:
	var list: Array = _me.owned(_rules.cards.keys()).filter(func(id: String) -> bool: return id not in table and _is_kind(id, key))
	list.sort_custom(func(a: String, b: String) -> bool:
		var c := _rules.cards[a]
		var d := _rules.cards[b]
		return [c.land != "", c.spell, c.cost, a] < [d.land != "", d.spell, d.cost, b])
	return list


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
	done.say("이 덱으로" if whole() else Words.of("%d장 더 필요합니다") % table.count(""))
	done.disabled = not whole()
	done.modulate = Color.WHITE if whole() else Color(0.55, 0.55, 0.6)
	_place()


func _place() -> void:
	super()
	var at := ScreenFit.column(size.x, 12)
	var y := ScreenFit.top + HEAD + 2
	lay(done, Rect2(size.x / 2 - 130, size.y - 74, 260, 60))
	var room := size.y - 82 - y - 72 - 52
	var rows := ceilf(maxi(table.size(), 1) / float(ACROSS))
	var high := minf((at.y - GAP * (ACROSS - 1)) / ACROSS * 1.4, (room * 0.44 - GAP * (rows - 1)) / rows)
	var seat := Vector2(high / 1.4, high)
	var wide := seat.x * ACROSS + GAP * (ACROSS - 1)
	lay(_board, Rect2((size.x - wide) / 2, y, wide, high * rows + GAP * (rows - 1)))
	for i in table.size():
		if table[i]:
			lay(_cells[table[i]], _seat_rect(i))
	y = _board.position.y + _board.size.y + 4
	lay(_strip, Rect2(at.x, y, at.y, 68))
	y += 70
	var part := at.y / KINDS.size()
	for i in KINDS.size():
		lay(tabs[KINDS[i]], Rect2(at.x + part * i + 2, y, part - 4, 44))
	y += 50
	lay(_shelf, Rect2(0, y, size.x, size.y - 82 - y))
	var tall := (_shelf.size.y - 34 - GAP) / 2
	var each := Vector2(tall / 1.4, tall)
	var column_ := at.x
	for i in _on_shelf.size():
		lay(_cells[_on_shelf[i]], Rect2(column_ + floorf(i / 2.0) * (each.x + GAP), 4 + i % 2 * (tall + GAP), each.x, each.y))
	_row.size = Vector2(column_ * 2 + ceilf(_on_shelf.size() / 2.0) * (each.x + GAP) - GAP, _shelf.size.y)
	_slide(_row.position.x)
	lay(_over, Rect2(Vector2.ZERO, size))
	_renew()


func _renew() -> void:
	for c: Control in [_board, _strip, _shelf, _over]:
		c.queue_redraw()


## The two places for lands stand at the end of the last row
func _seat_rect(i: int) -> Rect2:
	var each := Vector2((_board.size.x - GAP * (ACROSS - 1)) / ACROSS, 0)
	each.y = each.x * 1.4
	var n := i
	var lands := table.size() - _rules.grounds
	if i >= lands:
		n = ceili(table.size() / float(ACROSS)) * ACROSS - _rules.grounds + i - lands
	return Rect2(Vector2(n % ACROSS, floorf(n / float(ACROSS))) * (each + Vector2.ONE * GAP), each)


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
			if _choice.fits(table, i, _card):
				var far := seat_at(i).get_center().distance_to(global_position + _finger) - (1000.0 if not table[i] and _never_near() else 0.0)
				if far < near:
					near = far
					_aim = i
	if _aim != was and _aim >= 0:
		_feel(8)


## Not right over a card: then a free place comes first
func _never_near() -> bool:
	return not range(table.size()).any(func(i: int) -> bool: return table[i] and _choice.fits(table, i, _card) and seat_at(i).grow(-4).has_point(global_position + _finger))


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
		asked.emit(_card)
	_card = ""


## A card of the shelf takes this place; the one that lay there goes back to the shelf
func put(card: String, seat: int) -> void:
	if not _choice.fits(table, seat, card):
		return
	table[seat] = card
	_lit = seat
	_glow = 1
	Sound.play("lay")
	_feel(30)
	_sort_out()
	if whole():
		_choice.settle(table)


## Leaves its place empty
func take(seat: int) -> void:
	table[seat] = ""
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
	if _state == CARRY or _glow > 0 or not whole():
		_glow = maxf(0, _glow - dt * 1.6)
		_over.queue_redraw()


# ---- what is seen

func _paint_board() -> void:
	for i in table.size():
		if table[i]:
			continue
		var land := i >= table.size() - _rules.grounds
		var r := _seat_rect(i)
		var ink := Style.MINT if land else Goth.GILT
		_board.draw_style_box(Style.box(Color(0, 0, 0, 0.45), 7, Color(ink, 0.75), 2), r)
		Style.icon(_board, "land" if land else "plus", r.get_center(), r.size.x * 0.42, Color(ink, 0.9))
	var first := _seat_rect(table.size() - _rules.grounds)
	var before := _seat_rect(table.size() - _rules.grounds - 1)
	if is_equal_approx(first.position.y, before.position.y) and first.position.x - before.end.x > 40: # the free room between the cards and the lands
		var mid := Vector2((before.end.x + first.position.x) / 2, first.get_center().y)
		Style.icon(_board, "land", mid - Vector2(0, 14), 26, Style.MINT)
		var text := Words.of("땅 %d장") % _rules.grounds
		Style.write(_board, text, mid + Vector2(0, 14), Style.fit(text, 14, first.position.x - before.end.x - 12), Style.CREAM)


func _paint_strip() -> void:
	var here := table.filter(func(id: String) -> bool: return id != "")
	Goth.panel(_strip, Rect2(Vector2.ZERO, _strip.size), 14, Color("2a3536"), Color("0f1617"), 0.1)
	var x := 24.0
	for tribe: String in _rules.tribes: # how many units of each people; bright when they grow stronger together
		var n := here.filter(func(id: String) -> bool: return _is_kind(id, tribe)).size()
		var on: bool = n >= _rules.bonds["need"][0]
		Goth.sign_(_strip, tribe, Vector2(x, 21), 26, Color.WHITE if on else Color(0.45, 0.45, 0.5))
		Style.write(_strip, str(n), Vector2(x + 16, 21), 15, Crest.INK[tribe] if on else Style.SOFT, 0)
		x += 52
	var magic := here.filter(_choice._is_charm).size()
	Style.icon(_strip, "magic", Vector2(x + 6, 21), 21, Goth.PALE)
	Style.write(_strip, "%d/%d" % [magic, _rules.charms], Vector2(x + 21, 21), 15, Style.CREAM, 0)
	Style.write(_strip, "%d/%d" % [here.size(), table.size()], Vector2(_strip.size.x - 16, 21), 20, Goth.PALE if whole() else Style.CORAL, 1)
	Lean.paint(_strip, Rect2(12, 40, _strip.size.x - 24, 24), here, _rules)


func _paint_tab(b: Button, key: String) -> void:
	var on := key == _kind
	var r := Rect2(Vector2.ZERO, b.size)
	Goth.panel(b, r, 12, Color("6b4a1c") if on else Color("2a3536"), Color("241505") if on else Color("0f1617"), 0.1)
	if SIGNS.has(key):
		Style.icon(b, SIGNS[key], r.get_center(), 24, Style.MINT if key == "land" else Goth.PALE)
	else:
		Goth.sign_(b, key, r.get_center(), 32, Color.WHITE if on else Color(0.75, 0.75, 0.78))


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
			elif _choice.fits(table, i, _card):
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
	var hint := "카드를 위로 끌어 덱에 넣고, 아래로 끌어 빼세요"
	if _state == CARRY and _seat < 0:
		hint = "빛나는 자리에 놓으세요"
	elif not whole():
		hint = "빈 자리를 채우면 저장됩니다"
	var line := Rect2(0, _shelf.get_rect().end.y - 26, size.x, 26)
	o.draw_style_box(Style.box(Color("070a0c", 0.8), 0), line)
	Style.write(o, hint, line.get_center(), Style.fit(hint, 15, size.x - 30, Style.TEXT), Style.CREAM, 0.5, 0, Style.TEXT)


func _local(i: int) -> Rect2:
	var r := _seat_rect(i)
	return Rect2(_board.position + r.position, r.size)
