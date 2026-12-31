class_name AdPage
extends Control
## The place of an advertisement, for testing: it stays for some seconds, and then the reward can be taken.
## Whoever leaves before gets nothing more than before.

var left: float ## seconds until its end
var take: GoldButton
var leave: Button
var _done := Callable()
var _all: float


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = PROCESS_MODE_ALWAYS
	visible = false
	take = GoldButton.new("금화 받기", "", _end.bind(true))
	add_child(take)
	leave = Style.button("그만 보기", _end.bind(false), false, 44)
	add_child(leave)


func is_ready() -> bool:
	return not visible


func play(done: Callable) -> void:
	_done = done
	_all = float(Ads.data["seconds"])
	left = _all
	take.visible = false
	leave.visible = true
	visible = true


## Closes it: seen to its end or not
func _end(seen: bool) -> void:
	if not visible or seen and left > 0:
		return
	visible = false
	_done.call(seen)


## The back button of a phone
func back() -> void:
	_end(left <= 0)


func _process(dt: float) -> void:
	if visible:
		run(minf(dt, 0.2))


func run(dt: float) -> void:
	left = maxf(0, left - dt)
	take.visible = left <= 0
	leave.visible = left > 0
	var mid := size.x / 2
	var low := 84.0 if size.x > size.y else 150.0
	take.position = Vector2(mid - 140, size.y - low)
	take.size = Vector2(280, 66)
	leave.size = Vector2(180, 44)
	leave.position = Vector2(mid - 90, size.y - low + 12)
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x / 2, size.y * 0.4)
	Style.fade(self, Rect2(Vector2.ZERO, size), Color("10181c"), Color("06090b"))
	var wide := minf(size.x - 48, 420)
	var r := Rect2(c.x - wide / 2, c.y - minf(130, size.y * 0.26), wide, minf(260, size.y * 0.52))
	Goth.panel(self, r, 40, Color("2a3536"), Color("0f1617"), 0.12)
	Goth.serif(self, "광고 자리(시험용)", Vector2(c.x, r.position.y + 44), Style.fit("광고 자리(시험용)", 27, wide - 50, Goth.SERIF))
	var tell := "나중에 여기에 진짜 광고가 나옵니다"
	Style.write(self, tell, Vector2(c.x, r.position.y + 80), Style.fit(tell, 15, wide - 40, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
	var ring := Vector2(c.x, r.end.y - 78)
	draw_arc(ring, 38, 0, TAU, 48, Color(1, 1, 1, 0.14), 7, true)
	draw_arc(ring, 38, -PI / 2, -PI / 2 + TAU * (1 - left / _all if _all else 1.0), 48, Goth.LIGHT, 7, true)
	if left > 0:
		Style.write(self, str(ceili(left)), ring, 30, Style.CREAM)
	else:
		Style.icon(self, "yes", ring, 34, Style.MINT)
	var low := Words.of("%d초 뒤에 금화를 받을 수 있습니다") % ceili(left) if left > 0 else "다 보셨습니다. 금화를 받으세요"
	Style.write(self, low, Vector2(c.x, r.end.y + 34), Style.fit(low, 17, size.x - 40), Style.CREAM)
