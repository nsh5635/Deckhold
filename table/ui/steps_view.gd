class_name StepsView
extends Control
## The game in three painted pictures that move a little: lay a land, send a card onto it, break the castle.

const ROUND := 7.5 ## seconds until the first one has its turn again
const HIGH := 148.0
const TITLES: Array[String] = ["땅 깔기", "카드 놓기", "성 부수기"]
const PICTURES: Array[Texture2D] = [preload("res://art/ui/step_land.jpg"), preload("res://art/ui/step_card.jpg"), preload("res://art/ui/step_castle.jpg")]
const CORNER := 13.0


func _init() -> void:
	custom_minimum_size.y = HIGH + 28
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var gap := 10.0
	var wide := (size.x - gap * 2) / 3
	var now := fposmod(Time.get_ticks_msec() * 0.001, ROUND) / ROUND * 3
	for i in 3:
		var r := Rect2(i * (wide + gap), 0, wide, HIGH)
		var t := now - i # 0 to 1 while it has its turn
		var on := smoothstep(0, 0.12, t) * smoothstep(1.0, 0.88, t)
		var zoom := 1.02 + 0.07 * smoothstep(0, 1, clampf(t, 0, 1)) * on
		var at := Vector2(0.5, 0.45)
		if i == 2 and t > 0.25 and t < 0.75: # blows shake the castle
			at.x += sin(t * 150) * 0.1
		Style.picture(self, PICTURES[i], r, CORNER, Color.WHITE.lerp(Color(0.74, 0.74, 0.8), 1 - on), zoom, at)
		if i == 0 and on > 0: # light runs round the land that has come down
			_ring(r, smoothstep(0.1, 0.6, t), 1 - smoothstep(0.55, 0.85, t))
		if i == 1 and t > 0.3 and t < 0.55:
			var k := (t - 0.3) / 0.25
			draw_arc(r.position + r.size * Vector2(0.52, 0.42), 8 + 30 * k, 0, TAU, 40, Color(1, 1, 1, 0.8 * (1 - k)), 2.5, true)
		if i == 2:
			var bar := Rect2(r.position.x + 14, r.end.y - 16, wide - 28, 4)
			draw_style_box(Style.box(Color(Style.COAL, 0.7), 4), bar.grow(2.5))
			var left := 1 - 0.85 * smoothstep(0.25, 0.75, t) if t > 0 and t < 1 else 1.0
			draw_style_box(Style.box(Style.CORAL, 2), Rect2(bar.position, Vector2(bar.size.x * left, 4)))
		Style.write(self, TITLES[i], Vector2(r.get_center().x, HIGH + 17), Style.fit(TITLES[i], 16, wide), Style.SOFT.lerp(Style.INK, 0.4 + 0.6 * on))


func _ring(r: Rect2, part: float, strong: float) -> void:
	var p := Style.round_box(r.grow(-1), CORNER)
	p.append(p[0])
	var n := maxi(2, roundi(p.size() * part))
	draw_polyline(p.slice(0, n), Color(Style.MINT, strong), 2.5, true)
