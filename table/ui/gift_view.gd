class_name GiftView
extends Control
## The first pack hangs over the darkened lobby until it is touched.

signal taken

var tear: GoldButton
var _life := 0.0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tear = GoldButton.new("시작 팩 뜯기", "", taken.emit)
	add_child(tear)
	resized.connect(_place)


func _place() -> void:
	Page.lay(tear, Rect2(size.x / 2 - 130, _mid().y + 190, 260, 66))


func _mid() -> Vector2:
	return Vector2(size.x / 2, size.y * 0.46)


## The pack itself may be touched too
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Rect2(_mid() - Vector2(105, 160), Vector2(210, 320)).has_point(e.position):
		taken.emit()


func _process(dt: float) -> void:
	if is_visible_in_tree():
		_life += dt
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.025, 0.8))
	var at := _mid() + Vector2(0, sin(_life * 2.2) * 6)
	Sparks.rays(self, at, 18, 330, [Color("ffcd5f"), Color("fff0c3")], 0.22, _life * 0.12, 0.5)
	Goth.light(self, at, 210 + 14 * sin(_life * 3), 0.75)
	var t := Goth.art("pack_any")
	var s := t.get_size() * 190 / t.get_size().x
	draw_set_transform(at, sin(_life * 1.3) * 0.03)
	draw_texture_rect(t, Rect2(-s / 2, s), false)
	draw_set_transform(Vector2.ZERO)
	Goth.serif(self, Words.of("첫 카드 팩이 도착했습니다"), Vector2(size.x / 2, at.y - s.y / 2 - 46), Style.fit(Words.of("첫 카드 팩이 도착했습니다"), 26, size.x - 50))
