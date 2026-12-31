class_name Omen
extends Control
## Mana flows faster from now on: a wind blows over the table and great words pass with it. Nothing waits for it.
## What is said: data/omens.json

const FILE := "res://data/omens.json"
const LONG := 4.2 ## seconds
const STREAKS := 34
const AT := 168.0 ## where the words stand, under the clock
const LOWER := 92.0 ## so much lower in the last minute: the god of victory looks out above them (GodFace)

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
static var _turn := randi() % 60 ## another one in every match

var _t := LONG
var _say: String
var _then: String
var _small: String
var _at := AT
var _color := Color.WHITE


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false


## times: how many times faster the mana flows
func blow(times: int, small: String) -> void:
	var o: Dictionary = data[str(times)]
	_turn += 1
	_say = o["say"][_turn % o["say"].size()]
	_then = o["then"]
	_small = small
	_at = (AT - 34 if ScreenFit.wide else AT) + (LOWER * (0.5 if ScreenFit.wide else 1.0) if times > 2 else 0.0)
	_color = Color(o["color"])
	_t = 0
	visible = true


func hush() -> void:
	_t = LONG
	visible = false


func run(dt: float) -> void:
	if not visible:
		return
	_t += dt
	if _t >= LONG:
		hush()
	queue_redraw()


func _draw() -> void:
	var end := size.y - HandView.high()
	for i in STREAKS: # each has its own height, speed and length
		var a := fposmod(i * 0.618, 1.0)
		var b := fposmod(i * 0.377 + 0.2, 1.0)
		var k := (_t - b * 1.9) / lerpf(0.55, 0.95, a)
		if k <= 0 or k >= 1:
			continue
		var long := lerpf(120, 320, b)
		var x := lerpf(-long, size.x + long, k)
		var y := lerpf(96, end - 20, a)
		var line := PackedVector2Array()
		var inks := PackedColorArray()
		for j in 13:
			var q := j / 12.0
			line.append(Vector2(x - long * (1 - q), y + sin(q * 3.4 + k * 5 + i) * 13 - 24 * k))
			inks.append(Color(_color.lightened(0.35), 0.75 * sin(k * PI) * sin(q * PI)))
		draw_polyline_colors(line, inks, lerpf(1.5, 4.5, b), true)
	for i in 40: # and what the wind carries
		var a := fposmod(i * 0.732, 1.0)
		var k := fposmod(_t * lerpf(0.35, 0.8, a) + i * 0.291, 1.0)
		var p := Vector2(lerpf(-20, size.x + 20, k), lerpf(110, end, fposmod(i * 0.419, 1.0)) + sin(k * 9 + i) * 16)
		draw_circle(p, lerpf(1.2, 3.2, a), Color(_color, 0.8 * sin(k * PI) * _seen()), true, -1, true)
	var seen := _seen()
	var come := 1 - pow(1 - clampf(_t / 0.45, 0, 1), 3)
	var mid := Vector2(size.x / 2 + (1 - come) * -60 + smoothstep(LONG - 0.5, LONG, _t) * 60, _at)
	Style.fade(self, Rect2(0, _at - 72, size.x, 42), Color(0.02, 0.03, 0.06, 0), Color(0.02, 0.03, 0.06, 0.72 * seen))
	draw_rect(Rect2(0, _at - 30, size.x, 74), Color(0.02, 0.03, 0.06, 0.72 * seen))
	Style.fade(self, Rect2(0, _at + 44, size.x, 34), Color(0.02, 0.03, 0.06, 0.72 * seen), Color(0.02, 0.03, 0.06, 0))
	Goth.light(self, mid, size.x * 0.55, 0.42 * seen, _color)
	var room := size.x - 28
	Goth.serif(self, Words.of(_say), mid + Vector2(0, -22), Style.fit(_say, 22, room, Goth.SERIF), Color(Goth.PALE, seen))
	Goth.serif(self, Words.of(_then), mid + Vector2(0, 14), Style.fit(_then, 32, room, Goth.SERIF), Color(_color.lightened(0.25), seen))
	Style.write(self, _small, mid + Vector2(0, 46), Style.fit(_small, 14, room), Color(1, 1, 1, 0.85 * seen), 0.5, 1)


func _seen() -> float:
	return smoothstep(0, 0.35, _t) * (1 - smoothstep(LONG - 0.5, LONG, _t))
