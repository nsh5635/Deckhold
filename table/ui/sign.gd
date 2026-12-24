class_name Sign
extends RefCounted
## Small drawn signs that say what a card does, for the help under the mana. Each fits a circle of radius 10.

const INK := Color("fff6df")


## Draws the sign `what` round the middle `c`, k times as large
static func paint(on: CanvasItem, what: String, c: Vector2, k: float = 1.0, ink: Color = INK) -> void:
	var at := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	var line := func(points: Array, w: float) -> void:
		var p := PackedVector2Array()
		for q: Vector2 in points:
			p.append(c + q * k)
		on.draw_polyline(p, ink, w * k, true)
	var fill := func(points: Array, color: Color) -> void:
		var p := PackedVector2Array()
		for q: Vector2 in points:
			p.append(c + q * k)
		on.draw_colored_polygon(p, color)
	match what:
		"sword":
			fill.call([Vector2(8.5, -8.5), Vector2(7, -3), Vector2(-2, 5), Vector2(-5, 2), Vector2(3, -7)], ink)
			line.call([Vector2(-7.5, 0.5), Vector2(-0.5, 7.5)], 2.4)
			line.call([Vector2(-4, 4), Vector2(-8, 8)], 2.8)
		"bow":
			on.draw_arc(at.call(-3, 0), 8.5 * k, -PI / 2, PI / 2, 16, ink, 2.4 * k, true)
			line.call([Vector2(-3, -8.5), Vector2(-3, 8.5)], 1.2)
			line.call([Vector2(-9, 0), Vector2(9, 0)], 1.8)
			fill.call([Vector2(10, 0), Vector2(5.5, -3.2), Vector2(5.5, 3.2)], ink)
		"magic", "star":
			var p := PackedVector2Array()
			for i in 8:
				p.append(c + Vector2.from_angle(i * PI / 4 - PI / 2) * (9.5 if i % 2 == 0 else 3.2) * k)
			on.draw_colored_polygon(p, ink)
		"shield":
			fill.call([Vector2(0, -9), Vector2(7.5, -6), Vector2(7, 2), Vector2(0, 9.5), Vector2(-7, 2), Vector2(-7.5, -6)], ink)
			line.call([Vector2(0, -6), Vector2(0, 6)], 0.8)
		"heart", "plus":
			var p := PackedVector2Array()
			for i in 33:
				var a := TAU * i / 32
				p.append(c + Vector2(16 * pow(sin(a), 3), -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))) * 0.56 * k)
			on.draw_colored_polygon(p, ink)
			if what == "plus":
				var red := Color("c8344a")
				on.draw_line(at.call(-4, 0), at.call(4, 0), red, 2.6 * k)
				on.draw_line(at.call(0, -4), at.call(0, 4), red, 2.6 * k)
		"drop":
			fill.call([Vector2(0, -9.5), Vector2(3.5, -3.5), Vector2(6, 2), Vector2(4.6, 6.6), Vector2(0, 9), Vector2(-4.6, 6.6), Vector2(-6, 2), Vector2(-3.5, -3.5)], ink)
		"fast", "slow":
			for x: float in [-6, 0, 6]:
				var s := 1.0 if what == "fast" else -1.0
				line.call([Vector2(x - 2.5 * s, -6), Vector2(x + 2.5 * s, 0), Vector2(x - 2.5 * s, 6)], 2.6)
		"push":
			line.call([Vector2(-9, -7), Vector2(-9, 7)], 2.4)
			line.call([Vector2(-5, 0), Vector2(5, 0)], 2.8)
			fill.call([Vector2(9.5, 0), Vector2(3.5, -5.5), Vector2(3.5, 5.5)], ink)
		"hook":
			line.call([Vector2(8, -8), Vector2(1, -1)], 2.4)
			on.draw_arc(at.call(-2.5, 2.5), 5 * k, -0.8, PI * 1.05, 14, ink, 2.6 * k, true)
			fill.call([Vector2(-10.5, 4), Vector2(-4.5, 4), Vector2(-7.5, -2)], ink)
		"burst", "sun":
			var p := PackedVector2Array()
			for i in 20:
				p.append(c + Vector2.from_angle(i * TAU / 20) * (10 if i % 2 == 0 else 5.5) * k)
			on.draw_colored_polygon(p, ink)
		"fire":
			fill.call([Vector2(1, -10), Vector2(4, -4), Vector2(6, -5), Vector2(7, 3), Vector2(4, 8.5), Vector2(-4, 8.5), Vector2(-7, 3), Vector2(-5.5, -2), Vector2(-2.5, 0)], ink)
			fill.call([Vector2(0.5, 0), Vector2(3, 5), Vector2(1.5, 8.5), Vector2(-2, 8.5), Vector2(-3, 5)], Color("e8662a"))
		"skull":
			on.draw_circle(at.call(0, -2), 7.5 * k, ink, true, -1, true)
			fill.call([Vector2(-4.5, 3), Vector2(4.5, 3), Vector2(4, 9), Vector2(-4, 9)], ink)
			for x: float in [-3, 3]:
				on.draw_circle(at.call(x, -1.5), 2.2 * k, Color("2b1a30"), true, -1, true)
		"two":
			for x: float in [-4.5, 4.5]:
				on.draw_circle(at.call(x, -4), 3.4 * k, ink, true, -1, true)
				fill.call([Vector2(x - 4, 8), Vector2(x - 3, 1), Vector2(x + 3, 1), Vector2(x + 4, 8)], ink)
		"one":
			on.draw_circle(at.call(0, -5), 4 * k, ink, true, -1, true)
			fill.call([Vector2(-5.5, 9), Vector2(-4, 0.5), Vector2(4, 0.5), Vector2(5.5, 9)], ink)
		"snare":
			for r: float in [8.5, 4.5]:
				on.draw_arc(c, r * k, 0, TAU, 24, ink, 1.8 * k, true)
			for a: float in [0.4, 2.5, 4.6]:
				on.draw_line(c + Vector2.from_angle(a) * 4 * k, c + Vector2.from_angle(a) * 10.5 * k, ink, 2 * k, true)
		"up":
			fill.call([Vector2(0, -9.5), Vector2(8, -1), Vector2(3.4, -1), Vector2(3.4, 9), Vector2(-3.4, 9), Vector2(-3.4, -1), Vector2(-8, -1)], ink)
		"through":
			line.call([Vector2(-9.5, 0), Vector2(6, 0)], 2.2)
			fill.call([Vector2(10.5, 0), Vector2(5, -4), Vector2(5, 4)], ink)
			line.call([Vector2(-2, -7), Vector2(-2, 7)], 2.4)
		"clock":
			on.draw_arc(c, 8.4 * k, 0, TAU, 28, ink, 2.2 * k, true)
			line.call([Vector2(0, -5), Vector2(0, 0), Vector2(3.6, 2)], 2)
		"mana":
			fill.call([Vector2(0, -10), Vector2(6.5, -2), Vector2(0, 10), Vector2(-6.5, -2)], Color("7fd8ff"))
			fill.call([Vector2(0, -10), Vector2(0, 10), Vector2(-6.5, -2)], ink)
		"hide":
			fill.call([Vector2(-9, 0), Vector2(-4, -4.6), Vector2(0, -5.6), Vector2(4, -4.6), Vector2(9, 0), Vector2(4, 4.6), Vector2(0, 5.6), Vector2(-4, 4.6)], ink)
			on.draw_circle(c, 3 * k, Color("2b1a30"), true, -1, true)
			on.draw_line(at.call(-8, 8), at.call(8, -8), Color("ff8a6a"), 2.4 * k, true)
		"bolt":
			fill.call([Vector2(3, -10), Vector2(-6, 1.5), Vector2(-0.5, 1.5), Vector2(-3, 10), Vector2(6, -2.5), Vector2(0.5, -2.5)], ink)
		"land":
			fill.call([Vector2(0, -7), Vector2(10, 0), Vector2(0, 7), Vector2(-10, 0)], ink)
			line.call([Vector2(-10, 3.5), Vector2(0, 10.5), Vector2(10, 3.5)], 1.8)
		"flag":
			line.call([Vector2(-5.5, -9), Vector2(-5.5, 9.5)], 2.2)
			fill.call([Vector2(-4.5, -9), Vector2(8.5, -5.5), Vector2(-4.5, -0.5)], ink)
		"yes":
			line.call([Vector2(-7, 0), Vector2(-2, 6), Vector2(8, -6)], 3.4)
		"no":
			line.call([Vector2(-6, -6), Vector2(6, 6)], 3.4)
			line.call([Vector2(6, -6), Vector2(-6, 6)], 3.4)
		"hand": # a pointing hand
			fill.call([Vector2(-2.5, -10), Vector2(0.8, -10), Vector2(1.4, -1.5), Vector2(6.5, 0), Vector2(8.5, 3), Vector2(6.5, 10), Vector2(-3, 10), Vector2(-8, 3), Vector2(-6, 1), Vector2(-2.5, 3)], ink)
