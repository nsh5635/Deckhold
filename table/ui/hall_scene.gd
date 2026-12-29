class_name HallScene
extends TextureRect
## The living picture behind the lobby. It is drawn small and thirty times a second, and only while it is seen,
## so that a phone stays cool.

const STEP := 1.0 / 30
const DOTS := 1.5 ## dots a point; the letters and cards over it stay sharp
const PICTURES := {"hall_picture": "hall.jpg", "island": "island.jpg", "mask": "mask.png"}
const PLACES := {"foot": Vector2(576, 900), "lamp": Vector2(413, 462)} ## on the island everyone had at first
const SPRAY := Vector3(0.55, 0.75, 0.95)
const NOWHERE := [-900, 0]
var castle := "" ## whose island it is
var _view := SubViewport.new()
var _sheet := ColorRect.new()
var _look := ShaderMaterial.new()
var _t: float
var _since: float


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	_look.shader = preload("res://shaders/hall.gdshader")
	_sheet.material = _look
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(_sheet)
	add_child(_view)
	texture = _view.get_texture()
	resized.connect(_fit)


func _fit() -> void:
	_view.size = Vector2i(size * DOTS)
	_sheet.size = Vector2(_view.size)
	_look.set_shader_parameter("size", size)
	_look.set_shader_parameter("lift", (size.y - 956) * 0.5)
	run(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_dress()
		set_process(is_visible_in_tree())


func stand(key: String) -> void:
	if castle != key:
		castle = key
		_dress()


func _dress() -> void:
	for key: String in PICTURES:
		var own := "res://art/castle/%s/%s" % [castle, PICTURES[key]]
		_look.set_shader_parameter(key, load(own if castle and ResourceLoader.exists(own) else "res://art/scene/" + PICTURES[key]) if is_visible_in_tree() else null)
	var isle: Dictionary = Castles.data["list"][castle]["isle"] if castle and ResourceLoader.exists("res://art/castle/%s/island.jpg" % castle) else {}
	for key: String in PLACES:
		var at: Array = isle.get(key, NOWHERE)
		_look.set_shader_parameter(key, Vector2(at[0], at[1]) if isle else PLACES[key])
	var c: Array = isle.get("spray", [SPRAY.x, SPRAY.y, SPRAY.z])
	_look.set_shader_parameter("spray", Vector3(c[0], c[1], c[2]))


func _process(dt: float) -> void:
	_since += dt
	if _since >= STEP:
		run(_since)
		_since = 0


func run(dt: float) -> void:
	_t = fmod(_t + dt, 3600)
	_look.set_shader_parameter("t", _t)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
