extends RefCounted
## State and geometry of the rotating card fan (ported from the first game's
## deck_dial.lua): position, inertia, snapping to a card, fan layout and hit
## test. No drawing, no input events, no rules. Entry i is deck slot i.

const STEP := 13.0 # degrees between neighbours
const SHOW := 3.0 # cards visible on each side of the middle
const PX_PER_CARD := 92.0 # sideways finger travel for one card
const FRICTION := 6.0
const SNAP := 14.0
const MAX_VEL := 12.0
const RADIUS := 207.0
const AXIS := Vector2(220, 1079) # where the hand holds the fan
const CARD := Vector2(124, 173)

var n: int
var pos := 0.0
var vel := 0.0
var _target = null
var _grab = null # [finger x, pos] while a finger holds the fan


func _init(p_n: int) -> void:
	n = p_n


## Ring position in the middle of the fan.
func center() -> int:
	return posmod(roundi(pos), n)


## Signed distance of entry i from the middle, in cards (-n/2 .. n/2).
func offset(i: int) -> float:
	return fposmod(i - pos + n * 0.5, n) - n * 0.5


func press(x: float) -> void:
	_grab = [x, pos]
	_target = null
	vel = 0.0


func move(x: float, dt: float) -> void:
	if _grab == null:
		return
	var to: float = _grab[1] - (x - _grab[0]) / PX_PER_CARD
	if dt > 0.0:
		vel = (to - pos) / dt * 0.6 + vel * 0.4
	pos = to


func release() -> void:
	_grab = null
	vel = clampf(vel, -MAX_VEL, MAX_VEL)


func stop() -> void:
	_grab = null
	vel = 0.0


## Turns the fan until entry i is in the middle.
func focus(i: int) -> void:
	_target = pos + offset(i)
	vel = 0.0


## One frame. Returns how many cards passed the middle (for the click).
func update(dt: float) -> int:
	var before := roundi(pos)
	if _grab == null:
		var pull := minf(1.0, dt * SNAP)
		if _target != null:
			pos += (_target - pos) * pull
			if absf(_target - pos) < 0.002:
				pos = _target
				_target = null
		else:
			pos += vel * dt
			vel *= maxf(0.0, 1.0 - FRICTION * dt)
			if absf(vel) < 1.5:
				vel *= 0.5
				pos += (roundf(pos) - pos) * pull
	return absi(roundi(pos) - before)


## Visible cards back to front: {"i", "k", "ang", "at"} (at = card centre). Cards at
## the ends sink out of the fan, so the wrap to the other side is not seen.
func layout() -> Array:
	var out := []
	for i in n:
		var k := offset(i)
		if absf(k) >= SHOW + 0.6:
			continue
		var ang := deg_to_rad(k * STEP)
		var r := RADIUS - 190.0 * smoothstep(SHOW, SHOW + 0.6, absf(k))
		out.append({"i": i, "k": k, "ang": ang, "at": AXIS + Vector2(sin(ang), -cos(ang)) * r})
	out.sort_custom(func(a, b): return absf(a.k) > absf(b.k))
	return out


## Front-most entry under a screen point, or -1.
func hit(p: Vector2) -> int:
	var cards := layout()
	cards.reverse()
	for c in cards:
		var q: Vector2 = (p - c.at).rotated(-c.ang).abs()
		if q.x <= CARD.x * 0.5 and q.y <= CARD.y * 0.5:
			return c.i
	return -1
