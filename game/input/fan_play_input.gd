extends "card_play_input.gd"
## Rotating-fan input (3D battle): swipe the fan sideways to turn it, tap a
## card to bring it to the middle, pull a card up and drop it on the field,
## hold a card still to see its full version until the finger lifts or moves on,
## or tap the field to play the middle card. `deck` is a DeckRing: all 8 cards
## turn, and a played card rests before it can be played again.
## Only mouse events are read: Godot turns the first touch into one, and
## reading both would handle every touch twice.

const CardDial = preload("card_dial.gd")
const Layout = preload("res://game/view/layout.gd")

const DEAD_ZONE := 9.0
const HOLD := 0.35 # seconds
const PEEK_DEAD_ZONE := 18.0 # a finger that holds a card may tremble
const TICK_MS := 10
const NOT_READY := "아직 준비 중인 카드예요"

signal drag_changed(slot: int) # -1 when no card is held
signal rejected(text: String)

var dial: CardDial
var drag_slot := -1
var peek_slot := -1 # card shown in full, -1 = none
var drag_pos := Vector2.ZERO
var _press = null # {"at", "i", "mode", "us"}


func setup(p_sim, p_deck, screen_to_tile: Callable, slot_at: Callable, p_team: int = 0) -> void:
	super(p_sim, p_deck, screen_to_tile, slot_at, p_team)
	dial = CardDial.new(deck.hand.size())


func _ready() -> void:
	_sync()


func _process(delta: float) -> void:
	advance(delta)


func advance(dt: float) -> void:
	if dial.update(dt) > 0:
		Input.vibrate_handheld(TICK_MS)
	if _press != null and _press.mode == "" and _press.i >= 0 and peek_slot < 0:
		_press.held += dt
		if _press.held >= HOLD:
			peek_slot = _press.i
			Input.vibrate_handheld(TICK_MS)
	_sync()


func _unhandled_input(event: InputEvent) -> void:
	var used := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		used = press(event.position) if event.pressed else release(event.position)
	elif event is InputEventMouseMotion and _press != null:
		used = move(event.position)
	if used:
		get_viewport().set_input_as_handled()


func press(p: Vector2) -> bool:
	if sim.winner() != -1 or p.y >= Layout.HOME_ZONE_Y:
		return false
	var i := dial.hit(p)
	if i < 0 and p.y < Layout.hand_y():
		return play_at(selected, p) if selected >= 0 else false
	_press = {"at": p, "i": i, "mode": "", "held": 0.0, "us": Time.get_ticks_usec()}
	dial.press(p.x)
	return true


func move(p: Vector2) -> bool:
	if _press == null:
		return false
	var now := Time.get_ticks_usec()
	var d: Vector2 = p - _press.at
	if _press.mode == "" and d.length() >= (DEAD_ZONE if peek_slot < 0 else PEEK_DEAD_ZONE):
		peek_slot = -1
		# The first direction decides: up pulls the card out, sideways turns.
		if _press.i >= 0 and -d.y > absf(d.x) * 0.75:
			dial.stop()
			if is_ready(_press.i):
				_press.mode = "pull"
				_set_drag(_press.i)
			else:
				_press.mode = "refused"
				rejected.emit(NOT_READY)
		else:
			_press.mode = "turn"
	if _press.mode == "turn":
		dial.move(p.x, (now - _press.us) / 1e6)
	drag_pos = p
	_press.us = now
	return true


func release(p: Vector2) -> bool:
	if _press == null:
		return false
	var was: Dictionary = _press
	_press = null
	var peeked := peek_slot >= 0
	peek_slot = -1
	if was.mode == "pull":
		var slot := drag_slot
		_set_drag(-1)
		if p.y < Layout.hand_y():
			play_at(slot, p)
		return true
	# A finger that rested before lifting does not throw the fan.
	if Time.get_ticks_usec() - was.us > 80000:
		dial.vel = 0.0
	dial.release()
	if was.mode == "" and was.i >= 0 and not peeked:
		dial.focus(was.i)
	return true


## Whole tap at once (scripts and tests).
func tap(screen_pos: Vector2) -> bool:
	if not press(screen_pos):
		return false
	release(screen_pos)
	return true


## Turns straight to a hand slot (scripts and tests).
func show_slot(slot: int) -> void:
	dial.stop()
	dial.focus(slot)
	for i in 60:
		dial.update(1.0 / 60.0)
	_sync()


func play_at(slot: int, screen_pos: Vector2) -> bool:
	var t: Vector2i = _screen_to_tile.call(screen_pos)
	if sim.winner() != -1 or t.x < 0:
		return false
	if not is_ready(slot):
		rejected.emit(NOT_READY)
		return false
	var problem: String = sim.play_problem(team, deck.card_in(slot), t.x, t.y)
	if problem != "" and problem != "no_mana":
		rejected.emit("건물끼리 겹쳐 놓을 수 없어요" if problem == "occupied" else
				"좁은 다리 앞에는 세울 수 없어요" if problem == "bridge" else
				"우리 땅의 빈 곳에만 놓을 수 있어요")
		return false
	if deck.rest_left(slot, sim.tick) > 0:
		rejected.emit("이 카드는 잠시 뒤에 다시 쓸 수 있어요")
		return false
	if not can_afford(deck.card_in(slot)):
		rejected.emit("마나가 부족해요")
		return false
	_play(slot, t)
	return true


## False for cards whose unit is not in the game yet: shown, not playable.
func is_ready(slot: int) -> bool:
	return sim.config["cards"].has(deck.card_in(slot))


func _take(slot: int, card: String) -> void:
	deck.play(slot, sim.tick, sim.config["cards"][card].get("cost", 0))


func _set_drag(slot: int) -> void:
	drag_slot = slot
	drag_changed.emit(slot)


func _sync() -> void:
	var c := dial.center()
	if c != selected:
		selected = c
		selection_changed.emit(c)
