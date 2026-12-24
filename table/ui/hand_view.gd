class_name HandView
extends Control
## The player's cards and fingers: eight cards on a wheel, the middle one is the chosen one; lands and
## enchantments lie in a row above it. A drag on the table moves the camera, a tap puts the chosen card there.

const STEP := 62.0
const HIGH := 253.0
const LIFT := 34.0 ## the card lands this far above the finger, so that the place can be seen
const SAY := 1.8

enum Way {NONE, TURN, CARD, CAMERA}

class Press:
	var finger: int
	var at: Vector2
	var start: Vector2
	var dial: float
	var card: int = -1
	var slot: bool
	var table: bool
	var way: Way = Way.NONE
	var over: bool ## the card is above the table

const WHY := {"over": "끝난 판이에요", "resting": "아직 쉬는 카드예요", "needs_unit": "우리 유닛 위에 놓아 주세요", "mana": "마나가 모자라요",
	"off_land": "땅 카드 위에 놓아 주세요", "not_ours_to_lay": "우리 쪽이나 가운데 빈 자리에 깔아 주세요",
	"middle_locked": "가운데는 우리 땅이 2장일 때부터 깔 수 있어요", "same_land": "이미 같은 땅이에요", "not_ours": "차지한 땅에만 놓을 수 있어요"}

var live := false ## the match runs and listens to the hand
var _fight: FightView
var _cards: Array[CardView] = []
var _slots: Array[SlotView] = []
var _mana := ManaBar.new()
var _info := Style.words("", 13)
var _dial: float
var _dial_to: float
var _chosen := -1
var _press: Press
var _fingers: Dictionary[int, Vector2] = {}
var _note: String
var _note_for: float


func _init(fight: FightView) -> void:
	_fight = fight
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info.add_theme_constant_override("line_spacing", 0)
	add_child(_mana)
	add_child(_info)


func top() -> float:
	return size.y - HIGH


func _hand() -> Array:
	return _fight.game.hands[0]


func _def(i: int) -> CardDef:
	return _fight.rules.cards[(_hand()[i] as HandCard).card]


func deal() -> void:
	for old: Control in _cards + _slots:
		old.queue_free()
	_cards.clear()
	_slots.clear()
	_dial = 0
	_dial_to = 0
	_chosen = -1
	_press = null
	_note_for = 0
	for i in _hand().size():
		var c := _def(i)
		if i < _fight.rules.hand:
			var v := CardView.new(_fight.faces.face(c.id))
			_cards.append(v)
			add_child(v)
		else:
			var s := SlotView.new(c, "땅" if c.land else "마나 %d·%d" % [_fight.rules.aura_cost[0], _fight.rules.aura_cost[1]])
			_slots.append(s)
			add_child(s)


func _draw() -> void:
	draw_rect(Rect2(0, top(), size.x, HIGH), Color(Color("1a0f20"), 0.9))


# ---- where everything lies

func _turn(i: int) -> float:
	var n := _cards.size()
	var d := fposmod(i - _dial, n)
	return d - n if d > n / 2.0 else d


func _middle() -> int:
	return posmod(roundi(_dial_to), _cards.size())


func _slot_box(i: int) -> Rect2:
	var wide := (size.x - 14) / _slots.size()
	return Rect2(7 + i * wide, top() + 7, wide - 4, 46)


func run(dt: float) -> void:
	_dial += (_dial_to - _dial) * minf(1, dt * 14)
	_note_for -= dt
	var mana := _fight.game.mana[0]
	var fan := top() + HIGH - 128
	for i in _cards.size():
		var v := _cards[i]
		var d := _turn(i)
		var a := absf(d)
		var taken := _press and _press.way == Way.CARD and _press.card == i
		v.visible = a <= 3.7 and not (taken and _press.over)
		v.z_index = 60 if taken else 40 - roundi(a * 4)
		if taken:
			v.position = _press.at - Vector2(CardView.SIZE.x / 2, 90)
			v.rotation = 0
			v.scale = Vector2.ONE
		else:
			v.position = Vector2(size.x / 2 - CardView.SIZE.x / 2 + d * STEP, fan + 12 + a * a * 4.5)
			v.rotation = d * 0.11
			v.scale = Vector2.ONE * (1 + maxf(0, 1 - a) * 0.3)
		var h: HandCard = _hand()[i]
		var rest := maxi(0, h.ready - _fight.game.tick)
		v.show_state(rest / float(h.rest), ceili(rest / float(Rules.TPS)), mana < _def(i).cost)
	for n in _slots.size():
		var i := _cards.size() + n
		var r := _slot_box(n)
		_slots[n].position = r.position
		_slots[n].size = r.size
		var h: HandCard = _hand()[i]
		var taken := _press and _press.way == Way.CARD and _press.card == i
		_slots[n].show_state(maxi(0, h.ready - _fight.game.tick) / float(h.rest), mana < _def(i).cost, _chosen == i or taken)
	_mana.position = Vector2(7, top() + 57)
	_mana.size = Vector2(size.x - 14, 22)
	_mana.show_mana(mana)
	_info.position = Vector2(12, top() + 82)
	_info.size = Vector2(size.x - 24, 36)
	var words := _words()
	if _info.text != words:
		_info.text = words
	_info.add_theme_color_override("font_color", Style.WARN if _note_for > 0 else Color("eadcb8"))
	if _press and _press.way == Way.CARD and _press.over:
		_aim()


func _why(word: String, i: int) -> String:
	return "다른 종족이라 마나 %d가 들어요" % _fight.rules.aura_cost[1] if word == "mana_other_tribe" else WHY.get(word, word) if word else ""


func _words() -> String:
	if _note_for > 0:
		return _note
	var g := _fight.game
	var held := _press if _press and _press.way == Way.CARD else null
	var i := held.card if held else _chosen if _chosen >= 0 else _middle()
	var c := _def(i)
	if held and held.over and _fight.held_at != Vector2.INF:
		var u := g.aura_at(0, _fight.held_at.x, _fight.held_at.y) if c.aura else null
		if u:
			return "%s에게 %s, 마나 %d" % [u.c.name, c.name, g.price(c, u)]
		var no := g.problem(0, i, _fight.held_at.x, _fight.held_at.y)
		if no:
			return _why(no, i)
	if not g.lays[0] and not held and _chosen < 0:
		return "땅 카드를 빈 자리로 끌어 길을 이으세요"
	return "%s: %s" % [c.name, c.text]


# ---- fingers

func _unhandled_input(e: InputEvent) -> void:
	if not live:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index, e.position, e.canceled)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position)
	elif e is InputEventMouseButton and e.pressed and e.position.y < top():
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_fight.camera.zoom(0.95 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 0.95)
			_fight.camera.let_go()
	elif e is InputEventMagnifyGesture and e.position.y < top():
		_fight.camera.zoom(1 / e.factor)
		_fight.camera.let_go()


func _down(finger: int, at: Vector2) -> void:
	_fingers[finger] = at
	if _press:
		if _press.table:
			_press.way = Way.CAMERA # a second finger: the camera, not a tap
		return
	var p := Press.new()
	p.finger = finger
	p.at = at
	p.start = at
	p.dial = _dial_to
	p.table = at.y <= top()
	if not p.table:
		for n in _slots.size():
			if _slot_box(n).has_point(at):
				p.card = _cards.size() + n
				p.slot = true
		if not p.slot and at.y > top() + 60:
			var best := 46.0
			for i in _cards.size():
				var d := absf(at.x - size.x / 2 - _turn(i) * STEP)
				if d < best:
					best = d
					p.card = i
	_press = p


func _move(finger: int, at: Vector2) -> void:
	var before: Vector2 = _fingers.get(finger, at)
	_fingers[finger] = at
	if not _press:
		return
	if _press.table:
		_move_camera(finger, before, at)
		return
	if finger != _press.finger:
		return
	var p := _press
	p.at = at
	var d := at - p.start
	if p.way == Way.NONE and d.length() > 9:
		p.way = Way.CARD if p.slot or p.card >= 0 and -d.y > absf(d.x) else Way.TURN
	if p.way == Way.TURN and -d.y > 60 and p.card >= 0:
		p.way = Way.CARD
	if p.way == Way.TURN:
		_dial_to = p.dial - d.x / STEP
		_dial = _dial_to
	elif p.way == Way.CARD:
		_chosen = -1
		p.over = at.y < top() + 6
		_aim()


func _move_camera(finger: int, before: Vector2, at: Vector2) -> void:
	var rig := _fight.camera
	if _fingers.size() == 1:
		if _press.way == Way.NONE and at.distance_to(_press.start) > 9:
			_press.way = Way.CAMERA
		if _press.way == Way.CAMERA:
			rig.drag(at - before)
	elif _fingers.size() == 2:
		for other in _fingers:
			if other != finger:
				var o := _fingers[other]
				rig.zoom(clampf(maxf(before.distance_to(o), 20) / maxf(at.distance_to(o), 20), 0.8, 1.25))
				rig.slide_by((at - before) / 2)


func _aim() -> void:
	var i := _press.card
	_fight.held_card = _def(i).id
	_fight.held_at = _fight.point(_press.at - Vector2(0, LIFT)) if _press.over else Vector2.INF
	_fight.held_ok = _fight.held_at != Vector2.INF and _fight.game.problem(0, i, _fight.held_at.x, _fight.held_at.y) == ""


func _put(i: int, at: Vector2) -> void:
	if at == Vector2.INF:
		return
	var no := _fight.game.play(0, i, at.x, at.y)
	if no:
		_note = _why(no, i)
		_note_for = SAY
	else:
		_chosen = -1
		Input.vibrate_handheld(10)


func _up(finger: int, at: Vector2, lost: bool) -> void:
	_fingers.erase(finger)
	if not _press or finger != _press.finger and not _press.table:
		return
	var p := _press
	if p.table and not _fingers.is_empty():
		return # one finger is still on the table
	if lost:
		drop()
		return
	match p.way:
		Way.CARD:
			if p.over:
				_put(p.card, _fight.point(at - Vector2(0, LIFT)))
		Way.CAMERA:
			_fight.camera.let_go()
		Way.NONE:
			if p.slot:
				_chosen = -1 if _chosen == p.card else p.card
			elif p.table:
				_put(_chosen if _chosen >= 0 else _middle(), _fight.point(at))
			elif p.card >= 0:
				_chosen = -1
				_dial_to += _turn(p.card)
	drop()


func drop() -> void:
	_press = null
	_fingers.clear()
	_dial_to = roundf(_dial_to)
	_fight.held_at = Vector2.INF
	_fight.held_card = _def(_chosen).id if _chosen >= 0 and live else ""
