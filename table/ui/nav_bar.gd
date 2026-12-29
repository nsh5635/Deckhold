class_name NavBar
extends Control
## The five places at the foot of the screen, painted signs in an arcade of stone; the middle one is the lobby. The sign
## that was touched glows softly round its outline, the place where one is keeps a little of that light.

signal go(where: String)

const HIGH := 116.0
const PLACES: Array[Array] = [["shop", "상점"], ["army", "컬렉션"], ["battle", "전투"], ["season", "시즌"], ["social", "소셜"]]
const WIDE := 440.0 ## the picture of the arcade, its first arch, and from arch to arch
const FIRST := 12.0
const ARCH := 83.0
const HERE := 0.42
const SIGN := 60.0
static var _touched := "" ## the same light goes on when another page comes up
static var _when := -9.0
var tabs: Array[Button] = []
var _here: String


func _init(here: String) -> void:
	_here = here
	for i in PLACES.size():
		var place: String = PLACES[i][0]
		var b := Style.bare(func() -> void: go.emit("lobby" if place == "battle" else place))
		b.button_down.connect(func() -> void:
			_touched = place
			_when = Time.get_ticks_msec() / 1000.0)
		b.draw.connect(_paint.bind(b, i))
		tabs.append(b)
		add_child(b)
	resized.connect(_place)
	ready.connect(_place) # its size may have come before it was in the tree


func _scale() -> float:
	return minf(1, size.x / WIDE)


func _place() -> void:
	var k := _scale()
	for i in tabs.size():
		Page.lay(tabs[i], Rect2(size.x / 2 + (FIRST - WIDE / 2 + i * ARCH) * k, 0, ARCH * k, HIGH))


func _process(_dt: float) -> void:
	if is_visible_in_tree() and _since() < Goth.STAY + Goth.FADE + 0.1:
		for b in tabs:
			b.queue_redraw()


static func _since() -> float:
	return Time.get_ticks_msec() / 1000.0 - _when


func _draw() -> void:
	var k := _scale()
	var t := Goth.art("nav")
	var dots := t.get_width() / WIDE
	Style.fade(self, Rect2(0, -14, size.x, 14), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	var left := (size.x - WIDE * k) / 2
	draw_texture_rect(t, Rect2(left, 0, WIDE * k, HIGH), false)
	var x := 0.0
	while x < left - 0.5: # a wider screen gets more arches
		var part := minf(ARCH, left - x)
		draw_texture_rect_region(t, Rect2(left - x - part, 0, part, HIGH), Rect2((FIRST + ARCH - part) * dots, 0, part * dots, t.get_height()))
		draw_texture_rect_region(t, Rect2(left + WIDE + x, 0, part, HIGH), Rect2((FIRST + ARCH) * dots, 0, part * dots, t.get_height()))
		x += part
	Style.fade(self, Rect2(0, -2, size.x, 4), Color("ffe39a"), Color("8a5a1c"))
	Style.fade(self, Rect2(0, 2, size.x, 5), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0))


func _paint(b: Button, i: int) -> void:
	var place: String = PLACES[i][0]
	var touch := Goth.wake(_since()) if place == _touched else 0.0
	var lit := maxf(HERE if place == _here else 0.0, touch)
	var c := Vector2(b.size.x / 2, 49)
	if lit > 0:
		Goth.light(b, c + Vector2(0, 8), 62, lit * 0.5)
		b.draw_texture_rect(Goth.art("glow_" + place), Rect2(c - Vector2.ONE * SIGN * 0.72, Vector2.ONE * SIGN * 1.44), false, Color(Goth.LIGHT, lit))
	var t := Goth.art("nav_" + place)
	Goth.ware(b, t, Rect2(c - Vector2.ONE * SIGN / 2, Vector2.ONE * SIGN).grow(SIGN * 0.025 * touch))
	Style.write(b, PLACES[i][1], Vector2(c.x, 93), Style.fit(PLACES[i][1], 13, b.size.x - 8), Goth.PALE if place == _here else Color("dcd6c4"), 0.5, 1)
