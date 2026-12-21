extends RefCounted
## Placeholder swordsman: full helm with team plume, team tunic and shield,
## sword in the right hand. Feet on row 44 of a 48x48 canvas, ~32 px tall.
## weapon: -1 rest, 0..5 attack frames (2 = contact).

const P = preload("pixel_painter.gd")
const C = preload("../view_colors.gd")


static func paint(img: Image, main: Color, dark: Color, dy: int, lift: int, weapon: int) -> void:
	_legs(img, lift)
	_torso(img, main, dark, dy)
	_head(img, main, dy)
	_shield(img, main, dark, dy)
	_sword(img, dark, dy, weapon)


static func _legs(img: Image, lift: int) -> void:
	var la := -1 if lift == 1 else 0
	var lb := -1 if lift == 2 else 0
	P.rect(img, 20, 34, 22, 41 + la, C.PANTS)
	P.rect(img, 19, 42 + la, 22, 44 + la, C.BOOT)
	P.rect(img, 25, 34, 27, 41 + lb, C.PANTS)
	P.rect(img, 25, 42 + lb, 28, 44 + lb, C.BOOT)


static func _torso(img: Image, main: Color, dark: Color, dy: int) -> void:
	P.rect(img, 18, 22 + dy, 29, 33 + dy, main)
	P.rect(img, 28, 22 + dy, 29, 33 + dy, dark)
	P.rect(img, 21, 22 + dy, 26, 22 + dy, dark) # collar
	P.rect(img, 18, 31 + dy, 29, 31 + dy, C.LEATHER) # belt
	P.rect(img, 23, 31 + dy, 24, 31 + dy, C.GOLD)


static func _head(img: Image, main: Color, dy: int) -> void:
	P.rect(img, 23, 11 + dy, 24, 12 + dy, main) # plume (kept within the 36 px height rule)
	P.rect(img, 21, 13 + dy, 26, 13 + dy, C.STEEL)
	P.rect(img, 20, 14 + dy, 27, 21 + dy, C.STEEL)
	P.rect(img, 26, 14 + dy, 27, 21 + dy, C.STEEL_DARK)
	P.rect(img, 21, 17 + dy, 26, 17 + dy, C.DARK) # visor slit
	P.rect(img, 22, 20 + dy, 25, 21 + dy, C.SKIN) # chin


static func _shield(img: Image, main: Color, dark: Color, dy: int) -> void:
	P.rect(img, 12, 23 + dy, 18, 33 + dy, dark)
	P.rect(img, 13, 24 + dy, 17, 32 + dy, main)
	P.rect(img, 15, 24 + dy, 15, 32 + dy, C.WHITE)
	P.rect(img, 13, 27 + dy, 17, 27 + dy, C.WHITE)


static func _sword(img: Image, dark: Color, dy: int, weapon: int) -> void:
	var hand := Vector2i(31, 30 + dy)
	match weapon:
		1: # wind-up: blade cocked back over the shoulder
			P.rect(img, 30, 22 + dy, 31, 28 + dy, dark)
			_blade(img, Vector2i(33, 26 + dy), Vector2i(41, 12 + dy))
			hand = Vector2i(31, 28 + dy)
		2: # contact: arm thrown out, blade level, white smear
			P.rect(img, 30, 23 + dy, 33, 27 + dy, dark)
			P.line(img, Vector2i(38, 17 + dy), Vector2i(46, 28 + dy), C.WHITE)
			P.line(img, Vector2i(37, 18 + dy), Vector2i(45, 29 + dy), C.BLADE_DARK)
			_blade(img, Vector2i(35, 28 + dy), Vector2i(47, 31 + dy))
			hand = Vector2i(33, 28 + dy)
		3: # follow-through low
			P.rect(img, 30, 23 + dy, 31, 30 + dy, dark)
			_blade(img, Vector2i(33, 33 + dy), Vector2i(42, 42 + dy))
		4: # recover
			P.rect(img, 30, 23 + dy, 31, 29 + dy, dark)
			_blade(img, Vector2i(33, 29 + dy), Vector2i(41, 20 + dy))
		_: # rest / ready
			P.rect(img, 30, 23 + dy, 31, 29 + dy, dark)
			P.rect(img, 32, 15 + dy, 33, 27 + dy, C.BLADE)
			P.rect(img, 33, 15 + dy, 33, 27 + dy, C.BLADE_DARK)
			P.rect(img, 30, 28 + dy, 35, 28 + dy, C.GOLD)
			P.rect(img, 32, 29 + dy, 33, 31 + dy, C.LEATHER)
	P.rect(img, hand.x - 1, hand.y, hand.x, hand.y + 1, C.SKIN)


static func _blade(img: Image, from: Vector2i, to: Vector2i) -> void:
	P.line(img, from, to, C.BLADE, 2)
	P.rect(img, from.x - 1, from.y - 1, from.x + 1, from.y + 1, C.GOLD) # guard
