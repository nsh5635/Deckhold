extends RefCounted
## Tiny hard-edged raster helpers for procedural placeholder art.
## All coordinates are integer pixels, rects are inclusive.

const ViewColors = preload("../view_colors.gd")


static func canvas(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		for x in range(mini(x0, x1), maxi(x0, x1) + 1):
			px(img, x, y, c)


## Bresenham line, `thick` 1 or 2 (second pass one pixel to the right).
static func line(img: Image, a: Vector2i, b: Vector2i, c: Color, thick: int = 1) -> void:
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var p := a
	while true:
		px(img, p.x, p.y, c)
		if thick > 1:
			px(img, p.x + 1, p.y, c)
		if p == b:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy


## Filled pixel ellipse inside a w x h box at (x0, y0).
static func ellipse(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	var rx := w / 2.0
	var ry := h / 2.0
	for y in h:
		for x in w:
			var nx := (x + 0.5 - rx) / rx
			var ny := (y + 0.5 - ry) / ry
			if nx * nx + ny * ny <= 1.0:
				px(img, x0 + x, y0 + y, c)


## 1-px outline (4-neighbour) around every opaque pixel.
static func outline(img: Image, c: Color = ViewColors.OUTLINE) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate() as Image
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, c)
					break


static func tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)
