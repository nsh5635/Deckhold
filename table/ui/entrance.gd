class_name Entrance
extends Control
## A rare card is played: it stands large over the table for a moment, grows and fades. The better its grade, the more light,
## noise and trembling. Nothing waits for it, and no finger is stopped by it.

const LONG: Array[float] = [0.0, 0.8, 1.05, 1.4] ## seconds by grade
const DARK: Array[float] = [0.0, 0.0, 0.3, 0.66]
const HIGH: Array[float] = [0.0, 215.0, 285.0, 350.0]
const SOUND: Array[String] = ["", "pack_rare", "pack_epic", "pack_legend"]
const BUZZ: Array[String] = ["", "rare", "epic", "legend"]
var _faces: CardFaces
var _packs: Packs
var _rules: Rules
var _buzz: Buzzer
var _face: Texture2D
var _card := "" ## whose large picture is still on its way
var _name: String
var _grade: int
var _team: int
var _t: float
var _rise: DragonRise ## a dragon leaps out of its card
var _long: float
var _dust: Array[Vector3] = [] ## angle, how fast, how large


func _init(faces: CardFaces, packs: Packs, rules: Rules, me: Profile) -> void:
	_faces = faces
	_packs = packs
	_rules = rules
	_buzz = Buzzer.new(me)
	add_child(_buzz)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	_rise = DragonRise.new(faces)
	add_child(_rise)


## Gives back how long it will be seen: 0 for a common card, and for a merely rare one of the other side
func play(card: String, team: int) -> float:
	var g := _packs.grade(card)
	if g < (1 if team == 0 else 2) or visible and g < _grade:
		return 0
	_grade = g
	_team = team
	_face = _faces.face(card)
	_card = card
	_faces.ask(card, "full")
	_name = _rules.cards[card].name
	_t = 0
	_rise.hush()
	_long = LONG[g]
	if DragonRise.has(card):
		_rise.play(_rules.cards[card], team)
		_long = _rise.long()
	_dust.clear()
	for i in g * 14:
		_dust.append(Vector3(randf() * TAU, randf_range(0.5, 1.3), randf_range(2, 5)))
	visible = true
	Sound.play(SOUND[g])
	if team == 0:
		_buzz.play(BUZZ[g])
	return _long


func hush() -> void:
	visible = false
	_face = null
	_card = ""
	_rise.hush()


func run(dt: float) -> void:
	if not visible:
		return
	_t += dt
	if _card:
		var large := _faces.got(_card, "full")
		if large:
			_face = large
			_card = ""
	_rise.run(dt)
	if _t >= _long:
		hush()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / _long
	var come := 1 - pow(1 - clampf(_t / 0.2, 0, 1), 3)
	var leave := smoothstep(0.68, 1, k)
	var seen := come * (1 - leave)
	var light := Color(_packs.grades[_grade]["color"])
	var c := Vector2(size.x / 2, (size.y - HandView.high()) * (0.46 if ScreenFit.wide else 0.56))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.04, DARK[_grade] * seen))
	if _grade == Packs.LEGEND: # rays that turn behind it
		for i in 14:
			var a := i * TAU / 14 + _t * 0.5
			var far := size.y * 0.62
			draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.075) * far, c + Vector2.from_angle(a + 0.075) * far]),
				PackedColorArray([Color(light, 0.5 * seen), Color(light, 0), Color(light, 0)]))
	var high: float = minf(HIGH[_grade], (size.y - HandView.high()) * 0.68) * (1.0 if _team == 0 else 0.8)
	Goth.light(self, c, high * (0.85 + 0.35 * k), (0.55 + 0.4 * exp(-_t * 5)) * seen, light)
	if _rise.visible:
		_write(c.y + minf(HIGH[_grade], (size.y - HandView.high()) * 0.68) * 0.56 + 18, c.x, light, smoothstep(1.9, 2.2, _t) * (1 - leave))
		return
	for q in _dust:
		var way := q.y * (1 - exp(-_t * 3.2)) * high * 0.85
		draw_circle(c + Vector2.from_angle(q.x) * way + Vector2(0, _t * _t * 26), q.z * (1 - k), Color(light.lightened(0.35), seen), true, -1, true)
	var big := lerpf(0.45, 1.0, come) + 0.09 * k + 0.4 * leave
	var card := Vector2(high * 0.714, high) * big
	var r := Rect2(c - card / 2, card)
	for i in 3:
		draw_style_box(Style.box(Color(light, 0.16 * seen), 16 + i * 5), r.grow(4 + i * 5))
	if _face:
		draw_texture_rect(_face, r, false, Color(1, 1, 1, seen).lerp(Color(2, 2, 2, seen), exp(-_t * 9)))
	_write(c.y + high * 0.56 + 18, c.x, light, seen)


func _write(y: float, x: float, light: Color, seen: float) -> void:
	var grade: String = Words.of(_packs.grades[_grade]["name"])
	Style.fade(self, Rect2(0, y - 34, size.x, 34), Color(0, 0, 0, 0), Color(0.02, 0.01, 0.04, 0.85 * seen))
	Style.fade(self, Rect2(0, y, size.x, 74), Color(0.02, 0.01, 0.04, 0.85 * seen), Color(0, 0, 0, 0))
	Style.write(self, grade if _team == 0 else Words.of("상대의 %s 카드") % grade, Vector2(x, y), 16 + _grade * 2, Color(light, seen), 0.5, 1)
	Goth.serif(self, _name, Vector2(x, y + 28 + _grade * 2), Style.fit(_name, 20 + _grade * 4, size.x - 210, Goth.SERIF), Color(Style.CREAM, seen))
