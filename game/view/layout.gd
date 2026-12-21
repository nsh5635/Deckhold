extends RefCounted
## Screen geometry of the battle screen (440x956 internal, 3x on device).
## The only file that knows how sim fixed-point maps to screen pixels.

const SCREEN_W := 440
const SCREEN_H := 956
const COLS := 18
const ROWS := 32
const TILE_PX := 24
const TILE_FX := 256 # sim units per tile
const ARENA_X := 4
const ARENA_Y := 88 # HUD strip above (0..87), hand area below
const ARENA_W := COLS * TILE_PX # 432
const ARENA_H := ROWS * TILE_PX # 768
const HAND_Y := ARENA_Y + ARENA_H # 856


## Exact (unsnapped) screen position of a sim fixed-point position.
static func fx_to_screen(p: Vector2i) -> Vector2:
	return Vector2(ARENA_X + p.x * TILE_PX / float(TILE_FX),
			ARENA_Y + p.y * TILE_PX / float(TILE_FX))


## Screen x/y of a sim fixed-point scalar along one axis (no offset).
static func fx_len(v: int) -> int:
	return v * TILE_PX / TILE_FX


static func snap(v: Vector2) -> Vector2:
	return Vector2(floorf(v.x + 0.5), floorf(v.y + 0.5))


static func tile_rect(tx: int, ty: int) -> Rect2:
	return Rect2(ARENA_X + tx * TILE_PX, ARENA_Y + ty * TILE_PX, TILE_PX, TILE_PX)


## Tile under a screen point, or (-1, -1) outside the arena.
static func screen_to_tile(p: Vector2) -> Vector2i:
	var lx := floori(p.x) - ARENA_X
	var ly := floori(p.y) - ARENA_Y
	if lx < 0 or ly < 0 or lx >= ARENA_W or ly >= ARENA_H:
		return Vector2i(-1, -1)
	return Vector2i(lx / TILE_PX, ly / TILE_PX)
