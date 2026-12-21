extends RefCounted
## Palette-safe stand-ins for translucency: checkerboard "ghost" copies and
## darker-palette copies of sprites. Output pixels are opaque or clear only.

const Palette = preload("../palette.gd")


## Keeps every other opaque pixel (checkerboard); `phase` 0/1 picks which.
static func checker(tex: Texture2D, phase: int = 0) -> Texture2D:
	var img := tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if (x + y + phase) % 2 == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


## Every opaque pixel mapped to a darker palette colour.
static func dimmed(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, Palette.dimmed(Color(c.r, c.g, c.b)))
	return ImageTexture.create_from_image(img)
