class_name RiseView
extends Control
## A card rises to the next level: the copies it takes whirl round it and are drawn into it, light bursts, the card spins
## and stands there with its new level, and its numbers climb. The higher the grade, the more of everything. All of it
## follows from the time `_t`. A tap hurries on, and closes it in the end.

const WIDE := 440.0
const HIGH := 956.0
const MID := Vector2(220, 400)
const CARD := Vector2(280, 392)
const MOST := 10 ## so many copies are seen at most
const BANG := 1.9
const SPIN := 1.15 ## seconds that the card turns
const STAMP := 3.05 ## the new level is struck on
const COUNT := 3.35 ## the numbers climb
const END := 4.3
const TURNS: Array[int] = [1, 2, 3, 4]
const NAMES: Array[String] = ["common", "rare", "epic", "legend"]

var _t := 0.0
var _card: CardDef
var _face: Texture2D
var _grade: int
var _level: int ## the new one
var _used: int
var _gain: float ## how much a level brings
var _star: bool
var _buzz: Buzzer
var _beats: Array[Array] = []
var _shake: float
var _stage := Control.new()
var _under := Control.new()
var _rose := RoseWindow.new()
var _body := Control.new()
var _light := Control.new()
var _front := Control.new()


func _init(me: Profile) -> void:
	_buzz = Buzzer.new(me)
	add_child(_buzz)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_under.material = add
	_light.material = add
	add_child(_stage)
	for row: Array in [[_under, _paint_under], [_rose, null], [_body, _paint_body], [_light, _paint_light], [_front, _paint_front]]:
		_stage.add_child(row[0])
		if row[1]:
			(row[0] as Control).draw.connect(row[1])
	for c: Control in [_stage, _under, _body, _light, _front]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.size = Vector2(WIDE, HIGH)
	_rose.position = MID


## level: the new one; used: how many copies it took; gain: how much a level brings; star: it has one more now
func rise(card: CardDef, face: Texture2D, grade: int, level: int, used: int, gain: float, star: bool) -> void:
	_card = card
	_face = face
	_grade = grade
	_level = level
	_used = clampi(used, 1, MOST)
	_gain = gain
	_star = star
	_t = 0
	_beats = [[0.0, "tap"], [0.12, "gather"], [BANG, "burst"], [BANG + 0.35, NAMES[grade]], [STAMP, "stamp"]]
	visible = true
	run(0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _t < BANG:
			_t = BANG - 0.01
		elif _t < END:
			_t = maxf(_t, END - 0.01)
		else:
			visible = false


func _process(dt: float) -> void:
	if visible:
		run(minf(dt, 0.1))


func run(dt: float) -> void:
	var before := _t
	_t += dt
	for b in _beats:
		if b[0] >= before and b[0] < _t:
			_beat(b[1])
	var full := Sparks.part(_t, 0.4, BANG - 0.4)
	_shake = full * full * 4 if _t < BANG else (8.0 + 5 * _grade) * exp(-(_t - BANG) / 0.16)
	if _t > STAMP:
		_shake += (3.0 + 2 * _grade) * exp(-(_t - STAMP) / 0.09)
	var k := minf(size.x / WIDE, size.y / HIGH)
	_stage.scale = Vector2.ONE * k
	_stage.position = (size - Vector2(WIDE, HIGH) * k) / 2 + Vector2(sin(_t * 97), cos(_t * 83)) * _shake * k
	_rose.run(Sparks.part(_t, BANG, 1.0) if _grade == Packs.LEGEND else 0.0, _t * 0.22, 0.95)
	queue_redraw()
	for c: Control in [_under, _body, _light, _front]:
		c.queue_redraw()


func _beat(what: String) -> void:
	if what == "stamp":
		_buzz.play("rare")
		Sound.play("medal")
		return
	_buzz.play(what)
	if what != "tap":
		Sound.play("pack_" + what)


func _tints() -> Array[Color]:
	var out: Array[Color] = [PackView.LIGHTS[_grade], Color.WHITE if _grade < Packs.LEGEND else Color("ff8a2e")]
	return out


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.035, 0.97 * Sparks.part(_t, 0, 0.25)))


func _paint_under() -> void:
	var c := _under
	var tint := PackView.LIGHTS[_grade]
	var full := Sparks.part(_t, 0.2, BANG - 0.2)
	var after := Sparks.part(_t, BANG, 0.3)
	Goth.light(c, MID, 200 + 170 * full + 60 * after, 0.35 + 0.65 * maxf(full, after), tint)
	if _t < BANG:
		Sparks.rays(c, MID, 10, 420 * full, _tints(), 0.55 * full, _t * 0.9, 0.7)
		return
	var calm := 1 - 0.45 * Sparks.part(_t, END - 0.6, 1.0)
	if _grade < Packs.LEGEND:
		Sparks.rays(c, MID, 12 + 4 * _grade, 430 + 60 * _grade, _tints(), (0.5 + 0.2 * _grade) * after * calm, _t * 0.35, 0.8)
	if _grade > 0:
		Sparks.pillar(c, MID.x, 90 + 40 * _grade, tint, (0.25 + 0.2 * _grade) * (1 - Sparks.part(_t, BANG + 0.1, 1.5 + 0.5 * _grade)))


## The middle, size and turn of copy i while it is drawn in; empty when it is gone
func _copy(i: int) -> Array:
	var in_ := 1.05 + 0.75 * i / MOST # when it falls into the card
	if _t > in_ + 0.3:
		return []
	var out := Sparks.out(Sparks.part(_t, 0.05, 0.45))
	var fall := Sparks.soft(Sparks.part(_t, in_ - 0.35, 0.65))
	var way := TAU * i / _used - PI / 2 + _t * 1.6 + _t * _t * 1.9
	var far := 205.0 * out * (1 - fall)
	return [MID + Vector2.from_angle(way) * Vector2(far, far * 1.12), lerpf(0.42, 0.06, fall), way + PI / 2, 1 - fall * 0.4]


func _paint_body() -> void:
	var c := _body
	for i in _used:
		var q := _copy(i)
		if q:
			c.draw_set_transform(q[0], q[2], Vector2.ONE * float(q[1]))
			c.draw_texture_rect(_face, Rect2(-CARD / 2, CARD), false, Color(1, 1, 1, float(q[3])))
	var full := Sparks.part(_t, 0.4, BANG - 0.4)
	var k := Vector2.ONE * (0.72 + 0.1 * full)
	var picture := _face
	var white := full * full * 1.6
	if _t >= BANG:
		var spun := Sparks.out(Sparks.part(_t, BANG, SPIN))
		var turn := spun * TAU * TURNS[_grade]
		var x := cos(turn)
		var pop := Sparks.part(_t, BANG, 0.45)
		k = Vector2.ONE * (0.82 + 0.18 * Sparks.out(pop) + 0.1 * sin(pop * PI))
		k.x *= maxf(absf(x), 0.02)
		if x < 0:
			picture = CardBack.now()
		white = 1.5 * (1 - Sparks.part(_t, BANG, 0.7))
	if _t > STAMP:
		k *= 1 + 0.05 * exp(-(_t - STAMP) / 0.09)
	c.draw_set_transform(MID, 0, k)
	c.draw_texture_rect(picture, Rect2(-CARD / 2, CARD), false, Color.WHITE)
	if white > 0:
		c.draw_style_box(Style.box(Color(PackView.LIGHTS[_grade].lerp(Color.WHITE, 0.5), minf(0.85, white * 0.55)), CARD.x * 0.045), Rect2(-CARD / 2, CARD))
	c.draw_set_transform(Vector2.ZERO)


func _paint_light() -> void:
	var c := _light
	var tints := _tints()
	var tint := tints[0]
	for i in _used: # a tail of light behind each copy, and a flash where it falls in
		var q := _copy(i)
		if q:
			Sparks.dot(c, q[0], 46 * float(q[1]) / 0.42, tint, 0.55)
		Sparks.ring(c, _t, 1.35 + 0.75 * i / MOST, MID, 170, tint, 0.35, 8)
	if _t < BANG: # dust that streams to the card from all sides
		for i in 40 + 20 * _grade:
			var u := fposmod(_t * (0.7 + 0.6 * Sparks.dice(i, 1)) + Sparks.dice(i, 2), 1.0)
			var from := Vector2.from_angle(Sparks.dice(i, 3) * TAU + u * 1.4) * (330 * (1 - u * u))
			Sparks.dot(c, MID + from, 3 + 5 * Sparks.dice(i, 4), tints[i % 2], u * Sparks.part(_t, 0.2, 0.6))
		if _grade > 1:
			for i in 2 + _grade:
				if Sparks.dice(floorf(_t * 12), i) > 0.55 and _t > 0.7:
					Sparks.bolt(c, floorf(_t * 12) + i, MID + Vector2.from_angle(Sparks.dice(i, floorf(_t * 6)) * TAU) * 300, MID, tint, 0.8)
		return
	Sparks.burst(c, _t, BANG, MID, {"n": 60 + 50 * _grade, "life": 1.1 + 0.25 * _grade, "v": 900 + 150 * _grade, "g": 260, "c": tints, "w": 2.4, "s": 11})
	for i in 2 + _grade:
		Sparks.ring(c, _t, BANG + 0.13 * i, MID, 330 + 60 * i, tints[i % 2], 0.75)
	if _grade > 0:
		Sparks.burst(c, _t, BANG + 0.5, MID + Vector2(0, 190), {"n": 40 * _grade, "life": 1.5, "v": 1000, "g": 700, "up": 1.5, "c": tints, "w": 2.2, "s": 23})
	Sparks.burst(c, _t, STAMP, MID + Vector2(0, 232), {"n": 34 + 16 * _grade, "life": 0.7, "v": 640, "g": 300, "c": tints, "w": 2, "s": 37})
	Sparks.ring(c, _t, STAMP, MID + Vector2(0, 232), 190, tint, 0.45, 10)
	for i in 14 + 10 * _grade: # embers that keep rising
		var u := fposmod(_t * (0.16 + 0.14 * Sparks.dice(i, 5)) + Sparks.dice(i, 6), 1.0)
		var at := Vector2(WIDE * Sparks.dice(i, 7) + 14 * sin(_t * 2 + i), HIGH * (1 - u))
		Sparks.dot(c, at, 2.5 + 4 * Sparks.dice(i, 8), tints[i % 2], sin(u * PI) * 0.8 * Sparks.part(_t, BANG + 0.4, 0.8))


func _paint_front() -> void:
	var c := _front
	var white := 0.92 * Sparks.part(_t, BANG - 0.06, 0.06) * (1 - Sparks.part(_t, BANG + 0.03, 0.4))
	if white > 0:
		c.draw_rect(Rect2(-400, -400, WIDE + 800, HIGH + 800), Color(Color("fff3cf"), white))
	if _t < STAMP:
		return
	var tint := PackView.WORDS[_grade]
	var a := Sparks.part(_t, STAMP - 0.02, 0.1)
	var strike := lerpf(2.6, 1, Sparks.out(Sparks.part(_t, STAMP, 0.16)))
	c.draw_set_transform(MID + Vector2(0, 232), 0, Vector2.ONE * strike)
	Goth.serif(c, Words.of("레벨 %d") % _level, Vector2.ZERO, 46, Color(tint, a))
	c.draw_set_transform(Vector2.ZERO)
	Style.write(c, _card.name, Vector2(MID.x, 104 if _grade == Packs.LEGEND else 136), Style.fit(_card.name, 26, WIDE - 60), Color(Style.CREAM, a))
	if _star:
		var s := Sparks.part(_t, STAMP + 0.2, 0.3)
		if s > 0:
			c.draw_set_transform(MID + Vector2(0, 276), (1 - s) * 3, Vector2.ONE * lerpf(3, 1, Sparks.out(s)))
			Goth.stars(c, Vector2.ZERO, _level / 2, 11)
			c.draw_set_transform(Vector2.ZERO)
	var x := Sparks.soft(Sparks.part(_t, COUNT, END - COUNT - 0.1))
	var b := Sparks.part(_t, COUNT - 0.15, 0.2)
	if b > 0:
		var rows := _rows()
		for i in rows.size():
			_climb(rows[i], Vector2(MID.x, 716 + 46 * i), x, b)
	if _t > END:
		Style.write(c, "누르면 닫힙니다", Vector2(MID.x, 850), 14, Color(Style.SOFT, Sparks.part(_t, END, 0.3)), 0.5, 0, Style.TEXT)


## What grows: a name, the number before and the one now
func _rows() -> Array[Array]:
	var was := 1 + _gain * (_level - 2)
	var now := 1 + _gain * (_level - 1)
	if _card.is_unit():
		return [["공격", _card.show / 10 * was, _card.show / 10 * now, "%.1f"], ["체력", _card.hp / 10 * was, _card.hp / 10 * now, "%.0f"]]
	return [["깔 때 받는 마나" if _card.land else "효과 시간" if _card.aura else "피해", (was - 1) * 100, (now - 1) * 100, "+%.0f%%"]]


func _climb(row: Array, at: Vector2, x: float, a: float) -> void:
	var name_: String = row[0]
	var old: String = row[3] % row[1]
	var now: String = row[3] % lerpf(row[1], row[2], x)
	_front.draw_style_box(Style.box(Color(0, 0, 0, 0.45 * a), 12, Color(PackView.LIGHTS[_grade], 0.5 * a), 1), Rect2(at - Vector2(165, 19), Vector2(330, 38)))
	Style.write(_front, name_, at + Vector2(-148, 0), Style.fit(name_, 18, 130), Color(Style.CREAM, a), 0)
	Style.write(_front, old, at + Vector2(32, 0), 18, Color(Style.SOFT, a), 1)
	Style.icon(_front, "up", at + Vector2(56, 0), 17, Color(Style.MINT, a))
	Style.write(_front, now, at + Vector2(148, 0), roundi(21 + 5 * sin(x * PI)), Color(Style.MINT, a), 1)
