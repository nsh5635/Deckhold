class_name RoseWindow
extends Control
## The great rose of stained glass that opens behind a legend: three wreaths of petals of old hand-made glass in lead
## and gold. Each wreath is drawn once and then only turned and grown, so it costs almost nothing.

const PETALS: Array[int] = [8, 12, 16]
const FROM: Array[float] = [34.0, 112.0, 196.0]
const TO: Array[float] = [118.0, 204.0, 292.0]
const TINTS: Array[Color] = [Color("5c93ea"), Color("3fd06a"), Color("ff4f36"), Color("a35cff")]
const AMBER := Color("ffb52e")
const LEAD := Color("120d06")
const GILT := Color("f3cd74")
const GLASS := preload("res://art/goth/petal.webp")
var _wreaths: Array[Control] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for ring in [2, 1, 0]:
		var c := Control.new()
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c.draw.connect(_paint.bind(c, ring))
		_wreaths.append(c)
		add_child(c)


## grown: 0 to 1; turn: how far it has gone round
func run(grown: float, turn: float, a: float) -> void:
	visible = grown > 0 and a > 0
	if not visible:
		return
	modulate.a = a
	for i in 3:
		var ring := 2 - i
		var x := Sparks.part(grown, ring * 0.18, 0.6)
		_wreaths[i].scale = Vector2.ONE * maxf(0.001, 1 + 2.7 * pow(x - 1, 3) + 1.7 * pow(x - 1, 2)) # a little too far, and back
		_wreaths[i].rotation = turn * (-1 if ring % 2 else 1) + ring * 0.2
		_wreaths[i].modulate = Color.WHITE * (1.0 + 0.16 * sin(turn * 9 + ring * 2)) # the sun behind it is never still


func _paint(c: Control, ring: int) -> void:
	var n := PETALS[ring]
	var half := PI / n * (FROM[ring] + TO[ring]) / 2 * 1.2
	_ground(c, ring)
	for i in n:
		c.draw_set_transform(Vector2.ZERO, (i + 1) * TAU / n)
		_petal(c, FROM[ring], TO[ring], half, [TINTS[i % 4], AMBER, TINTS[(i + 2) % 4]][(ring + i % 2) % 3], i * 0.37 + ring * 0.21)
	c.draw_set_transform(Vector2.ZERO)


## The deep glass between the petals, in lead, with a gilt rim
func _ground(c: Control, ring: int) -> void:
	var n := PETALS[ring]
	var r0 := FROM[ring] - 6
	var r1 := TO[ring] - 8
	for i in n:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		var deep := TINTS[(i + ring) % 4].darkened(0.42)
		for k in 10:
			var out := k < 5
			var u := (k if out else 9 - k) / 4.0
			var a := (i + 0.5 + u) * TAU / n - PI / 2
			points.append(Vector2.from_angle(a) * (r1 if out else r0))
			uvs.append(Vector2(0.1 + u * 0.8, 0.05 if out else 0.95))
			colors.append(Color(deep if out else deep.lightened(0.25), 0.9))
		c.draw_polygon(points, colors, uvs, GLASS)
		var way := Vector2.from_angle((i + 0.5) * TAU / n - PI / 2)
		c.draw_line(way * r0, way * r1, LEAD, 4, true)
		c.draw_line(way * r0, way * r1, Color(GILT, 0.6), 1.4, true)
	for r in [r0, r1]:
		c.draw_arc(Vector2.ZERO, r, 0, TAU, 96, LEAD, 7, true)
		c.draw_arc(Vector2.ZERO, r, 0, TAU, 96, GILT, 2.4, true)


## One petal of two panes with a lead line between them
func _petal(c: Control, r0: float, r1: float, half: float, tint: Color, seed_: float) -> void:
	var side := PackedVector2Array() # its right edge from the foot to the tip
	var mid := (r0 + r1) / 2
	for k in 13:
		var u := k / 12.0
		side.append(Vector2(0, -r0).bezier_interpolate(Vector2(half * 1.1, -mid + 8), Vector2(half, -r1 + 14), Vector2(0, -r1), u))
	for pane in 2:
		var some := side.slice(0, 6) if pane == 0 else side.slice(5)
		var points := some.duplicate()
		for k in range(some.size() - 1, -1, -1):
			if absf(some[k].x) > 0.01:
				points.append(Vector2(-some[k].x, some[k].y))
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var own := tint.lerp(Color.WHITE, 0.42) if pane == 0 else tint
		for p in points:
			var u := (-p.y - r0) / (r1 - r0)
			var color := own.lerp(Color("fff7dc"), 0.5 * (1 - u)) if pane == 0 else own.lerp(own.darkened(0.42), u * u)
			colors.append(Color(color * (1.32 - 0.34 * (p.x / half * 0.5 + 0.5)), 0.95)) # the light falls in from the left
			uvs.append(Vector2(p.x / half * 0.42 + 0.5, fposmod(seed_, 0.4) + u * 0.6))
		c.draw_polygon(points, colors, uvs, GLASS)
	# the edge of the glass is ground: a bright line on one side, a dark one on the other
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for k in range(2, 11):
		left.append(Vector2(-side[k].x * 0.74, side[k].y))
		right.append(Vector2(side[k].x * 0.74, side[k].y))
	c.draw_polyline(left, Color(1, 1, 1, 0.5), maxf(1.4, half * 0.07), true)
	c.draw_polyline(right, Color(0, 0, 0, 0.22), maxf(1.2, half * 0.06), true)
	var rim := side.duplicate()
	for k in range(side.size() - 2, -1, -1):
		rim.append(Vector2(-side[k].x, side[k].y))
	var bar := PackedVector2Array([Vector2(-side[5].x, side[5].y), side[5]])
	for q: Array in [[5.0, LEAD], [1.8, GILT]]:
		c.draw_polyline(rim, q[1], q[0], true)
		c.draw_polyline(bar, q[1], q[0] * 0.8, true)
	c.draw_circle(Vector2(0, -r1), 4.4, LEAD, true, -1, true)
	c.draw_circle(Vector2(0, -r1), 2.8, GILT, true, -1, true)
