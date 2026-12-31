class_name HandView
extends Control
## The player's cards and fingers: the units on a wheel, the middle one is the chosen one; lands, spells and
## enchantments lie in a row above it. A drag on the table moves the camera, a tap puts the chosen card there.
## A tap on an enchantment puts it on the unit that needs it most; a chosen spell is aimed with the finger.

signal summon_asked(slot: int, at: Vector2) ## a legend was let go over the table: it comes only once
signal land_asked(n: int) ## the small mark over a land was tapped

const STEP := 80.0
const HIGH := 346.0
const LOW := 138.0 ## the same in a wide match: the row on the left, the wheel on the right
const SMALL := 0.8 ## how much smaller the cards of the wheel are there
const PART := 0.49 ## of the width that the row has there
const SLOT := 78.0 ## how high a card of the row is
const LIFT := 42.0 ## the card lands this far above the finger, so that the place can be seen
const FLICK := 80.0 ## a card of the wheel that is pulled up so far is on its way to the table
const SAY := 1.8
const THINK := 0.25 ## seconds between two looks for a card that would do much now
const WORDS := 12 ## so often a glowing card also says why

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
	var eye: bool ## a chosen spell is being aimed on the table

const WHY := {"over": "끝난 판이에요", "resting": "아직 쉬는 카드예요", "spent": "전설은 한 판에 한 번만 부를 수 있어요", "needs_unit": "우리 유닛 위에 놓아 주세요", "mana": "마나가 모자라요",
	"off_land": "땅 카드 위에 놓아 주세요", "not_ours_to_lay": "우리 쪽이나 가운데 빈 자리에 깔아 주세요",
	"middle_locked": "가운데는 우리 땅이 2장일 때부터 깔 수 있어요", "same_land": "이미 같은 땅이에요", "not_ours": "차지한 땅에만 놓을 수 있어요"}

var bonus: String ## a card given for this match only
var marks: LandMarks ## the signs over the lands, which can be tapped
var live := false ## the match runs and listens to the hand
var _fight: FightView
var _me: Profile
var _growth: Growth
var _cards: Array[CardView] = []
var _slots: Array[SlotView] = []
var _fan: Array[int] = [] ## which hand slot each card of the wheel is
var _row: Array[int] = [] ## the same for the row
var _lands: int ## how many of them are lands; they come first
var _advisor: Advisor
var hushed: bool ## a rare card is shown large: nothing glows beside it
var _idea := -1 ## the card that glows, a hand slot
var _idea_worth: float
var _idea_word: String
var _idea_held: float ## seconds that it glows at least
var _think: float
var _helper: Bot ## knows which unit an enchantment does most for
var _mana := ManaBar.new()
var _info := HelpView.new()
var _dial: float
var _dial_to: float
var _chosen := -1
var _press: Press
var _fingers: Dictionary[int, Vector2] = {}
var _note: String
var _note_for: float
var _note_good: bool


func _init(fight: FightView, me: Profile, growth: Growth) -> void:
	_fight = fight
	_growth = growth
	_me = me
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_mana)
	add_child(_info)


func top() -> float:
	return size.y - high()


static func high() -> float:
	return LOW if ScreenFit.wide else HIGH


## The middle of the wheel
func _hub() -> float:
	return size.x * (1 + PART) / 2 if ScreenFit.wide else size.x / 2


func _step() -> float:
	return minf(STEP * SMALL, size.x * (1 - PART) / 7.6) if ScreenFit.wide else STEP


## From where to where the row and the mana lie
func _span() -> Vector2:
	return Vector2(ScreenFit.side + 14, size.x * PART - 8) if ScreenFit.wide else Vector2(14, size.x - 14)


func _hand() -> Array:
	return _fight.game.hands[0]


func _def(i: int) -> CardDef:
	return _fight.rules.cards[(_hand()[i] as HandCard).card]


func deal() -> void:
	for old: Control in _cards + _slots:
		old.queue_free()
	_cards.clear()
	_slots.clear()
	_fan.clear()
	_row.clear()
	_helper = Bot.new(_fight.game, 0, {"pause": 0})
	_advisor = Advisor.new(_fight.game, 0)
	_idea = -1
	_dial = 0
	_dial_to = 0
	_chosen = -1
	_press = null
	_note_for = 0
	var kinds: Array[Array] = [[], [], []] # lands, spells, enchantments
	for i in _hand().size():
		var c := _def(i)
		if c.is_unit():
			_fan.append(i)
			var v := CardView.new(_fight.faces.face(c.id), c.id == bonus, _stars(c.id))
			if c.id == bonus:
				_dial_to = _cards.size()
				_dial = _dial_to + 3
			var glint := Glint.of(c.id, CardView.SIZE)
			if glint:
				v.add_child(glint)
			_cards.append(v)
			add_child(v)
		else:
			kinds[0 if c.land else 2 if c.aura else 1].append(i)
	_lands = kinds[0].size()
	queue_redraw()
	for i: int in kinds[0] + kinds[1] + kinds[2]:
		_row.append(i)
		var s := SlotView.new(_def(i), _price(_def(i)), _stars(_def(i).id))
		_slots.append(s)
		add_child(s)


## What stands on a small card: "2/4" for an enchantment that costs more on another people
func _price(c: CardDef) -> String:
	var both := _fight.rules.aura_cost
	return "" if c.land else "%d/%d" % both if c.aura and both[0] != both[1] else str(c.cost)


func _stars(card: String) -> int:
	return _growth.stars(_me.level_of(card)) if card != bonus else 0


func _draw() -> void:
	var y := top()
	Style.fade(self, Rect2(0, y - 44, size.x, 74), Color(Style.COAL, 0), Color(Style.COAL, 0.86))
	Style.fade(self, Rect2(0, y + 30, size.x, high() - 30), Color(Style.COAL, 0.86), Color(Style.COAL, 0.97))
	var x := _slot_box(_lands).position.x - 7 if _lands < _slots.size() else 0.0
	if x > 0 and not ScreenFit.wide: # between the lands and the magic
		draw_rect(Rect2(x, y + 12, 1, 40), Color(1, 1, 1, 0.2))


# ---- where everything lies

func _turn(i: int) -> float:
	var n := _cards.size()
	var d := fposmod(i - _dial, n)
	return d - n if d > n / 2.0 else d


func _middle() -> int:
	return _fan[posmod(roundi(_dial_to), _cards.size())]


func _slot_box(i: int) -> Rect2:
	var gap := 8.0 # before the first spell
	var span := _span()
	var wide := (span.y - span.x + 4 - gap) / maxi(1, _slots.size())
	return Rect2(span.x + i * wide + (gap if i >= _lands else 0.0), top() + (54 if ScreenFit.wide else 8), wide - 5, SLOT)


func run(dt: float) -> void:
	var was := roundi(_dial)
	_dial += (_dial_to - _dial) * minf(1, dt * 14)
	if roundi(_dial) != was:
		Sound.play("flick")
	_note_for -= dt
	_advise(dt)
	var mana := _fight.game.mana[0]
	var fan := top() + (-30 if ScreenFit.wide else 160)
	var small := SMALL if ScreenFit.wide else 1.0
	for i in _cards.size():
		var v := _cards[i]
		var d := _turn(i)
		var a := absf(d)
		var taken := _press and _press.way == Way.CARD and _press.card == _fan[i]
		v.visible = a <= 3.7 and not (taken and _press.over)
		v.z_index = 60 if taken else 40 - roundi(a * 4)
		if taken:
			v.position = _press.at - Vector2(CardView.SIZE.x / 2, 116)
			v.rotation = 0
			v.scale = Vector2.ONE
		else:
			v.position = Vector2(_hub() - CardView.SIZE.x / 2 + d * _step(), fan + 16 + a * a * 5.5 - maxf(0, 1 - a) * 8)
			v.rotation = d * 0.11
			v.scale = Vector2.ONE * (1 + maxf(0, 1 - a) * 0.22) * small
		v.lit = a < 0.5
		var h: HandCard = _hand()[_fan[i]]
		var rest := maxi(0, h.ready - _fight.game.tick)
		v.show_state(1.0 if h.spent else rest / float(h.rest), CardView.SPENT if h.spent else ceili(rest / float(Rules.TPS)), _def(_fan[i]).cost - h.gift - mana, _def(_fan[i]).cost - h.gift, h.gift)
	for n in _slots.size():
		var i := _row[n]
		var r := _slot_box(n)
		var h: HandCard = _hand()[i]
		var taken := _press and _press.way == Way.CARD and _press.card == i
		var moved := taken and not _press.eye
		_slots[n].size = r.size
		_slots[n].position = _press.at - Vector2(r.size.x / 2, 70) if moved else r.position
		var up := _slots[n].call_(dt, i == _idea and not taken and not hushed, _idea_word)
		_slots[n].scale = Vector2.ONE * (1.3 if moved else 1.0 + 0.2 * up)
		if not moved:
			_slots[n].position.y -= 9 * up
		_slots[n].pivot_offset = r.size / 2
		_slots[n].z_index = 70 if moved else 50 if i == _idea and not hushed else 0
		_slots[n].visible = not (moved and _press.over)
		_slots[n].show_state(maxi(0, h.ready - _fight.game.tick) / float(h.rest), mana < _def(i).cost, _chosen == i or taken)
	var asked := _press.card if _press and _press.way == Way.CARD else _chosen if _chosen >= 0 else _middle()
	var span := _span()
	_mana.position = Vector2(span.x, top() + (10 if ScreenFit.wide else 92))
	_mana.size = Vector2(span.y - span.x, 34)
	_mana.show_mana(mana, _def(asked).cost - (_hand()[asked] as HandCard).gift, dt, _fight.game.flow(), roundi((_fight.game.wealth(0) - 1) * 100))
	_info.position = Vector2(span.x, top() + (-26 if ScreenFit.wide else 127))
	_info.size = Vector2(span.y - span.x, 30)
	_help()
	if _press and _press.way == Way.CARD and _press.over:
		_aim()


## Which card would do much just now: the one that glows stays until it is of no use, or another is worth much more
func _advise(dt: float) -> void:
	_think -= dt
	_idea_held -= dt
	if _think > 0 or hushed:
		return
	_think = THINK
	if not _me.advice or not live or _fight.auto or _fight.foe_stands:
		_idea = -1
		return
	var ideas := _advisor.ideas()
	if _idea >= 0 and not ideas.has(_idea) and _idea_held > 0 and (_hand()[_idea] as HandCard).ready <= _fight.game.tick:
		return
	var best := _idea if ideas.has(_idea) else -1
	for slot: int in ideas:
		if best < 0 or ideas[slot][0] > ideas[best][0] + 1.5:
			best = slot
	if best == _idea:
		return
	_idea = best
	_idea_held = 1.2
	if best < 0:
		return
	var idea: Array = ideas[best]
	_idea_word = ""
	if _me.hints < WORDS:
		_me.hints += 1
		_idea_word = Words.of(idea[1]) % idea[2] if idea.size() > 2 else Words.of(idea[1])
	Sound.play("hint")
	if _me.buzz:
		Input.vibrate_handheld(18, 0.4)


func _why(word: String, i: int) -> String:
	return Words.of("다른 종족이라 마나 %d가 들어요") % _fight.rules.aura_cost[1] if word == "mana_other_tribe" else WHY.get(word, word) if word else ""


## Where the first land that is ready lies in the row, for the guide
func spot_of_land() -> Vector2:
	for n in _slots.size():
		if _def(_row[n]).land and (_hand()[_row[n]] as HandCard).ready <= _fight.game.tick:
			var b := _slot_box(n)
			return b.position + Vector2.ONE * b.size.x / 2 # its picture; the name below stays free
	return Vector2.INF


## Turns the wheel to this card; -1 when it is not in the hand
func turn_to(card: String) -> int:
	for i in _hand().size():
		if _hand()[i].card == card:
			if _fan.has(i) and not _press and absf(_dial - _dial_to) < 0.01:
				_dial_to = _dial + _turn(_fan.find(i))
			return i
	return -1


## Where a card of the hand lies on the screen
func spot_of(card: String) -> Vector2:
	for i in _hand().size():
		if _hand()[i].card == card:
			if _fan.has(i):
				return Vector2(_hub() + clampf(_turn(_fan.find(i)), -2, 2) * _step(), top() + (70 if ScreenFit.wide else 250))
			var b := _slot_box(_row.find(i))
			return b.position + Vector2.ONE * b.size.x / 2
	return Vector2.INF


func busy() -> bool:
	return _press != null


## The line under the mana: signs for the card in the hand, or whether it may go where the finger is
func _help() -> void:
	if _note_for > 0:
		_info.tell("", [["yes" if _note_good else "no", _note, HelpView.GREEN if _note_good else HelpView.RED]])
		return
	var g := _fight.game
	var held := _press if _press and _press.way == Way.CARD else null
	var i := held.card if held else _chosen if _chosen >= 0 else _middle()
	var c := _def(i)
	if held and held.over and _fight.held_at != Vector2.INF:
		var u := g.aura_at(0, _fight.held_at.x, _fight.held_at.y) if c.aura else null
		if u:
			_info.tell(u.c.name, [["yes", c.name, HelpView.GREEN], ["mana", str(g.price(c, u)), HelpView.BLUE]])
			return
		var no := g.problem(0, i, _fight.held_at.x, _fight.held_at.y)
		if no:
			_info.tell("", [["no", _why(no, i), HelpView.RED]])
			return
		if c.spell and not c.aura:
			var n := _caught(c)
			_info.tell("", [["fire", Words.of("적 %d명") % n, HelpView.RED if n else HelpView.BLUE], ["hand", "손을 떼면 발사", HelpView.GOLD]])
			return
		if not c.aura:
			_info.tell("", [["yes", "손을 떼면 놓기", HelpView.GREEN]] + HelpView.of(c))
			return
	if not g.lays[0] and not held and _chosen < 0:
		_info.tell("", [["land", "땅 카드를 빈 자리로", HelpView.GREEN], ["hand", "끌어 놓기", HelpView.GOLD]])
		return
	_info.tell(c.name, HelpView.of(c))


## How many foes stand where the spell is aimed
func _caught(c: CardDef) -> int:
	var at := _fight.held_at
	return _fight.game.units.filter(func(u: Body) -> bool:
		return u.team == 1 and u.hp > 0 and MatchSim.gap(u.x, u.y, at.x, at.y) <= c.radius + u.r).size()


# ---- fingers

func _unhandled_input(e: InputEvent) -> void:
	if not live:
		return
	e = make_input_local(e) # the match may lie on its side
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
		if _press.table or _press.eye:
			_press.table = true
			_press.eye = false
			_press.way = Way.CAMERA # a second finger: the camera, not a tap
			_fight.held_at = Vector2.INF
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
				p.card = _row[n]
				p.slot = true
		if not p.slot and (at.x > size.x * PART if ScreenFit.wide else at.y > top() + 125):
			var best := 58.0
			for i in _cards.size():
				var d := absf(at.x - _hub() - _turn(i) * _step())
				if d < best:
					best = d
					p.card = _fan[i]
	elif _chosen >= 0 and _aimed(_chosen):
		p.card = _chosen
		p.way = Way.CARD
		p.over = true
		p.table = false
		p.eye = true
	_press = p
	if p.eye:
		_aim()


## A spell that is chosen follows the finger over the table until it is let go
func _aimed(i: int) -> bool:
	return _def(i).spell and not _def(i).aura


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
		_dial_to = p.dial - d.x / _step()
		_dial = _dial_to
	elif p.way == Way.CARD:
		if not p.eye:
			_chosen = -1
		p.over = at.y < top() + 6 or not p.slot and not p.eye and -d.y > FLICK # let go lower down it goes back into the hand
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
	_fight.held_at = _point(_press.at - Vector2(0, LIFT), i) if _press.over else Vector2.INF
	_fight.held_ok = _fight.held_at != Vector2.INF and _fight.game.problem(0, i, _fight.held_at.x, _fight.held_at.y) == ""


## Where a card that is held there would go: beside a land it slides to the nearest one where it may stay
func _point(at: Vector2, i: int) -> Vector2:
	if _fight.bait != Vector2.INF and _aimed(i): # the first fire hits, wherever it is let go
		return _fight.bait
	var p := _fight.point(at)
	while p == Vector2.INF and at.y < top(): # over the edge of the table
		at.y += 30
		p = _fight.point(at)
	return p if p == Vector2.INF else _fight.game.settle(0, _def(i), p)


func _put(i: int, at: Vector2) -> void:
	if at == Vector2.INF:
		return
	if _def(i).once and not _fight.game.problem(0, i, at.x, at.y):
		summon_asked.emit(i, at)
		return
	put_now(i, at)


func put_now(i: int, at: Vector2) -> void:
	var no := _fight.game.play(0, i, at.x, at.y)
	if no:
		_say(_why(no, i))
	else:
		_chosen = -1
		if _me.buzz:
			Input.vibrate_handheld(10)


## The middle land has given this card: turn the wheel to it
func drawn(slot: int) -> void:
	if not _press:
		_dial_to += _turn(_fan.find(slot))
	_say(Words.of("가운데 땅에서 %s 뽑았어요. 마나 1이 덜 들어요") % object(_def(slot).name), true)


func _say(text: String, good: bool = false) -> void:
	_note = text
	_note_good = good
	if not good:
		Sound.play("no")
	_note_for = SAY


## An enchantment finds its unit by itself
func _bless(i: int) -> void:
	_chosen = -1
	var h: HandCard = _hand()[i]
	if h.ready > _fight.game.tick:
		_say(WHY["resting"])
		return
	var u := _helper.best_for(i)
	if not u:
		_say(Words.of("%s 받을 우리 유닛이 아직 없어요") % object(_def(i).name))
		return
	var no := _fight.game.problem(0, i, u.x, u.y)
	_put(i, Vector2(u.x, u.y))
	if not no:
		_say(Words.of("%s에게 %s 걸었어요") % [Words.of(u.c.name), object(_def(i).name)], true)


## 을 or 를, after how the word ends
static func object(word: String) -> String:
	if Words.now != Words.HOME:
		return Words.of(word)
	return word + ("를" if (word.unicode_at(word.length() - 1) - 0xAC00) % 28 == 0 else "을")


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
				_put(p.card, _point(at - Vector2(0, LIFT), p.card))
		Way.CAMERA:
			_fight.camera.let_go()
		Way.NONE:
			if p.slot and _def(p.card).aura:
				_bless(p.card)
			elif p.slot:
				_chosen = -1 if _chosen == p.card else p.card
			elif p.table and marks and marks.at(at):
				land_asked.emit(marks.at(at))
			elif p.table:
				var i := _chosen if _chosen >= 0 else _middle()
				_put(i, _point(at, i))
			elif p.card >= 0:
				_chosen = -1
				_dial_to += _turn(_fan.find(p.card))
	drop()


func drop() -> void:
	_press = null
	_fingers.clear()
	_dial_to = roundf(_dial_to)
	_fight.held_at = Vector2.INF
	_fight.held_card = _def(_chosen).id if _chosen >= 0 and live else ""
