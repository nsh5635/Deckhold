class_name Flight
extends RefCounted
## A dragon comes: one round close about the table, one through the sky over it, then down to its place. Only the picture;
## the rules wait for both sides meanwhile (see FightView). Places in body heights, numbers in data/flight.json.

const FILE := "res://data/flight.json"
const LOOK := 0.05 ## seconds ahead: where it looks
const TRAIL := 1 / 60.0

static var _data: Dictionary
var place: Vector3
var stand: Basis ## which way it looks, and how it leans into the turn
var heading: float
var fall: float ## 0 to 1: how near to its landing
var _t: float
var _due: float
var _said: int
var _stage: FightView
var _tribe: String
var _goal: Vector3
var _middle: Vector3
var _half: Vector3
var _first: float ## the angle it comes from
var _tails: Array[Sweep] = []
var _size: float
var _own: float ## its size when it stands


static func data() -> Dictionary:
	if not _data:
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func flies(card: String) -> bool:
	return card in data()["cards"]


## The painting of it that leaps out of its card; the public repository has none
static func painting(card: String) -> String:
	return "res://units/%s/rise.webp" % card


static func rises(card: String) -> bool:
	return flies(card) and ResourceLoader.exists(painting(card))


static func long() -> float:
	var d := data()
	return d["table"]["time"] + d["sky"]["time"] + d["land"]


## goal: where it will hang in the air; rim: what the screen shows of the table
func _init(stage: FightView, f: Fighter, goal: Vector3, rim: AABB) -> void:
	_stage = stage
	_tribe = stage.rules.cards[f.card].tribe
	_goal = goal
	_middle = rim.get_center()
	_half = rim.size / 2
	_first = PI / 2 if f.team == 0 else -PI / 2 # from its owner's side of the table
	_own = f.size
	_size = _own * float(data()["big"])
	for i in 2:
		var s := Sweep.new(Breath.FIRE[_tribe].lightened(0.15), 0.75)
		stage.fx.add_child(s)
		_tails.append(s)
	place = _at(0)


## How large it is just now, as if it were nearer to the eye
func size() -> float:
	return _size


func over() -> bool:
	return _t >= long()


func clear() -> void:
	for s in _tails:
		s.queue_free()
	_tails.clear()


func _ring(which: String, a: float) -> Vector3:
	var d: Dictionary = data()[which]
	return Vector3(_middle.x + cos(a) * _half.x * d["wide"], d["high"], _middle.z + sin(a) * _half.z * d["deep"] - _half.z * d["back"])


func _at(t: float) -> Vector3:
	var d := data()
	var one: float = d["table"]["time"]
	var two: float = d["sky"]["time"]
	var a := _first + TAU * (t / one if t < one else 1 + (t - one) / two)
	var p := _ring("table", a).lerp(_ring("sky", a), smoothstep(one - 0.45, one + 0.55, t))
	var out_ := 1 - smoothstep(0, d["come"], t)
	p += Vector3(cos(a) * _half.x, 0.6, sin(a) * _half.z) * out_ * 0.9
	return p.lerp(_goal, smoothstep(one + two - 0.1, long(), t))


func run(dt: float) -> void:
	_t += dt
	var d := data()
	place = _at(_t)
	var way := _at(_t + LOOK) - _at(_t - LOOK)
	var next := _at(_t + 3 * LOOK) - _at(_t + LOOK)
	fall = smoothstep(long() - d["land"], long(), _t)
	_size = _own * lerpf(d["big"], 1, fall)
	if Vector2(way.x, way.z).length() > 0.02:
		heading = atan2(way.x, way.z)
	var climb := atan2(way.y, Vector2(way.x, way.z).length())
	var turn := angle_difference(heading, atan2(next.x, next.z))
	var up := 1 - smoothstep(0.75, 1.0, fall) # it stands up straight before it lands
	stand = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, -clampf(climb, -0.8, 0.6) * up) \
		* Basis(Vector3.BACK, -clampf(turn * 2.2, -1, 1) * float(d["bank"]) * up)
	_leave_trail(dt)
	_tell()


## Long ribbons from the wings, flames behind it, and its breath high in the sky
func _leave_trail(dt: float) -> void:
	var side := stand.x * _size * 0.62
	for i in 2:
		var tip := place + side * (1 if i else -1) + Vector3(0, 0.35 * _size, 0)
		_tails[i].add(tip, tip + stand.y * 0.05 * _size, fall < 0.9, dt)
	_due += minf(dt, 0.1)
	var fire: Array = data()["fire"]
	var color := Breath.FIRE[_tribe]
	while _due > TRAIL:
		_due -= TRAIL
		var tail := place - stand.z * _size * 0.55 + Vector3(randf_range(-0.2, 0.2), 0.3 * _size, randf_range(-0.2, 0.2))
		_stage.fx.breath.puff(tail, Vector3(0, 0.3, 0), color, randf_range(0.5, 0.8), 0.34, 0.5)
		if randf() < 0.5:
			_stage.fx.spark(tail, Fx.LEAF if _tribe == "elf" else Fx.STAR, color.lightened(0.5), 0.11, 1.0, Vector3(randf_range(-0.5, 0.5), randf_range(-0.4, 0.4), randf_range(-0.5, 0.5)), 0, 0.6, 0.8, 5)
		if _t > fire[0] and _t < fire[0] + fire[1]:
			var mouth := place + stand.z * _size * 0.6 + Vector3(0, 0.55 * _size, 0)
			for i in 2:
				_stage.fx.breath.puff(mouth, stand.z * randf_range(9, 13) + stand.x * randfn(0, 1.0) + Vector3(0, randfn(-1.5, 0.8), 0), color, randf_range(0.5, 0.85), 0.3, 1.9)


## Its voice, the wind on the table, and the light when it rises
func _tell() -> void:
	var d := data()
	var one: float = d["table"]["time"]
	var when: Array[float] = [0.02, one * 0.5, one, d["fire"][0], long() - 0.35]
	if _said >= when.size() or _t < when[_said]:
		return
	_said += 1
	var fx := _stage.fx
	var color := Breath.FIRE[_tribe]
	match _said:
		1:
			_stage.sound("cry_" + _tribe)
			_stage.wind()
			fx.jolt(0.02)
		2:
			_stage.sound("swing")
			_stage.wind()
		3: # up into the sky
			_stage.sound("thunder")
			fx.flair.flash(place + Vector3(0, 0.5, 0), color.lightened(0.3), 5, 0.4)
			fx.flair.circle(_middle + Vector3(0, 0.06, 0), color, minf(_half.x, _half.z) * 1.5, 1.8, 1.6)
			fx.ring(_middle + Vector3(0, 0.08, 0), 0.6, 9, 0.8, color.lightened(0.3))
			fx.jolt(0.025)
		4:
			_stage.sound("fire")
		5:
			_stage.sound("swing")
