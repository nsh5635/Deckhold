class_name GuideHand
extends Control
## In the first match a hand shows what to do: drag a land to an empty place, then a unit onto it, then where the
## castle of the foe stands. Whoever has done it once is not shown it again.

const FILE := "user://guide.json"
const ROUND := 2.2 ## seconds for one gesture

var _fight: FightView
var _hand: HandView
var _done: bool
var _step: int
var _t: float
var _wait: float


func _init(fight: FightView, hand: HandView) -> void:
	_fight = fight
	_hand = hand
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 100
	_done = FileAccess.file_exists(FILE)
	visible = false


func begin() -> void:
	_step = 0
	_t = 0
	_wait = 0
	visible = not _done


func run(dt: float) -> void:
	if not visible:
		return
	if _done or _fight.game.winner >= 0:
		visible = false
		return
	var g := _fight.game
	_t += dt
	_wait += dt
	if _step == 0 and g.lays[0] > 0:
		_next()
	elif _step == 1 and g.units.any(func(u: Body) -> bool: return u.team == 0):
		_next()
	elif _step == 2 and _wait > 6:
		_done = true
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		if f:
			f.store_string("{\"done\": true}")
	modulate.a = move_toward(modulate.a, 0.0 if _hand.busy() or _fight.auto else 1.0, dt * 6) # not in the way of the real finger
	queue_redraw()


func _next() -> void:
	_step += 1
	_t = 0
	_wait = 0


func _on_screen(at: Vector3) -> Vector2:
	return _fight.camera.unproject_position(at)


func _place(n: int) -> Vector2:
	var p := _fight.rules.places[n]
	return _on_screen(_fight.field.at(p.x, p.y) * Shapes.S)


func _draw() -> void:
	var g := _fight.game
	if not g:
		return
	match _step:
		0:
			var from := _hand.spot_of_land()
			var to := 0
			for n: int in [2, 1, 3]:
				if not to and not g.lands[n].kind and g.may_lay(0, n):
					to = n
			if from != Vector2.INF and to:
				_drag(from, _place(to), "땅 카드를 끌어 놓으세요")
		1:
			var to := 0
			for n: int in [2, 1]:
				if g.lands[n].owner == 0:
					to = n
			if to:
				_drag(Vector2(size.x / 2, _hand.top() + 250), _place(to), "캐릭터를 땅에 놓으세요")
		2:
			var at := _on_screen(LandsView.DECK_AT[1] + Vector3(0, 1.1, 0))
			var y := at.y - 14 - absf(sin(_t * 4)) * 14
			for grow: float in [4.0, 0.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(at.x - 17 - grow, y - 24 - grow), Vector2(at.x + 17 + grow, y - 24 - grow), Vector2(at.x, y + grow * 1.6)]), Color("3a1608") if grow else Color("ffcf4a"))
			_say("이 성을 부수면 승리!", Vector2(at.x, y - 48))


func _drag(from: Vector2, to: Vector2, words: String) -> void:
	var t := fposmod(_t, ROUND) / ROUND
	var go := smoothstep(0.2, 0.7, t)
	var bend := Vector2(26, 0)
	var way := func(k: float) -> Vector2: return from.lerp(to, k) + bend * sin(k * PI)
	for i in 15: # the way, dot by dot
		var k := i / 14.0
		var on := k <= go
		draw_circle(way.call(k), 5.5 if on else 4.5, Color("2a1420", 0.6), true, -1, true)
		draw_circle(way.call(k), 4.0 if on else 3.0, Color("ffe27a") if on else Color(1, 1, 1, 0.75), true, -1, true)
	var beat := 0.5 + 0.5 * sin(_t * 6)
	draw_arc(to, 30 + 6 * beat, 0, TAU, 40, Color("2a1420", 0.5), 7, true)
	draw_arc(to, 30 + 6 * beat, 0, TAU, 40, Color("7fffcf"), 4, true)
	HowStrip.finger(self, way.call(go), t > 0.14 and t < 0.8, 1.35)
	_say(words, Vector2(size.x / 2, minf(to.y, from.y) - 62))


func _say(words: String, mid: Vector2) -> void:
	var w := Style.BOLD.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	mid.x = clampf(mid.x, w / 2 + 26, size.x - w / 2 - 26)
	draw_style_box(Style.frame(Color("1c7a5e"), 16), Rect2(mid.x - w / 2 - 16, mid.y - 17, w + 32, 34))
	draw_string(Style.BOLD, mid + Vector2(-w / 2, 6.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
