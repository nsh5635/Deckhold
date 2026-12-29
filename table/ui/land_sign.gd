class_name LandSign
extends Control
## The great sign when a land is taken, laid or lost, or when its small mark is tapped: which land, whose, and what it
## does for them.

const HIGH := 132.0
const STAY := 3.0
var _kind: String
var _team: int
var _big: String
var _gain: String
var _small: String
var _picture: Texture2D
var _tribe: String ## a people that stands together, instead of a land
var _next: Array = [] ## what follows when the sign that stands has gone
var _age: float = 99


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## gain: what the land does; wait: seconds until it comes, when something else is shown first
func tell(kind: String, team: int, big: String, gain: String, small: String, wait: float = 0) -> void:
	_tribe = ""
	_kind = kind
	_team = team
	_big = big
	_gain = gain
	_small = small
	_picture = CardFaces.picture("land_" + kind) if kind else null
	_age = -wait


## A people of ours fights stronger together. It waits until a land has been told
func tell_bond(tribe: String, big: String, gain: String, small: String, wait: float = 0) -> void:
	if visible and not _tribe or _age < 0:
		_next = [tribe, big, gain, small]
		return
	_next = []
	tell("", 0, big, gain, small, wait)
	_tribe = tribe


func hush() -> void:
	_next = []
	_age = 99
	_picture = null


## held: a rare card stands large over the table; the sign steps back and goes on after it
func run(dt: float, wide: float, held: bool = false) -> void:
	if held and _age >= 0 and _age < STAY:
		visible = false
		return
	_age += dt
	if _age >= STAY and _next:
		var q := _next
		visible = false
		tell_bond(q[0], q[1], q[2], q[3])
	visible = _age >= 0 and _age < STAY
	size = Vector2(minf(wide, 520) - 20, HIGH)
	position.x = (wide - size.x) / 2
	pivot_offset = size / 2
	var k := clampf(_age / 0.22, 0, 1)
	scale = Vector2.ONE * (1 + 0.35 * pow(1 - k, 2))
	modulate.a = k * (1 - smoothstep(STAY - 0.4, STAY, _age))
	if visible:
		queue_redraw()


func _draw() -> void:
	var ours := _team == 0
	var tint := Style.TEAM[_team]
	var flash := exp(-maxf(0, _age) * 3)
	Goth.light(self, size / 2, size.x * 0.62, 0.25 + 0.6 * flash, tint)
	Goth.panel(self, Rect2(Vector2.ZERO, size), 34, Color("1d5a48") if ours else Color("6a2417"), Color("07201a") if ours else Color("230906"), 0.12)
	var c := Vector2(68, HIGH / 2)
	draw_circle(c, 47, Color(tint, 0.35 + 0.5 * flash), true, -1, true)
	draw_circle(c, 43, Goth.GILT, true, -1, true)
	if _tribe:
		draw_circle(c, 40, Color("10201c"), true, -1, true)
		Goth.light(self, c, 62 + 10 * sin(_age * 6), 0.7, Crest.INK[_tribe])
		Goth.sign_(self, _tribe, c, 70 * (1 + 0.3 * flash))
	elif _picture:
		Style.picture(self, _picture, Rect2(c - Vector2.ONE * 40, Vector2.ONE * 80), 39.99)
	var x := 126.0
	var room := size.x - x - 22
	Goth.serif(self, _big, Vector2(x, 32), Style.fit(_big, 25, room, Goth.SERIF), Style.CREAM, 0)
	var px := Style.fit(_gain, 21, room - 34)
	var beat := 1 + 0.12 * sin(minf(_age, 1.2) * 15) * exp(-_age * 2)
	Style.icon(self, "up" if _tribe else LandMarks.sign_of(_kind), Vector2(x + 13, 68), 27 * beat, Color("ffe27a"))
	Style.write(self, _gain, Vector2(x + 34, 68), px, Color("ffe27a"), 0, 1)
	Style.write(self, _small, Vector2(x, 100), Style.fit(_small, 14, room, Style.TEXT), Color(1, 1, 1, 0.86), 0, 0, Style.TEXT)
