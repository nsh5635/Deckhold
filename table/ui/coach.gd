class_name Coach
extends Control
## The first match teaches the game: a guide says one thing at a time, a hand shows it, and the next thing comes when
## the player has done it. What is taught, with which cards and against whom: data/lessons.json

const FILE := "res://data/lessons.json"
const ROUND := 2.2 ## seconds for one gesture
const READ := 4.0 ## seconds for a step that only wants to be read
const HIGH := 92.0
const DARK := 0.62 ## how dark everything else is
const LOOK := 4.5 ## seconds that a step which is a fight stays dark; then the whole table must be seen
const NOWHERE := 9 ## no land has this number: no unit can be sent out yet
const TOLD := 7.0 ## seconds until its words leave the last step, whose goal lies behind them
const COMES := 1.5 ## seconds that a foe has on our land before everything stands still
const WEAK := 240.0 ## health of who comes alone, so that he is surely beaten
const LEAST := 0.35 ## part of their health that our own keep
const MARCH := 1.6 ## how fast the last step goes
const WINDOWS := 6 ## as in shaders/spot.gdshader

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))

var at := -1 ## which lesson, -1 for none
var quiet: bool ## great words stand over the table just now
var step: int
var guarded: int ## the land that is being taken from us in this step
var stopped: bool ## everything waits until somebody is sent there
var _fight: FightView
var _hand: HandView
var _marks: LandMarks
var _t: float
var _tick: int ## of the match, when it was looked at last
var _done: bool ## the event that this step waits for has come
var _lays: int
var _face: Texture2D
var _shade := ColorRect.new()
var _night: float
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
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spot.gdshader")
	_shade.material = m
	_shade.show_behind_parent = true
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_shade)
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
	f.map = l["map"]
	f.laid = l["foe"]["laid"]
	f.ours = l["ours"]
	f.skill = {"pause": l["foe"]["pause"], "mana": l["theirs"]}
	return f


## The match of this lesson has just been set up
func begin(n: int) -> void:
	at = n
	var l := lesson(n)
	_fight.teaches = true
	_fight.foe_waits = true
	_fight.game.firm = true
	_fight.game.longer = int(l["more"])
	for d in _fight.game.decks:
		d.max_hp = l["wall"]
		d.hp = d.max_hp
	_fight.game.gush[0] = l["mine"]
	for h: HandCard in _fight.game.hands[0]: # nobody waits before the first step
		h.ready = 0
	_face = CardFaces.portrait(l["guide"])
	_tick = 0
	step = -1
	_night = 0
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


## The last step has been read, and our own are on their way
func marching() -> bool:
	return _is("win") and _t > LOOK / 2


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
	for h: HandCard in g.hands[0]: # whoever used it up too early gets it once more
		var c := _fight.rules.cards[h.card]
		if h.card == s.get("card", "") or s["do"] == "burn" and h.card == "firestorm" or s["do"] == "aura" and c.aura:
			h.spent = false
			h.ready = mini(h.ready, g.tick)
	if s.has("full"):
		g.mana[0] = maxf(g.mana[0], s["full"])
	if s.has("drain"): # so that one sees it fill
		g.mana[0] = s["drain"]
	g.halted = s["do"] not in ["take", "guard", "win"]
	g.tied = s["do"] == "guard"
	stopped = false
	g.only = 0
	if s["do"] not in ["take", "win", "guard"]: # else the middle would be taken before its turn
		g.only = _front() if g.lands[_front()].owner == 0 else NOWHERE
	guarded = _bare() if s["do"] == "guard" else 0
	_spawn()
	if s.has("joy"):
		Sound.play("medal")
	elif step:
		Sound.play("coin")


## One of our lands on which nobody of ours stands
func _bare() -> int:
	for n in [1, 2, 3]:
		if _fight.game.lands[n].owner == 0 and not _has(0, n):
			return n
	return 1


## The foes of this step
func _spawn() -> void:
	var s := _now()
	var g := _fight.game
	var n := 0
	for card: String in s.get("spawn", []):
		var on := guarded if guarded else _front()
		var p := _fight.rules.places[on]
		var there := Vector2(p.x, p.y - 20)
		for u in g.units: # the great one of the lesson shows on them what it can do
			if u.team == 0 and u.card == s.get("before", ""):
				on = u.at
				there = Vector2(u.x, u.y - 42)
				_fight.look_again()
		if guarded:
			there.x += 40
		g._add(1, card, on, there.x - 40 + n * 20, there.y + (n % 2) * 12)
		if guarded:
			g.units[-1].hp = WEAK
		elif s["do"] == "burn": # one fire is enough
			g.units[-1].hp = minf(g.units[-1].hp, _fight.rules.cards["firestorm"].damage)
		n += 1


func _has(team: int, n: int) -> bool:
	return _fight.game.units.any(func(u: Body) -> bool: return u.team == team and u.hp > 0 and u.at == n and u.to < 0)


## A foe is on our land: everything stops until one of ours is there too, and goes on until the foe is beaten
func _watch() -> void:
	var g := _fight.game
	var was := stopped
	stopped = _t > COMES and not _has(0, guarded) and _has(1, guarded)
	g.halted = stopped
	g.only = guarded if stopped else 0
	if stopped:
		_serve(_now()["card"])
		if not was:
			Sound.play("horn")
			_hand.turn_to(_now()["card"])


## There is always enough for what is asked here
func _serve(card: String) -> void:
	var g := _fight.game
	g.mana[0] = maxf(g.mana[0], _fight.rules.cards[card].cost)
	for h: HandCard in g.hands[0]:
		if h.card == card:
			h.ready = mini(h.ready, g.tick)
			if h.spent and g.casts.is_empty(): # used up in an earlier step already
				h.spent = false


## The fire must find somebody: until it has fallen nobody else can beat them
func _keep_foes() -> void:
	var g := _fight.game
	var much: float = _fight.rules.cards["firestorm"].damage
	var left := false
	for u in g.units:
		if u.team == 1 and u.hp > 0:
			u.hp = minf(u.max_hp, much)
			left = true
	if not left:
		_spawn()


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
		"magic":
			_done = _done or _is("burn")
		"capture":
			_done = _done or _is("take")
		"aura":
			_done = _done or _is("aura")


func _ready_now() -> bool:
	var g := _fight.game
	var s := _now()
	match s["do"]:
		"lay":
			return g.lays[0] > _lays or not _free_place()
		"send":
			return (g.units.any(func(u: Body) -> bool: return u.team == 0 and u.card == s["card"]) or g.hands[0].any(func(h: HandCard) -> bool: return h.spent and h.card == s["card"])) and not _fight.revealing()
		"mana":
			return g.mana[0] >= _fight.rules.cards[s["card"]].cost and _t > READ
		"bond":
			return g.level(0, s["tribe"]) > 0 and not _fight.revealing()
		"read":
			return _t > READ
		"burn":
			return _done and not _has(1, _front()) and not _fight.camera.dashing()
		"guard":
			return _t > COMES and not g.units.any(func(u: Body) -> bool: return u.team == 1 and u.hp > 0)
		"take":
			return _done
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
	if quiet and _now().has("drain"): # it fills only when the words about it can be read
		_t = 0
		_fight.game.mana[0] = _now()["drain"]
	_cheer = 0.75 + 0.25 * sin(_t * 6) if _now().has("joy") else maxf(0, _cheer - dt * 1.4)
	if _now().has("card") and fmod(_t, 1.5) < dt and not _hand.busy(): # the wheel comes back to it
		_hand.turn_to(_now()["card"])
	for u in _fight.game.units: # each card is lent once: whoever fell could not come back
		if u.team == 0 and u.hp > 0:
			u.hp = maxf(u.hp, u.max_hp * LEAST)
	if _is("guard"):
		_watch()
	elif _is("burn") and not _done:
		_serve("firestorm")
		_keep_foes()
	if _t > 0.8 and _ready_now():
		_next()
	modulate.a = move_toward(modulate.a, 0.0 if quiet or _is("win") and _t > TOLD else 1.0, dt * 6)
	_dim(dt)
	queue_redraw()


# ---- what is lit

## Everything grows dark but the places where the next thing is done
func _dim(dt: float) -> void:
	var fights: bool = _now()["do"] in ["take", "win"] or _is("guard") and not stopped
	var goal := 0.0 if fights and (_t > LOOK or guarded) else DARK
	if _hand.busy(): # the card under the finger must be seen on its way
		goal = minf(goal, 0.3)
	var list := _lit()
	if not list:
		goal = 0
	_night = move_toward(_night, goal, dt * 1.6)
	var m: ShaderMaterial = _shade.material
	var windows := PackedVector4Array()
	windows.resize(WINDOWS)
	for i in mini(list.size(), WINDOWS):
		var c := list[i].get_center()
		windows[i] = Vector4(c.x, c.y, list[i].size.x / 2, list[i].size.y / 2)
	m.set_shader_parameter("size", size)
	if list: # else the old ones close softly
		m.set_shader_parameter("windows", windows)
		m.set_shader_parameter("many", mini(list.size(), WINDOWS))
	m.set_shader_parameter("dark", _night)


func _lit() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var g := _fight.game
	var s := _now()
	match s["do"]:
		"lay":
			if _free_place():
				out = [_round(_hand.spot_of_land(), 34, 34), _ground(_free_place())]
		"send":
			out = [_card(s["card"]), _ground(_front())]
		"guard":
			out = [_card(s["card"]), _ground(guarded)]
		"bond":
			var card := _another(s["tribe"])
			if card:
				out = [_card(card), _ground(_front())]
		"burn":
			out = [_round(_hand.spot_of("firestorm"), 34, 34)]
			var crowd := Rect2()
			for u in g.units:
				if u.team == 1 and u.hp > 0:
					var r := _round(_on_screen(_fight.field.at(u.x, u.y) * Shapes.S), 34, 44)
					crowd = crowd.merge(r) if crowd.size else r
			if crowd.size:
				out.append(crowd)
		"aura":
			for h: HandCard in g.hands[0]:
				if _fight.rules.cards[h.card].aura:
					out.append(_round(_hand.spot_of(h.card), 32, 34))
		"gain":
			out = [_round(_marks._spot(_front()), 34, 34)]
		"take":
			out = [_ground(_goal()), _card("")]
		"mana":
			out = [Rect2(_hand._mana.position, _hand._mana.size).grow(9), _card(s["card"])]
		"win":
			out = [_round(_on_screen(_fight.castle_at(1) + Vector3(0, 0.55, 0)), 62, 62)]
	return out.filter(func(r: Rect2) -> bool: return r.position.is_finite())


func _round(p: Vector2, half_wide: float, half_high: float) -> Rect2:
	return Rect2(p - Vector2(half_wide, half_high), Vector2(half_wide, half_high) * 2)


## The card in the middle of the wheel, or a small one in the row; "" for the whole wheel
func _card(card: String) -> Rect2:
	if not card:
		return Rect2(6, _hand.top() + 168, size.x - 12, size.y - _hand.top() - 172)
	var p := _hand.spot_of(card)
	return _round(p, 34, 34) if p.y < _hand.top() + 200 else Rect2(p.x - 70, _hand.top() + 164, 140, size.y - _hand.top() - 168)


func _ground(n: int) -> Rect2:
	var p := _fight.rules.places[n]
	var r := Rect2(_place(n), Vector2.ZERO)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		r = r.expand(_on_screen(_fight.field.at(p.x + q.x * p.w / 2, p.y + q.y * p.h / 2) * Shapes.S))
	return r.grow(6)


## The land that is to be taken
func _goal() -> int:
	for n: int in [3, 4, 5]:
		if _fight.game.lands[n].kind and _fight.game.lands[n].owner != 0:
			return n
	return 5


# ---- what is seen

func _on_screen(p: Vector3) -> Vector2:
	return _fight.camera.on_screen(p)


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
		"guard":
			var r := _ground(guarded).grow(3 + 3 * sin(_t * 8))
			draw_style_box(Style.box(Color(Style.CORAL, 0.16), 14, Style.CORAL, 4), r)
			if stopped:
				_drag(_hand.spot_of(s["card"]), _place(guarded))
		"bond":
			var card := _another(s["tribe"])
			if card and g.units.size() < 9:
				_hand.turn_to(card)
				_drag(_hand.spot_of(card), _place(_front()))
		"burn":
			_press(_hand.spot_of("firestorm"))
		"aura":
			for h: HandCard in g.hands[0]:
				if _fight.rules.cards[h.card].aura and h.ready <= g.tick:
					_press(_hand.spot_of(h.card))
					break
		"gain":
			_press(_marks._spot(_front()))
		"take":
			_point(_place(_goal()) - Vector2(0, 26))
		"mana":
			var r := Rect2(_hand._mana.position, _hand._mana.size).grow(8 + 3 * sin(_t * 6))
			draw_style_box(Style.box(Color.TRANSPARENT, 20, Goth.LIGHT, 4), r)
			_point(Vector2(r.position.x + 28 + (r.size.x - 130) * minf(1, g.mana[0] / 10), r.position.y - 6))
		"win":
			_point(_on_screen(_fight.castle_at(1) + Vector3(0, 1.1, 0)) - Vector2(0, 14))


func _say() -> String:
	var s := _now()
	if _is("guard"):
		return s["stop"] if stopped else s["hold"] if _has(0, guarded) else s["say"]
	return s["say"]


## Who speaks, what is to be done, and how far the lesson has come
func _panel() -> void:
	var wide := minf(size.x - 20, 460)
	var r := Rect2((size.x - wide) / 2, 112 + ScreenFit.cut, wide, HIGH)
	Goth.light(self, r.get_center(), wide * 0.6, 0.12 + 0.6 * _cheer)
	Goth.panel(self, r, 30, (Color("6e1f16") if stopped else Color("3b2f16")).lerp(Color("7a5c1e"), _cheer), Color("120d05"), 0.12)
	var c := r.position + Vector2(50, HIGH / 2)
	LobbyHead.round_picture(self, _face, c, 33)
	var text := Words.of(_say())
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
