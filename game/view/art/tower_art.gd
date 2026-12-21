extends RefCounted
## Placeholder tower sprites (master68 only, 1-px outline, no translucency).
## Side tower: 72x96 canvas over a 3x3-tile (72x72) footprint.
## Keep: 96x128 canvas over a 4x4-tile (96x96) footprint.
## The footprint is the bottom W x W of the canvas; the rest is the 3/4-view
## height of the walls. Base (ground line) = last row.

const P = preload("pixel_painter.gd")
const C = preload("../view_colors.gd")

const SIDE := {"w": 72, "h": 96}
const KEEP := {"w": 96, "h": 128}


static func size_of(kind: String) -> Vector2i:
	var s: Dictionary = KEEP if kind == "keep" else SIDE
	return Vector2i(s["w"], s["h"])


static func intact(kind: String, team: int) -> Texture2D:
	var img: Image
	if kind == "keep":
		img = _keep(team)
	else:
		img = _side(team)
	P.outline(img)
	return P.tex(img)


static func destroyed(kind: String, team: int) -> Texture2D:
	var sz := size_of(kind)
	var img := P.canvas(sz.x, sz.y)
	var w := sz.x
	var h := sz.y
	_plinth(img, 2, h - 12, w - 3, h - 1)
	# broken wall stumps: a few uneven blocks of masonry, tallest at the back
	var x := 6
	var i := 0
	while x < w - 8:
		var bw := 6 + (i * 5) % 7
		var top := h - 16 - (i * 11) % 13
		_bricks(img, x, top, mini(x + bw, w - 7), h - 12, x > w - 20)
		P.rect(img, x, top, mini(x + bw, w - 7), top, C.TOWER_STONE_LIGHT)
		x += bw + 1 + (i % 2)
		i += 1
	# scorched floor patches and fallen stones
	for j in 9:
		var sx := 4 + (j * 29) % (w - 10)
		var sy := h - 9 - (j * 3) % 6
		P.rect(img, sx, sy, sx + 3, sy + 2, C.TOWER_STONE_LIGHT if j % 3 else C.TOWER_STONE)
		P.rect(img, sx + 2, sy + 1, sx + 3, sy + 2, C.TOWER_STONE_DARK)
	# torn banner on the ground
	var bx := w / 2 - 7
	P.rect(img, bx, h - 7, bx + 13, h - 3, C.TEAM_DARK[team])
	P.rect(img, bx + 2, h - 6, bx + 8, h - 4, C.TEAM[team])
	P.outline(img)
	return P.tex(img)


# --- side tower ---------------------------------------------------------------

static func _side(team: int) -> Image:
	var img := P.canvas(SIDE["w"], SIDE["h"])
	_flag(img, 35, 0, team)
	_deck(img, 4, 12, 67, 37) # roof deck seen from above
	_bricks(img, 6, 38, 65, 85, false)
	_shade_right(img, 57, 38, 65, 85)
	_plinth(img, 2, 84, 69, 95)
	_merlons(img, 4, 32, 67, 39, 8)
	_banner(img, 28, 42, 15, 22, team)
	P.rect(img, 13, 48, 14, 55, C.DARK) # arrow slits
	P.rect(img, 57, 48, 58, 55, C.DARK)
	_door(img, 29, 70, 14, 16)
	return img


# --- keep ---------------------------------------------------------------------

static func _keep(team: int) -> Image:
	var img := P.canvas(KEEP["w"], KEEP["h"])
	_deck(img, 4, 30, 91, 55)
	# central donjon rising from the deck
	_flag(img, 47, 0, team)
	_deck(img, 30, 10, 65, 23)
	_bricks(img, 32, 24, 63, 44, false)
	_shade_right(img, 57, 24, 63, 44)
	_merlons(img, 30, 20, 65, 26, 6)
	_crown(img, 41, 30)
	_bricks(img, 6, 56, 89, 113, false)
	_shade_right(img, 80, 56, 89, 113)
	_plinth(img, 2, 112, 93, 127)
	_merlons(img, 4, 50, 91, 57, 8)
	_banner(img, 14, 60, 15, 26, team)
	_banner(img, 67, 60, 15, 26, team)
	_door(img, 39, 92, 18, 20)
	P.rect(img, 37, 90, 58, 91, C.GOLD) # gold lintel
	return img


# --- parts --------------------------------------------------------------------

## Roof deck: light rim with a dark inner floor.
static func _deck(img: Image, x0: int, y0: int, x1: int, y1: int) -> void:
	P.rect(img, x0, y0, x1, y1, C.TOWER_STONE_LIGHT)
	P.rect(img, x0 + 5, y0 + 4, x1 - 5, y1 - 5, C.ROOF_DARK)
	P.rect(img, x0 + 5, y0 + 4, x1 - 5, y0 + 5, C.TOWER_STONE_DEEP)
	P.rect(img, x1 - 4, y0, x1, y1, C.TOWER_STONE)


## Crenellations: blocks of `step` px with gaps, on a front ledge.
static func _merlons(img: Image, x0: int, y0: int, x1: int, y1: int, step: int) -> void:
	P.rect(img, x0, y1 - 2, x1, y1, C.TOWER_STONE_DARK)
	var x := x0
	while x <= x1:
		P.rect(img, x, y0, mini(x + step - 3, x1), y1 - 3, C.TOWER_STONE_LIGHT)
		P.rect(img, mini(x + step - 3, x1), y0, mini(x + step - 3, x1), y1 - 3, C.TOWER_STONE)
		x += step


## Stone wall with staggered 12x6 bricks.
static func _bricks(img: Image, x0: int, y0: int, x1: int, y1: int, dark: bool) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var row := y / 6
			var joint := y % 6 == 0 or (x + (row % 2) * 6) % 12 == 0
			var c: Color = C.TOWER_STONE_DARK if joint else (C.TOWER_STONE_DARK if dark else C.TOWER_STONE)
			if joint and dark:
				c = C.TOWER_STONE_DEEP
			P.px(img, x, y, c)


static func _shade_right(img: Image, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := img.get_pixel(x, y)
			if c == C.TOWER_STONE:
				P.px(img, x, y, C.TOWER_STONE_DARK)
			elif c == C.TOWER_STONE_DARK:
				P.px(img, x, y, C.TOWER_STONE_DEEP)


static func _plinth(img: Image, x0: int, y0: int, x1: int, y1: int) -> void:
	P.rect(img, x0, y0, x1, y1, C.TOWER_STONE_DARK)
	P.rect(img, x0, y0, x1, y0, C.TOWER_STONE)
	for x in range(x0 + 4, x1, 10):
		P.rect(img, x, y0 + 2, x, y1, C.TOWER_STONE_DEEP)


## Hanging team banner w x h with a v-cut and a light star.
static func _banner(img: Image, x0: int, y0: int, w: int, h: int, team: int) -> void:
	P.rect(img, x0 - 2, y0 - 1, x0 + w + 1, y0, C.WOOD)
	P.rect(img, x0, y0 + 1, x0 + w - 1, y0 + h, C.TEAM[team])
	P.rect(img, x0 + w - 3, y0 + 1, x0 + w - 1, y0 + h, C.TEAM_DARK[team])
	for i in 4:
		P.rect(img, x0 + 3 + i, y0 + h + 1 + i, x0 + w - 4 - i, y0 + h + 1 + i, C.TEAM[team])
	var cx := x0 + w / 2
	var cy := y0 + h / 2
	P.rect(img, cx - 2, cy - 1, cx + 1, cy + 1, C.TEAM_LIGHT)
	P.rect(img, cx - 1, cy - 3, cx, cy + 3, C.TEAM_LIGHT)


static func _door(img: Image, x0: int, y0: int, w: int, h: int) -> void:
	P.rect(img, x0, y0 + 3, x0 + w - 1, y0 + h - 1, C.DARK)
	P.rect(img, x0 + 2, y0 + 1, x0 + w - 3, y0 + 2, C.DARK)
	P.rect(img, x0 + 4, y0, x0 + w - 5, y0, C.DARK)
	P.rect(img, x0 + w / 2 - 1, y0 + 4, x0 + w / 2, y0 + h - 1, C.LEATHER)


## Pole on the roof with a small team pennant.
static func _flag(img: Image, x: int, y: int, team: int) -> void:
	P.rect(img, x, y, x, y + 16, C.WOOD)
	P.rect(img, x + 1, y + 1, x + 9, y + 6, C.TEAM[team])
	P.rect(img, x + 1, y + 5, x + 9, y + 6, C.TEAM_DARK[team])


static func _crown(img: Image, x: int, y: int) -> void:
	P.rect(img, x, y + 4, x + 13, y + 7, C.GOLD)
	for i in 3:
		P.rect(img, x + i * 6, y, x + i * 6 + 1, y + 3, C.GOLD)
	P.rect(img, x, y + 7, x + 13, y + 7, C.GOLD_DARK)
	P.rect(img, x + 6, y + 5, x + 7, y + 6, C.TEAM_LIGHT)
