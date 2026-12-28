class_name Sparks
extends RefCounted
## Dots, streaks, wedges and rings of light for the opening of a pack, drawn anew for every picture from the time alone.
## No film and no particles that must be remembered: any moment can be shown at once.

const GLOW := preload("res://art/goth/light.webp")
const HIGH := 956.0


## A number from 0 to 1 that is always the same for i and k
static func dice(i: float, k: float) -> float:
	var v := sin(i * 127.1 + k * 311.7 + 7.3) * 43758.5453
	return v - floorf(v)


## How much of the time d after a is over
static func part(t: float, a: float, d: float) -> float:
	return clampf((t - a) / d, 0, 1)


static func soft(x: float) -> float:
	return x * x * (3 - 2 * x)


static func out(x: float) -> float:
	return 1 - pow(1 - x, 3)


static func dot(c: CanvasItem, at: Vector2, r: float, color: Color, a: float) -> void:
	if a <= 0 or r <= 0:
		return
	a = minf(1, a)
	c.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2), false, Color(color, a))
	c.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * r * 0.4, Vector2.ONE * r * 0.8), false, Color(1, 1, 1, a * 0.8))


static func rays(c: CanvasItem, at: Vector2, n: int, far: float, colors: Array[Color], a: float, turn: float, wide: float) -> void:
	if a <= 0:
		return
	a = minf(1, a)
	for i in n:
		var way := turn + i * TAU / n
		var w := PI / n * wide * (0.6 + 0.6 * dice(i, 3))
		var l := far * (0.7 + 0.45 * dice(i, 5))
		var color := colors[i % colors.size()]
		var left := Vector2.from_angle(way - w) * l
		var right := Vector2.from_angle(way + w) * l
		var mid := Color(color, 0.38 * a)
		c.draw_primitive(PackedVector2Array([at, at + left * 0.35, at + right * 0.35]), PackedColorArray([Color(color, 0.85 * a), mid, mid]), PackedVector2Array())
		c.draw_primitive(PackedVector2Array([at + left * 0.35, at + left, at + right, at + right * 0.35]), PackedColorArray([mid, Color(color, 0), Color(color, 0), mid]), PackedVector2Array())


## Sparks that fly from a point at the moment t0. o: n, life, v (how fast), s (a number of its own), c (colours), and
## if wanted g (how fast they fall), w (how thick), up (they only fly upwards, in a cone so wide)
static func burst(c: CanvasItem, t: float, t0: float, at: Vector2, o: Dictionary) -> void:
	if t < t0 or t > t0 + o["life"] * 1.3:
		return
	var s: int = o["s"]
	var thick: float = o.get("w", 2.0)
	var u := t - t0
	for i: int in o["n"]:
		var k: float = u / (o["life"] * (0.55 + 0.75 * dice(i, s)))
		if k >= 1:
			continue
		var way := Vector2.from_angle(-PI / 2 + (dice(i, s + 1) - 0.5) * o["up"] if o.has("up") else dice(i, s + 1) * TAU) * float(o["v"]) * (0.25 + 0.95 * dice(i, s + 2))
		var a := _fly(at, way, o.get("g", 0.0), u)
		var b := _fly(at, way, o.get("g", 0.0), maxf(0, u - 0.05))
		var color: Color = o["c"][i % o["c"].size()]
		var strong := pow(1 - k, 0.7) * (0.65 + 0.35 * sin(t * 38 + i * 2.1))
		c.draw_line(b, a, Color(color, strong), thick * (1 - k * 0.6))
		dot(c, a, thick * 3.4 * (1 - k * 0.5), color, strong)


static func _fly(at: Vector2, way: Vector2, fall: float, u: float) -> Vector2:
	return at + way * (1 - exp(-3.2 * u)) / 3.2 + Vector2(0, fall * u * u / 2)


static func ring(c: CanvasItem, t: float, t0: float, at: Vector2, r: float, color: Color, d: float = 0.6, w: float = 16) -> void:
	var k := part(t, t0, d)
	if k > 0 and k < 1:
		c.draw_arc(at, r * out(k), 0, TAU, 64, Color(color, (1 - k) * 0.9), w * (1 - k) + 0.5)
		c.draw_arc(at, r * out(k), 0, TAU, 64, Color(color, (1 - k) * 0.22), w * 2.4 * (1 - k) + 0.5)


## A column of light from the floor to the vault
static func pillar(c: CanvasItem, x: float, w: float, color: Color, a: float) -> void:
	if a <= 0:
		return
	a = minf(1, a)
	var stops: Array[Array] = [[-1.0, 0.0, color], [-0.24, 0.55, color], [0.0, 0.9, Color.WHITE], [0.24, 0.55, color], [1.0, 0.0, color]]
	for i in 4:
		var l := x + w * float(stops[i][0])
		var r := x + w * float(stops[i + 1][0])
		var cl := Color(stops[i][2], stops[i][1] * a)
		var cr := Color(stops[i + 1][2], stops[i + 1][1] * a)
		c.draw_primitive(PackedVector2Array([Vector2(l, -300), Vector2(r, -300), Vector2(r, HIGH + 300), Vector2(l, HIGH + 300)]), PackedColorArray([cl, cr, cr, cl]), PackedVector2Array())


static func bolt(c: CanvasItem, seed_: float, from: Vector2, to: Vector2, color: Color, a: float) -> void:
	if a <= 0:
		return
	var p := PackedVector2Array([from])
	for i in range(1, 9):
		p.append(from.lerp(to, i / 9.0) + Vector2((dice(i, seed_) - 0.5) * 46, (dice(i, seed_ + 9) - 0.5) * 34))
	p.append(to)
	for q: Array in [[11.0, color, 0.28], [4.5, color, 0.8], [1.6, Color.WHITE, 1.0]]:
		c.draw_polyline(p, Color(q[1], q[2] * a), q[0])
