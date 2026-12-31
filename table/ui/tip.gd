class_name Tip
extends Control
## Tells in the first matches what each button is for: a bubble beside it, one after the other.
## Whoever has pressed a button, or has read of it often enough, hears no more of it.

const WAIT := 7.0 ## seconds of a match before the first one
const REST := 5.0 ## seconds between two of them
const STAY := 6.0 ## seconds that each stays
const OFTEN := 2 ## matches in which it is told
const PRESSED := 9
const WORDS: Dictionary[String, String] = {
	"eye": "싸우는 모습을 가까이서 볼 수 있어요",
	"turn": "휴대폰을 눕혀 넓게 볼 수 있어요",
	"auto": "컴퓨터가 대신 카드를 내 줘요",
	"pause": "잠시 멈추거나 그만둘 수 있어요",
}
var now: String ## the button that is told of
var _me: Profile
var _of: Dictionary[String, Control]
var _told: Array[String] = [] ## in this match
var _t := -WAIT


func _init(me: Profile, of: Dictionary[String, Control]) -> void:
	_me = me
	_of = of
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	for key in of:
		(of[key] as Button).pressed.connect(func() -> void: _learn(key))


func fresh() -> void:
	_told.clear()
	now = ""
	visible = false
	_t = -WAIT


func _learn(key: String) -> void:
	if int(_me.tips.get(key, 0)) < PRESSED:
		_me.tips[key] = PRESSED
		_me.keep()
	if now == key:
		_end()


func _end() -> void:
	now = ""
	visible = false
	_t = -REST


## quiet: something greater is to be read just now
func run(dt: float, room: Vector2, quiet: bool) -> void:
	visible = now != "" and not quiet
	if quiet:
		return
	_t += dt
	if now:
		if _t > STAY:
			_end()
		else:
			_lay(room)
		return
	if _t < 0:
		return
	for key in _of:
		if _of[key].visible and not (key == "turn" and ScreenFit.wide) and key not in _told and int(_me.tips.get(key, 0)) < OFTEN:
			now = key
			_told.append(key)
			_me.tips[key] = int(_me.tips.get(key, 0)) + 1
			_t = 0
			visible = true
			_lay(room)
			return


func _lay(room: Vector2) -> void:
	var b := _of[now]
	var text := Words.of(WORDS[now])
	size = Vector2(minf(Style.wide(text, 17) + 40, room.x - 20), 46)
	var mid := b.position.x + b.size.x / 2
	var under := b.position.y < room.y / 2
	position = Vector2(clampf(mid - size.x / 2, 10, room.x - size.x - 10), b.position.y + b.size.y + 24 if under else b.position.y - size.y - 16)
	var k := Sparks.out(clampf(_t / 0.3, 0, 1)) * clampf((STAY - _t) / 0.3, 0, 1)
	pivot_offset = Vector2(mid - position.x, 0.0 if under else size.y)
	scale = Vector2.ONE * (0.7 + 0.3 * k)
	modulate.a = k
	queue_redraw()


func _draw() -> void:
	if not now:
		return
	var b := _of[now]
	var r := Rect2(Vector2.ZERO, size)
	var x := clampf(b.position.x + b.size.x / 2 - position.x, 22, size.x - 22)
	var up := position.y > b.position.y
	var y := 1.0 if up else size.y - 1
	var way := -1.0 if up else 1.0
	Goth.light(self, r.get_center(), size.x * 0.6, 0.35)
	draw_style_box(Style.box(Style.CREAM, 16, Goth.GILT, 3), r)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 11, y), Vector2(x + 11, y), Vector2(x, y + 15 * way)]), Goth.GILT)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 7, y - 2 * way), Vector2(x + 7, y - 2 * way), Vector2(x, y + 9 * way)]), Style.CREAM)
	Style.write(self, WORDS[now], r.get_center(), Style.fit(WORDS[now], 17, size.x - 30), Style.BROWN)
