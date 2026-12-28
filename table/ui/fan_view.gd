class_name FanView
extends Control
## The deck as a wheel of whole cards. A finger turns it, a tap on a side card brings that one to the middle, a tap on
## the middle one opens it. When another kind is chosen the cards are gathered into a pile and spread again.

signal opened(card: String) ## the middle card was tapped; "" if nobody knows yet what it is
signal turned ## another card came to the middle

const CARD := Vector2(100, 140)
const HIGH := 306.0
const WHEEL := 152.0 ## the middle card lies this far below the upper edge
const LEAN := 7.0 ## degrees from card to card
const FLICK := 120.0 ## a finger moves this far for one card
const NEAR := 2.08 ## how large the middle card is, and the others
const FAR := 1.5
const GATHER := 0.65 ## seconds
const SPREAD := 1.06
const BACK := preload("res://art/card_back.png")

enum Phase {REST, GATHER, SPREAD}

var _faces: CardFaces
var _cards: Array = [] ## ids; "" for one that nobody knows yet
var _next: Array = []
var _faces_here: Array[Texture2D] = []
var _at: float ## which card is in the middle, and where the wheel wants to go
var _to: float
var _speed: float
var _step: int
var _phase := Phase.REST
var _t: float ## 0 to 1 through a phase
var _pop := 1.0 ## the middle card swells a little when it arrives
var _held := false
var _moved: bool
var _from: Vector2 ## where the finger came down, and where the wheel was
var _from_at: float
var _last: float
var _when: int
var _pull: float


func _init(faces: CardFaces) -> void:
	_faces = faces
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Lays these cards out from a pile, at once
func deal(cards: Array) -> void:
	_take(cards)
	_phase = Phase.SPREAD
	_t = 0
	_held = false


## The cards that lie here go back into the pile first
func change(cards: Array) -> void:
	_next = cards
	for id: String in cards:
		if id:
			_faces.ask(id, "full")
	if _phase != Phase.GATHER:
		_t = 0
		_phase = Phase.GATHER
	_held = false


## Lets go of the pictures
func rest() -> void:
	_faces_here.clear()
	_cards = []
	_phase = Phase.REST
	_held = false


func middle() -> int:
	return posmod(roundi(_to), _cards.size()) if _cards else -1


func _take(cards: Array) -> void:
	_cards = cards
	_next = []
	_faces_here.clear()
	_faces_here.resize(cards.size())
	for id: String in cards:
		if id:
			_faces.ask(id, "full")
	_at = 0
	_to = 0
	_speed = 0
	_step = 0


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not _cards:
		return
	var here := _fetch()
	if _phase != Phase.REST or _held or _at != _to or _pop < 1:
		var left := minf(dt, 0.2)
		while left > 0:
			run(minf(left, 0.033), here)
			left -= 0.033
		queue_redraw()


## True when every picture has come
func _fetch() -> bool:
	var all := true
	for i in _cards.size():
		if _cards[i] and not _faces_here[i]:
			_faces_here[i] = _faces.got(_cards[i], "full")
			if _faces_here[i]:
				queue_redraw()
			else:
				all = false
	return all


func run(dt: float, here: bool = true) -> void:
	if _phase == Phase.REST and not _held:
		_speed += ((_to - _at) * 150 - _speed * 21) * dt
		_at += _speed * dt
		if absf(_to - _at) < 0.002 and absf(_speed) < 0.02:
			_at = _to
			_speed = 0
	_pop = minf(1, _pop + dt * 5)
	if roundi(_at) != _step:
		_step = roundi(_at)
		if _cards.size() > 1:
			_pop = 0
			turned.emit()
			Sound.play("flick")
	match _phase:
		Phase.GATHER:
			_t += dt / GATHER
			if _t >= 1:
				_take(_next)
				_phase = Phase.SPREAD
				_t = 0
		Phase.SPREAD:
			if here or _t < 0.2: # the pile waits for its pictures, face down
				_t += dt / SPREAD
			if _t >= 1:
				_phase = Phase.REST


# ---- where the cards lie

## How many places a card is from the middle
func _turn(i: int) -> float:
	var n := _cards.size()
	var k := i - _at
	return k - n * roundf(k / n) if n > 1 else k


## Where a card is k places from the middle: x and y, lean, size
func _seat(k: float) -> Array[float]:
	var a := absf(k)
	var near := minf(a, 1)
	return [size.x / 2 + signf(k) * (132 * near + 84 * maxf(0, a - 1)), WHEEL + 7 * a * a + 14 * near, k * LEAN, lerpf(NEAR, FAR, smoothstep(0, 1, near))]


func _draw() -> void:
	var order := range(_cards.size())
	order.sort_custom(func(a: int, b: int) -> bool: return absf(_turn(a)) > absf(_turn(b)))
	for i: int in order:
		_draw_card(i)
	draw_set_transform(Vector2.ZERO)


func _draw_card(i: int) -> void:
	var n := _cards.size()
	var k := _turn(i)
	var a := absf(k)
	var s := _seat(k)
	var seen := clampf((minf(n / 2.0, 2.6) - a) / 0.42, 0, 1) if n > 1 else 1.0
	var flip := 1.0
	if _phase != Phase.REST:
		var going := _phase == Phase.GATHER
		var sec := _t * (0.52 if going else 0.85)
		var late := minf(a, 2.5) * 0.05 # the outer ones start first and arrive last
		var pile := smoothstep(0, 1, (sec - (0.125 - late)) / 0.27) if going else 1 - smoothstep(0, 1, (sec - 0.14 - late * 1.6) / 0.36)
		var over := smoothstep(0, 1, (sec - 0.1) / 0.24) if going else 1 - smoothstep(0, 1, (sec - 0.2 - late * 1.6) / 0.3)
		var drop := smoothstep(0, 1, (sec - 0.38) / 0.14) if going else 1 - smoothstep(0, 1, sec / 0.16)
		s[0] = lerpf(s[0], size.x / 2 + (i % 3 - 1) * 2, pile)
		s[1] = lerpf(s[1], WHEEL + 4 - i * 1.5, pile) + drop * 140 - sin(pile * PI) * 14
		s[2] = lerpf(s[2], (i % 3 - 1) * 2.2, pile)
		s[3] = lerpf(s[3], 1.7, pile) * (1 - drop * 0.25)
		flip = cos(over * PI)
		seen = maxf(seen, 1.0 if pile > 0.55 else 0.0) * (1 - drop)
	elif a < 0.5 and n > 1:
		s[3] *= 1 + 0.02 * sin(_pop * PI)
	if seen < 0.01:
		return
	draw_set_transform(Vector2(s[0], s[1]), deg_to_rad(s[2]), Vector2(s[3] * maxf(0.04, absf(flip)), s[3]))
	var r := Rect2(-CARD / 2, CARD)
	for q: Array in [[4.0, 0.16], [2.0, 0.26], [0.6, 0.34]]:
		draw_style_box(Style.box(Color(0, 0, 0, q[1] * seen), 5 + q[0]), Rect2(r.position + Vector2(0, 1.6), r.size).grow(q[0]))
	var face := _faces_here[i]
	var light := 1 - 0.05 * minf(a, 1)
	if face and flip > 0:
		draw_texture_rect(face, r, false, Color(light, light, light, seen))
	else:
		Style.picture(self, BACK, r, 5, Color(light, light, light, seen))


# ---- the finger

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_down(b.position)
			else:
				_up(b.position)
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _cards.size() > 1 and absf(_at - _to) < 0.4:
			_to += 1 if b.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
	elif e is InputEventMouseMotion and _held:
		_drag(e.position.x)


func _down(at: Vector2) -> void:
	if _phase != Phase.REST or not _cards:
		return
	_held = true
	_moved = false
	_from = at
	_from_at = _at
	_last = at.x
	_when = Time.get_ticks_usec()
	_pull = 0


func _drag(x: float) -> void:
	_moved = _moved or absf(x - _from.x) > 7
	if not _moved:
		return
	var now := Time.get_ticks_usec()
	_pull = lerpf(_pull, (_last - x) / FLICK / maxf(0.001, (now - _when) / 1e6), 0.4)
	_last = x
	_when = now
	var go := (_from.x - x) / FLICK
	_at = _from_at + go if _cards.size() > 1 else clampf(go * 0.25, -0.35, 0.35) # a card alone only gives way a little


func _up(at: Vector2) -> void:
	if not _held:
		return
	_held = false
	if not _moved:
		_tap(at)
		return
	if Time.get_ticks_usec() - _when > 80000: # the finger had come to rest
		_pull = 0
	_speed = clampf(_pull, -9, 9)
	_to = roundf(_at + clampf(_pull * 0.22, -3, 3)) if _cards.size() > 1 else 0.0


func _tap(at: Vector2) -> void:
	var best := -1
	for i in _cards.size():
		var k := _turn(i)
		var s := _seat(k)
		var p := Transform2D(deg_to_rad(s[2]), Vector2.ONE * s[3], 0, Vector2(s[0], s[1])).affine_inverse() * at
		if Rect2(-CARD / 2, CARD).has_point(p) and (best < 0 or absf(k) < absf(_turn(best))):
			best = i
	if best < 0:
		_to = roundf(_at)
	elif absf(_turn(best)) < 0.5:
		opened.emit(_cards[best])
	else:
		_to = roundf(_at + _turn(best))
