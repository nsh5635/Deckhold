class_name GoldButton
extends Button
## The one button of a page that leads on.

const FOOT := 7.0
var note := "" ## a small line under the word
static var _metal: GradientTexture2D
var _word: String
var _sign: String
var _corner: float


func _init(word: String, sign_: String, on: Callable, corner: float = 18) -> void:
	_word = word
	_sign = sign_
	_corner = corner
	Style.strip(self)
	pressed.connect(on)
	if not _metal:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0, 0.45, 0.8, 1])
		g.colors = PackedColorArray([Color("fff0b4"), Color("f2c558"), Color("d99a2c"), Color("f0bd4d")])
		_metal = GradientTexture2D.new()
		_metal.gradient = g
		_metal.fill_to = Vector2(0, 1)


func _draw() -> void:
	var down := 4.0 if is_pressed() else 0.0
	var r := Rect2(0, down, size.x, size.y - FOOT)
	draw_style_box(Style.box(Color(0, 0, 0, 0.28), _corner + 4), Rect2(-3, 4, size.x + 6, size.y + 3))
	draw_style_box(Style.box(Color("7d4a12"), _corner), Rect2(0, FOOT, size.x, size.y - FOOT))
	var points := Style.round_box(r.grow(-1), _corner - 1)
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append((p - r.position) / r.size)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, _metal)
	draw_style_box(Style.box(Color.TRANSPARENT, _corner - 2, Color(1, 1, 1, 0.45), 1), r.grow(-3))
	draw_style_box(Style.box(Color.TRANSPARENT, _corner, Color("6b3f0e"), 2), r)
	var px := roundi(minf(28, r.size.y * 0.42))
	var mid := r.get_center()
	if note:
		Style.write(self, note, mid + Vector2(0, 19), 13, Style.BROWN)
		mid.y -= 10
	var room := px * 1.5 if _sign else 0.0
	var wide := Style.wide(_word, px) + room
	if _sign:
		Style.icon(self, _sign, mid + Vector2(-wide / 2 + px * 0.55, 0), px * 1.15, Style.BROWN)
	Style.write(self, _word, mid + Vector2(-wide / 2 + room, 0), px, Style.BROWN, 0)
