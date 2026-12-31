class_name CameraRig
extends Camera3D
## The player moves this camera, within limits the project's owner set in the game, and it stays where it was left.
## Its place is kept as a change from "the whole table just fits", so that one setting suits every screen.

signal rested ## the hand has let go

const FOV := 38.0
## Parts of the distance that shows the whole table; steepest and flattest (0 = from above); a little to each side
const NEAREST := 0.6
const FARTHEST := 1.2
const HIGH := 0.17
const LOW := 1.15
const SIDE := 0.26
const MEASURE := 0.82 ## the angle at which the whole table is measured
const FIRST := {"polar": 1.0754, "turn": 0.051, "zoom": 1.1546, "dx": 0.0, "dz": 0.0} ## where the owner left it on 12-24
const WIDEST := 2.08 ## of the screen's 2
const WIDE_FIRST := {"polar": 0.86, "turn": 0.0, "zoom": 1.0, "dx": 0.0, "dz": 0.0} ## the same for a match that lies on its side
const DASH := 0.95 ## seconds that a look at a great skill takes
const BACK := 1.1 ## so much farther away for each step that they rise
const FILE := "user://camera.json"
const WIDE_FILE := "user://camera_wide.json"

class Pose:
	var at: Vector3
	var polar: float
	var turn: float
	var far: float
	var slide: float ## picture moved up, in points

var screen := Vector2(440, 956)
var _rim: Array[Vector3] = [Vector3(-2, 0, 2), Vector3(2, 0, -2)] ## of what the screen has to show
var _tilt := 0.0 ## and how much more from above
var _close := 1.0 ## of this map, how much nearer or farther than its rim asks for
var lens := Lens.new() ## draws the table when the screen stands upright and the match does not
var base := 0.0 ## from where the table is seen: 0 from our side, a quarter for a wide match, our side on the left
var resting := false: ## nothing of the table can be seen
	set(on):
		resting = on
		_switch()
var _turned := false
var room := Vector2(90, 680) ## the part of the screen between the clock and the hand
var fight := false ## follows the fight instead of the hand
var staged := false ## shows a scene; the hand cannot move it
var fixed := false: ## stands still as the project's owner set it: no hand moves it; after a look from nearby it comes back there
	set(on):
		fixed = on
		refit()
var focus := Vector3(0, 0.3, 0)
var above: float ## how far those who fight there rise over a person: the eye goes up and back for a dragon
var now := Pose.new()
var shake: float
var _own: Dictionary = FIRST.duplicate()
var _from: Pose
var _to: Pose
var _glide: float = 1
var _time := 1.1 ## seconds one glide takes
var _whole: Pose
var _rise: float
var _seen_now := Pose.new() ## what is really on the screen
var _dash_at := Vector3.ZERO
var _dash_long := DASH
var _dash: float = 99 ## seconds since it began
var _near: float ## how far the dash has come, 0 to 1


func _ready() -> void:
	near = 0.1
	far = 60
	add_child(lens)
	_read()
	refit()


## How the match lies, and whether it must be drawn turned
func lie(wide: bool, turned: bool) -> void:
	var to := PI / 2 if wide else 0.0
	_turned = turned
	_switch()
	if to == base:
		return
	base = to
	now.turn = base
	_read()


func _switch() -> void:
	if not is_inside_tree():
		return
	get_viewport().disable_3d = resting or _turned
	if _turned and not resting:
		var w := get_window().size
		lens.open(get_viewport(), Vector2i(w.y, w.x))
	else:
		lens.rest()


func _first() -> Dictionary:
	return WIDE_FIRST if base else FIRST


func _read() -> void:
	var kept: Variant = Keeper.read(WIDE_FILE if base else FILE)
	_own = _first().duplicate()
	if kept is Dictionary and FIRST.keys().all(func(k: String) -> bool: return kept.get(k) is float and is_finite(kept[k])):
		_own = kept


func _keep() -> void:
	Keeper.write(WIDE_FILE if base else FILE, _own)


func home() -> void:
	_own = _first().duplicate()
	_keep()
	look_at_table()


## What this map needs of the screen: a small one is seen from nearer
func measure(map: Dictionary) -> void:
	_rim.assign((map["rim"] as Array).map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2])))
	_close = map["close"]
	_tilt = map["tilt"]
	refit()


## What the screen shows of the table, in body heights
func rim() -> AABB:
	var box := AABB(_rim[0], Vector3.ZERO)
	for p in _rim:
		box = box.expand(p)
	return AABB(box.position / Shapes.S, box.size / Shapes.S)


## The screen or the room for the table has changed
func refit() -> void:
	_whole = _measure()
	if staged:
		return
	_to = _fight_pose() if fight else _table_pose()
	_glide = 1
	now = _copy(_to)
	_apply()


func look_at_table() -> void:
	fight = false
	_start(_table_pose())


func look_at_fight() -> void:
	fight = true
	_start(_fight_pose())


## Glides to a view of a scene; in no time at all if `time` is 0
func stage(at: Vector3, polar: float, turn: float, away: float, time: float) -> void:
	staged = true
	fight = false
	var p := Pose.new()
	p.at = at
	p.polar = polar
	p.turn = base + turn
	p.far = away * maxf(1, 0.46 * screen.y / screen.x)
	_start(p)
	_time = maxf(time, 0.001)
	if not time:
		_glide = 1
		now = _copy(p)


func _start(to: Pose) -> void:
	_time = 1.1
	_from = _copy(now)
	_to = to
	_glide = 0


static func _copy(p: Pose) -> Pose:
	var q := Pose.new()
	q.at = p.at
	q.polar = p.polar
	q.turn = p.turn
	q.far = p.far
	q.slide = p.slide
	return q


## A small map is seen more from above, but not when it is wide
func _lean() -> float:
	return 0.0 if base else _tilt


func _middle() -> float:
	return screen.y / 2 - (room.x + room.y) / 2


func _table_pose() -> Pose:
	var p := Pose.new()
	var own := _first() if fixed else _own
	p.at = _whole.at + Vector3(own["dx"], 0, own["dz"])
	p.polar = clampf(own["polar"] - _lean(), HIGH, LOW)
	p.turn = base + clampf(own["turn"], -SIDE, SIDE)
	p.far = _whole.far * clampf(own["zoom"], NEAREST, FARTHEST)
	p.slide = _middle()
	return p


func _fight_pose() -> Pose:
	var p := Pose.new()
	p.at = focus
	p.polar = 1.02
	p.turn = base + 0.2
	p.far = 4.1 * maxf(1, 0.62 * screen.y / screen.x)
	p.slide = (screen.y - room.y) / 2
	return p


# ---- geometry

static func _basis_of(polar: float, turn: float) -> Basis:
	return Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, polar - PI / 2)


## Screen place of a point, -1 to 1, as seen without the slide
func _seen(p: Vector3, pose: Pose) -> Vector2:
	var b := _basis_of(pose.polar, pose.turn)
	var q := (p - pose.at) * b - Vector3(0, 0, pose.far)
	var t := tan(deg_to_rad(FOV / 2))
	return Vector2(q.x / (t * screen.x / screen.y), q.y / t) / -q.z


func _ray(pose: Pose, ndc: Vector2) -> Vector3:
	var t := tan(deg_to_rad(FOV / 2))
	return _basis_of(pose.polar, pose.turn) * Vector3(ndc.x * t * screen.x / screen.y, ndc.y * t, -1)


## The whole table between the clock above and the hand below: the measure for every other pose
func _measure() -> Pose:
	var p := Pose.new()
	p.polar = MEASURE
	p.turn = base
	var high := (room.y - room.x) / screen.y
	for n in 8:
		var lo := 3.0
		var hi := 40.0
		var box := Rect2()
		for i in 18:
			p.far = (lo + hi) / 2
			box = _box(p)
			if box.size.x < 1.97 and box.size.y < high * 2:
				hi = p.far
			else:
				lo = p.far
		box = _box(p)
		var eye := p.at + _basis_of(p.polar, base) * Vector3(0, 0, p.far)
		var way := _ray(p, box.get_center())
		p.at = eye - way * (eye.y / way.y)
		p.at.y = 0
	if base: # a wide table has room at its sides
		return p
	p.far *= _close
	while _close < 1 and _box(p).size.x > WIDEST: # nearer, but the castles at the sides stay in the picture
		p.far *= 1.01
	return p


func _box(p: Pose) -> Rect2:
	var box := Rect2(_seen(_rim[0], p), Vector2.ZERO)
	for r in _rim:
		box = box.expand(_seen(r, p))
	return box


## A short look from nearby, then back to where the eye was
func dash(at: Vector3, long: float = DASH) -> void:
	_dash_long = long
	_dash_at = at
	_dash = 0


## 1, or slower while the eye is near
func pace() -> float:
	return 1 - 0.62 * _near


## Whether it looks at a great skill from nearby just now
func dashing() -> bool:
	return _near > 0.05


func stop_dash() -> void:
	_dash = maxf(_dash, _dash_long * 0.72)


## Where a place of the world is seen, in points of the match, however it lies
func on_screen(p: Vector3) -> Vector2:
	var q := global_transform.affine_inverse() * p
	var t := tan(deg_to_rad(FOV / 2)) * maxf(0.01, -q.z) * 2 / screen.y
	return Vector2(screen.x / 2 + q.x / t, screen.y / 2 - q.y / t - now.slide)


## A place on the screen -> the table there, or Vector3.INF
func on_table(at: Vector2, height: float) -> Vector3:
	var ndc := Vector2(at.x / screen.x * 2 - 1, 1 - (at.y + now.slide) / screen.y * 2)
	var way := _ray(_seen_now, ndc)
	var eye := _seen_now.at + _basis_of(now.polar, now.turn) * Vector3(0, 0, _seen_now.far)
	return eye + way * ((height - eye.y) / way.y) if way.y < -0.01 else Vector3.INF


# ---- the hand

func drag(by: Vector2) -> void:
	if staged or fixed:
		return
	if fight:
		now.turn -= by.x * TAU / screen.y
		now.polar = clampf(now.polar - by.y * TAU / screen.y, HIGH, 1.42)
		return
	_glide = 1
	now.turn = clampf(now.turn - by.x * TAU / screen.y, base - SIDE, base + SIDE)
	now.polar = clampf(now.polar - by.y * TAU / screen.y, HIGH, LOW)


func zoom(by: float) -> void:
	if staged or fixed:
		return
	_glide = 1
	now.far = clampf(now.far * by, 1.6 if fight else _whole.far * NEAREST, _whole.far * FARTHEST)


## Two fingers push the table; only from nearer can it be moved aside
func slide_by(by: Vector2) -> void:
	if fight or staged or fixed:
		return
	var k := 2 * tan(deg_to_rad(FOV / 2)) * now.far / screen.y
	now.at += Basis(Vector3.UP, now.turn) * Vector3(-by.x * k, 0, -by.y * k / maxf(0.35, cos(now.polar)))


func let_go() -> void:
	if fight or staged or fixed:
		return
	_own = {"polar": now.polar + _lean(), "turn": now.turn - base, "zoom": now.far / _whole.far, "dx": now.at.x - _whole.at.x, "dz": now.at.z - _whole.at.z}
	_keep()
	rested.emit()


# ---- every picture

func run(dt: float) -> void:
	_rise = lerpf(_rise, above if fight else 0.0, 1 - exp(-2.2 * dt))
	if _glide < 1:
		if fight:
			_to.at = focus
		_glide = minf(1, _glide + dt / _time)
		var k := smoothstep(0, 1, _glide)
		now.at = _from.at.lerp(_to.at, k)
		now.polar = lerpf(_from.polar, _to.polar, k)
		now.turn = lerpf(_from.turn, _to.turn, k)
		now.far = lerpf(_from.far, _to.far, k)
		now.slide = lerpf(_from.slide, _to.slide, k)
	elif fight:
		now.at = focus
	elif not staged:
		var free := clampf((1 - now.far / _whole.far) / 0.4, 0, 1)
		now.at.x = clampf(now.at.x, _whole.at.x - 1.6 * free, _whole.at.x + 1.6 * free)
		now.at.z = clampf(now.at.z, _whole.at.z - 2.4 * free, _whole.at.z + 2.4 * free)
	RenderingServer.global_shader_parameter_set("near_fight", now.far + _rise * (BACK - 0.6) - 0.55 if fight and _glide == 1 else now.far - 0.22 if staged and now.polar > 1.2 else 0.0)
	_dash += dt
	_near = smoothstep(0, 0.17 * _dash_long, _dash) * (1 - smoothstep(_dash_long * 0.72, _dash_long, _dash))
	shake *= exp(-9 * dt)
	_apply()


func _apply() -> void:
	basis = _basis_of(now.polar, now.turn)
	_seen_now.polar = now.polar
	_seen_now.turn = now.turn
	_seen_now.at = (now.at + Vector3(0, _rise * 0.45, 0)).lerp(_dash_at, _near * 0.8)
	_seen_now.far = (now.far + _rise * BACK) * (1 - (0.3 if fight else 0.45) * _near)
	position = _seen_now.at + basis * Vector3(0, 0, _seen_now.far)
	if shake > 0.001:
		position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake
	var high := 2 * near * tan(deg_to_rad(FOV / 2))
	var offset := Vector2(0, -now.slide / screen.y * high)
	set_frustum(high, offset, near, far)
	if _turned:
		lens.follow(self, high, offset)
