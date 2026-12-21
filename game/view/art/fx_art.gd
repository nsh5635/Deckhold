extends RefCounted
## Procedural textures for effects: dithered drop shadows and the hit spark.

const P = preload("pixel_painter.gd")
const C = preload("../view_colors.gd")

const SPARK_SIZE := 32


## Drop shadow: a solid dark palette colour on a checkerboard inside an
## ellipse (reads as half-dark at 3x, no translucent pixels).
static func shadow(w: int, h: int) -> Texture2D:
	var img := P.canvas(w, h)
	P.ellipse(img, 0, 0, w, h, C.SHADOW)
	for y in h:
		for x in w:
			if (x + y) % 2 == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return P.tex(img)


## Five hard-edged frames of a 32x32 impact star:
## flash, burst, spread, break-up, embers. Centre is between pixels 15|16.
static func spark_frames() -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	for f in 5:
		var img := P.canvas(SPARK_SIZE, SPARK_SIZE)
		match f:
			0:
				_diamond(img, 7, C.SPARK[1])
				_diamond(img, 5, C.SPARK[0])
			1:
				_rays(img, 0, 13, 1, 9, [C.SPARK[0], C.SPARK[1], C.SPARK[2]])
				_diag(img, 0, 9, 2, [C.SPARK[1], C.SPARK[2]])
				_diamond(img, 4, C.SPARK[0])
			2:
				_rays(img, 4, 15, 0, 9, [C.SPARK[1], C.SPARK[2], C.SPARK[3]])
				_diag(img, 4, 11, 1, [C.SPARK[2], C.SPARK[3]])
			3:
				_rays(img, 10, 15, 0, 0, [C.SPARK[2], C.SPARK[3]])
				_diag(img, 8, 11, 1, [C.SPARK[3]])
			_:
				_rays(img, 13, 15, 0, 0, [C.SPARK[3]])
		frames.append(P.tex(img))
	return frames


## Filled diamond of `r` around the 2x2 centre.
static func _diamond(img: Image, r: int, c: Color) -> void:
	for dy in r:
		for dx in r - dy:
			for q in [Vector2i(16 + dx, 16 + dy), Vector2i(15 - dx, 16 + dy),
					Vector2i(16 + dx, 15 - dy), Vector2i(15 - dx, 15 - dy)]:
				P.px(img, q.x, q.y, c)


## Four orthogonal rays from distance a to b (exclusive). Half-width `hw`
## (0 = 2 px, 1 = 4 px) up to distance `thick_until`, 2 px after.
## Colours run along the ray from first to last.
static func _rays(img: Image, a: int, b: int, hw: int, thick_until: int, cols: Array) -> void:
	for i in range(a, b):
		var c: Color = cols[mini(cols.size() - 1, (i - a) * cols.size() / maxi(1, b - a))]
		var w := hw if i < thick_until else 0
		for t in range(-w, 2 + w):
			P.px(img, 16 + i, 15 + t, c)
			P.px(img, 15 - i, 15 + t, c)
			P.px(img, 15 + t, 16 + i, c)
			P.px(img, 15 + t, 15 - i, c)


## Four diagonal rays, `thick` 1 or 2 px.
static func _diag(img: Image, a: int, b: int, thick: int, cols: Array) -> void:
	for i in range(a, b):
		var c: Color = cols[mini(cols.size() - 1, (i - a) * cols.size() / maxi(1, b - a))]
		for t in thick:
			P.px(img, 16 + i + t, 16 + i, c)
			P.px(img, 15 - i - t, 16 + i, c)
			P.px(img, 16 + i + t, 15 - i, c)
			P.px(img, 15 - i - t, 15 - i, c)
