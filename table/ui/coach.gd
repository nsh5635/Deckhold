class_name Coach
extends Control
## The first two matches teach the game: a guide says one thing at a time, a hand shows it, and the next thing comes when
## the player has done it. What is taught, with which cards and against whom: data/lessons.json

const FILE := "res://data/lessons.json"
const ROUND := 2.2 ## seconds for one gesture
const READ := 3.6 ## seconds for a step that only wants to be read
const HIGH := 92.0

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))

var at := -1 ## which lesson, -1 for none
var quiet: bool ## great words stand over the table just now
var step: int
var _fight: FightView
var _hand: HandView
var _marks: LandMarks
var _t: float
var _tick: int ## of the match, when it was looked at last
var _done: bool ## the event that this step waits for has come
var _lays: int
var _face: Texture2D
var _cheer: float ## the panel lights up after a step that was done


func _init(fight: FightView, hand: HandView, marks: LandMarks) -> void:
	_fight = fight
	_hand = hand
	_marks = marks
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 100
	visible = false
	fight.told.connect(_heard)
	hand.land_asked.connect(func(_n: int) -> void: _done = _done or _is("gain"))


static func many() -> int:
	return data["lessons"].size()


static func lesson(n: int) -> Dictionary:
	return data["lessons"][n]


## The opponent of a lesson
static func foe(n: int, rules: Rules) -> Foe:
	var l := lesson(n)
	var f := Foe.new()
	f.name = "연습 상대"
	f.tongue = "ko"
	f.tribe = l["foe"]["tribe"]
	f.deck.assign(l["foe"]["cards"])
	f.table = rules.tables[n % rules.tables.size()]
	f.skill = {"pause": l["foe"]["pause"], "mana": l["theirs"]}
	return f


## The match of this lesson has just been set up
func begin(n: int) -> void:
	at = n
	var l := lesson(n)
	_fight.teaches = true
	_fight.foe_waits = true
	_fight.game.longer = int(l["more"])
	_fight.game.gush[0] = l["mine"]
	for h: HandCard in _fight.game.hands[0]: # nobody waits before the first step
		h.ready = 0
	_face = CardFaces.portrait(l["guide"])
	_tick = 0
	step = -1
	visible = true
	_next()


func end() -> void:
	at = -1
	visible = false
	_face = null


func _steps() -> Array:
	return lesson(at)["steps"]


func _now() -> Dictionary:
	return _steps()[step] if at >= 0 else {}


func _is(what: String) -> bool:
	return visible and _now()["do"] == what


func _next() -> void:
	step += 1
	_t = 0
	_done = false
	_cheer = 1 if step else 0
	var s := _now()
	var g := _fight.game
	_lays = g.lays[0]
	_fight.foe_stands = s["do"] != "win"
	if s.get("foe"):
		_fight.foe_waits = false
	if s["do"] == "lay": # its card must not rest just now
		for h: HandCard in g.hands[0]:
			if _fight.rules.cards[h.card].land:
				h.ready = g.tick
	if s.has("card"):
		_hand.turn_to(s["card"])
	var n := 0
	for card: String in s.get("spawn", []):
		var on := _front()
		var p := _fight.rules.places[on]
		var there := Vector2(p.x, p.y - 20)
		for u in g.units: # the great one of the lesson shows on them what it can do
			if u.team == 0 and u.card == s.get("before", ""):
				on = u.at
				there = Vector2(u.x, u.y - 42)
				_fight.look_again()
		g._add(1, card, on, there.x - 40 + n * 20, there.y + (n % 2) * 12)
		n += 1
	if step:
		Sound.play("coin")


## Our land that lies nearest to the foe
func _front() -> int:
	var best := 1
	for n in range(1, 4):
		if _fight.game.lands[n].owner == 0:
			best = n
	return best


func _heard(e: Dictionary) -> void:
	if not visible or e.get("team", -1) != 0:
		return
	match e["type"]:
		"capture":
			_done = _done or _is("take")
		"fire":
			_done = _done or _is("burn")
		"aura":
			_done = _done or _is("aura")


func _ready_now() -> bool:
	var g := _fight.game
	var s := _now()
	match s["do"]:
		"lay":
			return g.lays[0] > _lays or not _free_place()
		"send":
			return g.units.any(func(u: Body) -> bool: return u.team == 0 and u.card == s["card"])
		"mana":
			return g.mana[0] >= _fight.rules.cards[s["card"]].cost and _t > READ
		"bond":
			return g.level(0, s["tribe"]) > 0
		"read":
			return _t > READ
		"win":
			return false
	return _done


func run(dt: float) -> void:
	if not visible:
		return
	if _fight.game.winner >= 0:
		visible = false
		return
	if not _is("win"): # the clock stands still while one learns
		_fight.game.longer += _fight.game.tick - _tick
	_tick = _fight.game.tick
	_t += dt
	_cheer = maxf(0, _cheer - dt * 1.4)
	if _now().has("card") and fmod(_t, 1.5) < dt and not _hand.busy(): # the wheel comes back to it
		_hand.turn_to(_now()["card"])
	if _t > 0.8 and _ready_now():
		_next()
	modulate.a = move_toward(modulate.a, 0.0 if quiet else 1.0, dt * 6)
	queue_redraw()


# ---- what is seen

func _on_screen(p: Vector3) -> Vector2:
	return _fight.camera.unproject_position(p)


func _place(n: int) -> Vector2:
	var p := _fight.rules.places[n]
	return _on_screen(_fight.field.at(p.x, p.y) * Shapes.S)


func _free_place() -> int:
	for n: int in [2, 1, 3]:
		if not _fight.game.lands[n].kind and _fight.game.may_lay(0, n):
			return n
	return 0


## A unit of the hand that can be sent and whose kind is not on the table yet
func _another(tribe: String) -> String:
	var g := _fight.game
	for h: HandCard in g.hands[0]:
		var c := _fight.rules.cards[h.card]
		if c.is_unit() and c.tribe == tribe and h.ready <= g.tick and c.cost <= 5 and not g.units.any(func(u: Body) -> bool: return u.team == 0 and u.card == h.card):
			return h.card
	return ""


func _draw() -> void:
	if at < 0 or not _fight.game or _fight.game.winner >= 0:
		return
	if not _hand.busy(): # not in the way of the real finger
		_show_how()
	_panel()


func _show_how() -> void:
	var g := _fight.game
	var s := _now()
	match s["do"]:
		"lay":
			if _free_place() and _hand.spot_of_land() != Vector2.INF:
				_drag(_hand.spot_of_land(), _place(_free_place()))
		"send":
			_drag(_hand.spot_of(s["card"]), _place(_front()))
		"bond":
			var card := _another(s["tribe"])
			if card and g.units.size() < 9:
				_hand.turn_to(card)
				_drag(_hand.spot_of(card), _place(_front()))
		"burn":
			for u in g.units:
				if u.team == 1 and u.hp > 0:
					_drag(_hand.spot_of("firestorm"), _on_screen(_fight.field.at(u.x, u.y) * Shapes.S))
					break
		"aura":
			for h: HandCard in g.hands[0]:
				if _fight.rules.cards[h.card].aura and h.ready <= g.tick:
					_press(_hand.spot_of(h.card))
					break
		"gain":
			_press(_marks._spot(_front()))
		"take":
			var goal := 5
			for n: int in [4, 5]:
				if g.lands[n].kind and g.lands[n].owner == 1:
					goal = n
					break
			_point(_place(goal) - Vector2(0, 26))
		"mana":
			var r := Rect2(_hand._mana.position, _hand._mana.size).grow(4 + 2 * sin(_t * 6))
			draw_style_box(Style.box(Color.TRANSPARENT, 12, Goth.LIGHT, 3), r)
		"win":
			_point(_on_screen(LandsView.DECK_AT[1] + Vector3(0, 1.1, 0)) - Vector2(0, 14))


## Who speaks, what is to be done, and how far the lesson has come
func _panel() -> void:
	var wide := minf(size.x - 20, 460)
	var r := Rect2((size.x - wide) / 2, 112 + ScreenFit.cut, wide, HIGH)
	Goth.light(self, r.get_center(), wide * 0.6, 0.12 + 0.6 * _cheer)
	Goth.panel(self, r, 30, Color("3b2f16").lerp(Color("7a5c1e"), _cheer), Color("120d05"), 0.12)
	var c := r.position + Vector2(50, HIGH / 2)
	LobbyHead.round_picture(self, _face, c, 33)
	var text := Words.of(_now()["say"])
	var x := r.position.x + 96
	var room := r.end.x - 20 - x
	var px := 17
	var lines := _fold(text, px, room)
	while lines.size() > (2 if px > 14 else 3) and px > 11:
		px -= 1
		lines = _fold(text, px, room)
	for i in lines.size():
		Style.write(self, lines[i], Vector2(x, r.get_center().y - 5 + (i - (lines.size() - 1) / 2.0) * (px + 5)), px, Style.CREAM, 0, 0.8)
	for i in _steps().size():
		draw_circle(Vector2(x + 4 + i * 13, r.end.y - 14), 3.6, Goth.LIGHT if i < step else Color.WHITE if i == step else Color(1, 1, 1, 0.25), true, -1, true)


## Words, or letters where a language has no spaces, in lines that are not wider than this
static func _fold(text: String, px: int, room: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	var parts: PackedStringArray = text.split("") if Words.now in Words.UNSPACED else text.split(" ")
	var between := "" if Words.now in Words.UNSPACED else " "
	for part in parts:
		var more := line + between + part if line else part
		if line and Style.BOLD.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			out.append(line)
			line = part
		else:
			line = more
	out.append(line)
	return out


func _point(p: Vector2) -> void:
	var y := p.y - absf(sin(_t * 4)) * 14
	for q: Array in [[7.0, Color(Style.COAL, 0.7)], [4.0, Goth.LIGHT]]:
		draw_polyline(PackedVector2Array([Vector2(p.x - 14, y - 14), Vector2(p.x, y), Vector2(p.x + 14, y - 14)]), q[1], q[0], true)


func _press(p: Vector2) -> void:
	if p == Vector2.INF:
		return
	var t := fposmod(_t, 1.1) / 1.1
	draw_arc(p, 20 + 26 * t, 0, TAU, 40, Color(Goth.LIGHT, 1 - t), 3, true)
	_finger(p + Vector2(10, 12) * (1 - smoothstep(0.1, 0.4, t)), t > 0.35 and t < 0.75)


func _drag(from: Vector2, to: Vector2) -> void:
	if from == Vector2.INF:
		return
	var t := fposmod(_t, ROUND) / ROUND
	var go := smoothstep(0.2, 0.7, t)
	var way := func(k: float) -> Vector2: return from.lerp(to, k) + Vector2(26, 0) * sin(k * PI)
	for i in 15: # the way, dot by dot
		var k := i / 14.0
		draw_circle(way.call(k), 3.0, Style.MINT if k <= go else Color(1, 1, 1, 0.6), true, -1, true)
	draw_arc(to, 30 + 3 + 3 * sin(_t * 6), 0, TAU, 48, Style.MINT, 3, true)
	_finger(way.call(go), t > 0.14 and t < 0.8)


## Where the finger is: a light spot, larger while it holds the card
func _finger(p: Vector2, press: bool) -> void:
	draw_circle(p, 27 if press else 21, Color(1, 1, 1, 0.26), true, -1, true)
	draw_circle(p, 15, Color(1, 1, 1, 0.94), true, -1, true)
