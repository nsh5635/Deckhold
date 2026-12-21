extends RefCounted
## Placeholder 72x96 tower (intact + destroyed) per team. Base on row 95.

const P = preload("pixel_painter.gd")
const C = preload("../view_colors.gd")

const W := 72
const H := 96


static func intact(team: int) -> Texture2D:
	var img := P.canvas(W, H)
	var main: Color = C.TEAM[team]
	var dark: Color = C.TEAM_DARK[team]
	_wall(img, 10, 30, 61, 93)
	# battlement ledge + merlons
	P.rect(img, 6, 22, 65, 29, C.TOWER_STONE_LIGHT)
	P.rect(img, 58, 22, 65, 29, C.TOWER_STONE)
	for mx in [6, 21, 36, 51]:
		P.rect(img, mx, 12, mx + 14 - 5, 21, C.TOWER_STONE_LIGHT)
		P.rect(img, mx + 7, 12, mx + 9, 21, C.TOWER_STONE)
	P.rect(img, 6, 29, 65, 29, C.TOWER_STONE_DARK)
	# banner with a v-cut and a star
	P.rect(img, 29, 33, 42, 54, main)
	P.rect(img, 40, 33, 42, 54, dark)
	for i in 4:
		P.rect(img, 33 + i, 55 + i, 38 - i, 55 + i, main)
	P.rect(img, 34, 40, 37, 43, C.EYE)
	P.rect(img, 35, 38, 36, 45, C.EYE)
	P.rect(img, 27, 32, 44, 32, C.LEATHER)
	# arrow slits
	P.rect(img, 17, 40, 18, 47, C.DARK)
	P.rect(img, 53, 40, 54, 47, C.DARK)
	# door with arch
	P.rect(img, 28, 72, 43, 93, C.DARK)
	P.rect(img, 30, 70, 41, 71, C.DARK)
	P.rect(img, 33, 69, 38, 69, C.DARK)
	P.rect(img, 35, 74, 36, 93, C.LEATHER)
	P.outline(img)
	return P.tex(img)


static func destroyed(team: int) -> Texture2D:
	var img := P.canvas(W, H)
	# broken stump with a jagged top
	for x in range(12, 60):
		var top := 66 + ((x * 7) % 11) + (4 if x % 9 < 3 else 0)
		_wall(img, x, top, x, 93)
	# loose stones
	for s in [Vector2i(6, 88), Vector2i(62, 86), Vector2i(2, 91), Vector2i(66, 91), Vector2i(20, 62)]:
		P.rect(img, s.x, s.y, s.x + 3, s.y + 3, C.TOWER_STONE_LIGHT)
		P.rect(img, s.x + 2, s.y + 2, s.x + 3, s.y + 3, C.TOWER_STONE_DARK)
	# torn banner on the ground
	P.rect(img, 30, 88, 41, 92, C.TEAM_DARK[team])
	P.rect(img, 32, 89, 37, 91, C.TEAM[team])
	P.outline(img)
	return P.tex(img)


## Stone wall with staggered brick joints and a shaded right side.
static func _wall(img: Image, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := C.TOWER_STONE
			if x > 52:
				c = C.TOWER_STONE_DARK if (y % 8 == 0) else Color("7c7986")
			var row := y / 8
			if y % 8 == 0 or (x + (row % 2) * 6) % 12 == 0:
				c = C.TOWER_STONE_DARK
			P.px(img, x, y, c)
