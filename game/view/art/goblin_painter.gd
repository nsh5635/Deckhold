extends RefCounted
## Placeholder goblin warrior: big green head with pointed ears, hunched
## ragged team tunic, spiked club. Wider and lower than the swordsman.
## weapon: -1 rest, 0..5 attack frames (2 = contact).

const P = preload("pixel_painter.gd")
const C = preload("../view_colors.gd")


static func paint(img: Image, main: Color, dark: Color, dy: int, lift: int, weapon: int) -> void:
	_legs(img, lift)
	_torso(img, main, dark, dy)
	_head(img, dy)
	_arms(img, dy, weapon)
	_club(img, dy, weapon)


static func _legs(img: Image, lift: int) -> void:
	var la := -1 if lift == 1 else 0
	var lb := -1 if lift == 2 else 0
	P.rect(img, 19, 37, 21, 41 + la, C.GOBLIN)
	P.rect(img, 17, 42 + la, 21, 44 + la, C.LEATHER)
	P.rect(img, 26, 37, 28, 41 + lb, C.GOBLIN)
	P.rect(img, 26, 42 + lb, 30, 44 + lb, C.LEATHER)


static func _torso(img: Image, main: Color, dark: Color, dy: int) -> void:
	P.rect(img, 16, 27 + dy, 31, 35 + dy, main)
	P.rect(img, 29, 27 + dy, 31, 35 + dy, dark)
	for x in range(16, 32, 2): # ragged hem
		P.px(img, x, 36 + dy, main if x < 29 else dark)
	P.rect(img, 16, 33 + dy, 31, 33 + dy, C.LEATHER) # rope belt


static func _head(img: Image, dy: int) -> void:
	P.rect(img, 21, 13 + dy, 26, 13 + dy, C.LEATHER) # cap
	P.rect(img, 19, 14 + dy, 28, 15 + dy, C.LEATHER)
	P.rect(img, 17, 16 + dy, 30, 26 + dy, C.GOBLIN)
	P.rect(img, 17, 26 + dy, 30, 26 + dy, C.GOBLIN_DARK)
	P.rect(img, 29, 16 + dy, 30, 26 + dy, C.GOBLIN_DARK)
	for r in 4: # ears
		P.rect(img, 12 + r, 17 + r + dy, 16, 17 + r + dy, C.GOBLIN)
		P.rect(img, 31, 17 + r + dy, 35 - r, 17 + r + dy, C.GOBLIN_DARK)
	P.rect(img, 19, 19 + dy, 22, 19 + dy, C.GOBLIN_DARK) # brows
	P.rect(img, 25, 19 + dy, 28, 19 + dy, C.GOBLIN_DARK)
	P.rect(img, 20, 20 + dy, 21, 21 + dy, C.EYE)
	P.rect(img, 26, 20 + dy, 27, 21 + dy, C.EYE)
	P.rect(img, 21, 21 + dy, 21, 21 + dy, C.DARK)
	P.rect(img, 26, 21 + dy, 26, 21 + dy, C.DARK)
	P.rect(img, 21, 23 + dy, 26, 24 + dy, C.DARK) # mouth
	P.px(img, 22, 23 + dy, C.WHITE)
	P.px(img, 25, 23 + dy, C.WHITE)


static func _arms(img: Image, dy: int, weapon: int) -> void:
	P.rect(img, 13, 28 + dy, 15, 35 + dy, C.GOBLIN) # free arm hangs low
	match weapon:
		1:
			P.rect(img, 30, 20 + dy, 32, 28 + dy, C.GOBLIN)
		2, 3:
			P.rect(img, 31, 28 + dy, 35, 31 + dy, C.GOBLIN)
		_:
			P.rect(img, 31, 28 + dy, 33, 33 + dy, C.GOBLIN)


static func _club(img: Image, dy: int, weapon: int) -> void:
	match weapon:
		1: # raised overhead
			P.line(img, Vector2i(31, 21 + dy), Vector2i(27, 10 + dy), C.LEATHER, 2)
			_head_of_club(img, 22, 3 + dy)
		2: # smash, dust kicked up
			P.line(img, Vector2i(35, 31 + dy), Vector2i(40, 36 + dy), C.LEATHER, 2)
			_head_of_club(img, 39, 35 + dy)
			for x in [36, 38, 46, 47]:
				P.px(img, x, 44 - (x % 3), C.DUST)
		3: # resting on the ground
			P.line(img, Vector2i(35, 31 + dy), Vector2i(38, 37 + dy), C.LEATHER, 2)
			_head_of_club(img, 37, 37 + dy)
		4: # lifting back
			P.line(img, Vector2i(33, 30 + dy), Vector2i(37, 24 + dy), C.LEATHER, 2)
			_head_of_club(img, 35, 17 + dy)
		_:
			P.line(img, Vector2i(33, 33 + dy), Vector2i(36, 22 + dy), C.LEATHER, 2)
			_head_of_club(img, 34, 15 + dy)


static func _head_of_club(img: Image, x: int, y: int) -> void:
	P.rect(img, x, y, x + 5, y + 6, C.WOOD)
	P.rect(img, x + 4, y, x + 5, y + 6, C.LEATHER)
	for s in [Vector2i(-1, 1), Vector2i(6, 2), Vector2i(2, -1), Vector2i(6, 5), Vector2i(-1, 4)]:
		P.px(img, x + s.x, y + s.y, C.STEEL)
