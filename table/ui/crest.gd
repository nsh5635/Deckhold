class_name Crest
extends Control
## The sign of a people: a shield, a leaf, a fang or a crescent on a round plate.

var _tribe: String


func _init(tribe: String, wide: float) -> void:
	_tribe = tribe
	size = Vector2(wide, wide)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	paint(self, _tribe, size / 2, size.x / 2)


static func paint(c: CanvasItem, tribe: String, at: Vector2, r: float) -> void:
	var dark: Color = Shapes.TRIBE_DARK[tribe]
	var light: Color = Shapes.TRIBE_LIGHT[tribe].lightened(0.35)
	c.draw_circle(at, r, Color("e8c469"), true, -1, true)
	c.draw_circle(at, r * 0.88, dark, true, -1, true)
	var k := r * 0.62
	match tribe:
		"human":
			var shield: Array[Vector2] = [Vector2(-0.8, -0.85), Vector2(0, -1.02), Vector2(0.8, -0.85), Vector2(0.78, 0.05), Vector2(0.45, 0.62), Vector2(0, 1.02), Vector2(-0.45, 0.62), Vector2(-0.78, 0.05)]
			_shape(c, shield, at, k, light)
			c.draw_line(at + Vector2(0, -0.62) * k, at + Vector2(0, 0.6) * k, dark, k * 0.24, true)
			c.draw_line(at + Vector2(-0.48, -0.2) * k, at + Vector2(0.48, -0.2) * k, dark, k * 0.24, true)
		"elf":
			var leaf: Array[Vector2] = []
			for i in 17: # from the foot up one side and down the other
				var t := i / 8.0
				var up := t if t <= 1 else 2 - t
				leaf.append(Vector2((1 if t <= 1 else -1) * 0.62 * sin(PI * pow(up, 0.8)), 0.8 - 1.85 * up).rotated(0.55))
			_shape(c, leaf, at, k, light)
			c.draw_line(at + Vector2(0, 1.05).rotated(0.55) * k, at + Vector2(0, -0.55).rotated(0.55) * k, dark, k * 0.13, true)
		"goblin":
			for s: float in [-1, 1]:
				var fang: Array[Vector2] = [Vector2(s * 0.12, -0.72), Vector2(s * 0.85, -0.72), Vector2(s * 0.80, -0.1), Vector2(s * 0.42, 0.95), Vector2(s * 0.2, 0.1)]
				_shape(c, fang, at, k, light)
		"dark":
			var moon: Array[Vector2] = []
			for i in 15:
				moon.append(Vector2.from_angle(lerpf(-2.2, 2.2, i / 14.0) + PI))
			for i in 15:
				moon.append(Vector2(0.38, 0) + Vector2.from_angle(lerpf(2.2, -2.2, i / 14.0) + PI) * Vector2(0.72, 0.8))
			_shape(c, moon, at + Vector2(-0.05, 0) * k, k, light)


static func _shape(c: CanvasItem, points: Array[Vector2], at: Vector2, k: float, color: Color) -> void:
	var out := PackedVector2Array()
	for p in points:
		out.append(at + p * k)
	c.draw_colored_polygon(out, color)
	out.append(out[0])
	c.draw_polyline(out, color, maxf(0.7, k * 0.05), true)
