extends RefCounted
## Screen geometry of the battle screen (440x956 internal = iPhone 17 Pro
## Max 1320x2868 / 3). The only file that knows how sim fixed-point maps to
## screen pixels. Arena columns/rows come from the sim config (configure()),
## never from constants here.
##
##   y 0..61    status bar / Dynamic Island: nothing drawn that matters
##   y 62..85   top HUD row (clock, enemy mana, bridge owners)
##   y 86..757  arena, 28 rows x 24 px = 672 px (18 cols = 432 px, x 4..435)
##   y 758..921 hand: next card + 4 cards + 10-pip mana bar (164 px)
##   y 922..955 home-indicator safe zone: nothing interactive

const SimConfig = preload("res://game/sim/sim_config.gd")

const SCREEN_W := 440
const SCREEN_H := 956
const SAFE_TOP := 62
const SAFE_BOTTOM := 34
const TILE_PX := 24
const TILE_FX := SimConfig.TILE # sim units per tile
const ARENA_X := 4
const ARENA_Y := SAFE_TOP + 24 # 86
const HOME_ZONE_Y := SCREEN_H - SAFE_BOTTOM # 922

static var cols: int = SimConfig.defaults()["arena_cols"]
static var rows: int = SimConfig.defaults()["arena_rows"]


## Takes the arena size from a sim config. Call before building views.
static func configure(cfg: Dictionary) -> void:
	cols = cfg["arena_cols"]
	rows = cfg["arena_rows"]


static func arena_w() -> int:
	return cols * TILE_PX


static func arena_h() -> int:
	return rows * TILE_PX


## Top of the hand area (= bottom edge of the arena).
static func hand_y() -> int:
	return ARENA_Y + arena_h()


static func arena_rect() -> Rect2:
	return Rect2(ARENA_X, ARENA_Y, arena_w(), arena_h())


## Exact (unsnapped) screen position of a sim fixed-point position.
static func fx_to_screen(p: Vector2i) -> Vector2:
	return Vector2(ARENA_X + p.x * TILE_PX / float(TILE_FX),
			ARENA_Y + p.y * TILE_PX / float(TILE_FX))


## Screen length of a sim fixed-point length (floored to whole pixels).
static func fx_len(v: int) -> int:
	return v * TILE_PX / TILE_FX


## Screen rect of a sim fixed-point rect.
static func fx_rect(r: Rect2i) -> Rect2:
	return Rect2(ARENA_X + fx_len(r.position.x), ARENA_Y + fx_len(r.position.y),
			fx_len(r.size.x), fx_len(r.size.y))


static func snap(v: Vector2) -> Vector2:
	return Vector2(floorf(v.x + 0.5), floorf(v.y + 0.5))


static func tile_rect(tx: int, ty: int) -> Rect2:
	return Rect2(ARENA_X + tx * TILE_PX, ARENA_Y + ty * TILE_PX, TILE_PX, TILE_PX)


## Tile under a screen point, or (-1, -1) outside the arena.
static func screen_to_tile(p: Vector2) -> Vector2i:
	var lx := floori(p.x) - ARENA_X
	var ly := floori(p.y) - ARENA_Y
	if lx < 0 or ly < 0 or lx >= arena_w() or ly >= arena_h():
		return Vector2i(-1, -1)
	return Vector2i(lx / TILE_PX, ly / TILE_PX)
