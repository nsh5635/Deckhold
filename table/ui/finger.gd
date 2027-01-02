class_name Finger
## A hand that shows how a card is drawn to its place. Shared by the first lesson and by the arena, which recommends cards.

const ROUND := 2.1 ## seconds for one way of the hand


static func drag(on: CanvasItem, from: Vector2, to: Vector2, now: float) -> void:
	if from == Vector2.INF:
		return
	var t := fposmod(now, ROUND) / ROUND
	var go := smoothstep(0.2, 0.7, t)
	var way := func(k: float) -> Vector2: return from.lerp(to, k) + Vector2(26, 0) * sin(k * PI)
	for i in 15: # the way, dot by dot
		var k := i / 14.0
		on.draw_circle(way.call(k), 3.0, Style.MINT if k <= go else Color(1, 1, 1, 0.6), true, -1, true)
	on.draw_arc(to, 30 + 3 + 3 * sin(now * 6), 0, TAU, 48, Style.MINT, 3, true)
	if t > 0.7: # let go: a ring runs out from the place
		on.draw_arc(to, lerpf(30, 62, (t - 0.7) / 0.3), 0, TAU, 48, Color(Style.MINT, 1 - (t - 0.7) / 0.3), 4, true)
	hand(on, way.call(go), t > 0.14 and t < 0.72)


## press: it holds the card. Its fingertip is at p
static func hand(on: CanvasItem, p: Vector2, press: bool) -> void:
	on.draw_circle(p, 26 if press else 18, Color(1, 1, 1, 0.3), true, -1, true)
	var wide := 58.0 if press else 66.0
	var mid := p + Vector2(0.1, 0.42) * wide
	for q: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 3)]:
		Style.icon(on, "hand", mid + q, wide, Style.COAL)
	Style.icon(on, "hand", mid, wide, Color.WHITE)
