extends RefCounted
## Geometry of the hand area under the arena (screen pixels, 440x956).
##   next-card slot (left column) | 4 card slots | 10-pip mana bar below.
## Everything sits above the 34 px home-indicator zone (Layout.HOME_ZONE_Y).

const Layout = preload("../layout.gd")

const SLOTS := 4
const CARD_X0 := 68
const CARD_W := 87
const CARD_H := 112
const CARD_GAP := 4
const CARD_TOP := 10 # below hand_y()
const LIFT := 8 # selected card rises
const NEXT_X := 8
const NEXT_W := 52
const NEXT_H := 64
const NEXT_TOP := 32
const PIP_X0 := CARD_X0
const PIP_PITCH := 36
const PIP_W := 34
const PIP_H := 14
const MANA_TOP := 132 # below hand_y()


static func card_rect(i: int) -> Rect2:
	return Rect2(CARD_X0 + i * (CARD_W + CARD_GAP), Layout.hand_y() + CARD_TOP, CARD_W, CARD_H)


static func next_rect() -> Rect2:
	return Rect2(NEXT_X, Layout.hand_y() + NEXT_TOP, NEXT_W, NEXT_H)


static func mana_y() -> int:
	return Layout.hand_y() + MANA_TOP


static func pip_rect(i: int) -> Rect2:
	return Rect2(PIP_X0 + i * PIP_PITCH, mana_y(), PIP_W, PIP_H)


## Card slot under a screen point (lifted area included), or -1.
static func slot_at(p: Vector2) -> int:
	for i in SLOTS:
		var r := card_rect(i)
		r.position.y -= LIFT
		r.size.y += LIFT
		if r.has_point(p):
			return i
	return -1


## Lowest pixel row used by anything interactive or informative.
static func bottom() -> int:
	return maxi(int(card_rect(0).end.y), mana_y() + PIP_H)
