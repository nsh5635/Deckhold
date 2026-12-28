class_name NavBar
extends Control
## The five places at the foot of the screen; the middle one is the lobby.

signal go(where: String)

const HIGH := 100.0
const PLACES: Array[Array] = [["shop", "상점", 38], ["army", "컬렉션", 38], ["battle", "전투", 48], ["season", "시즌", 38], ["social", "소셜", 38]]
const MIDDLE := 112.0
var tabs: Array[Button] = []
var _here: String


func _init(here: String) -> void:
	_here = here
	for i in PLACES.size():
		var b := Style.bare(func() -> void: go.emit("lobby" if PLACES[i][0] == "battle" else PLACES[i][0]))
		b.draw.connect(_paint.bind(b, i))
		tabs.append(b)
		add_child(b)
	resized.connect(_place)
	ready.connect(_place) # its size may have come before it was in the tree


func _place() -> void:
	var side := (size.x - MIDDLE) / 4
	for i in tabs.size():
		Page.lay(tabs[i], Rect2(i * side + (MIDDLE - side if i > 2 else 0.0), 0, MIDDLE if i == 2 else side, HIGH))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0c1f22"))
	draw_rect(Rect2(0, 0, size.x, 1.5), Color(Style.SAND, 0.6))


func _paint(b: Button, i: int) -> void:
	var on: bool = PLACES[i][0] == _here
	if on or b.is_pressed():
		b.draw_rect(Rect2(Vector2.ZERO, b.size), Color("12604a") if on else Color(1, 1, 1, 0.07))
	if on:
		b.draw_rect(Rect2(0, 0, b.size.x, 3), Style.GOLD)
	var high: float = PLACES[i][2]
	Style.icon(b, "nav_" + PLACES[i][0], Vector2(b.size.x / 2, 56 - high / 2), high)
	Style.write(b, PLACES[i][1], Vector2(b.size.x / 2, 69), 13, Color("ffe6a8") if on else Color("d5dfdc"))
