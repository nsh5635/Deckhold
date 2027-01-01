class_name Focus
extends CanvasLayer
## Lies over the picture of one camera and under all words: shaders/focus.gdshader

static var on := true ## off on a phone that cannot keep up

var _look := ShaderMaterial.new()
var _eye: Camera3D


func _init(eye: Camera3D) -> void:
	_eye = eye
	layer = -1
	_look.shader = preload("res://shaders/focus.gdshader")
	var sheet := ColorRect.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.material = _look
	add_child(sheet)


func _process(_dt: float) -> void:
	visible = on and _eye.is_current() and not get_viewport().disable_3d
	if not visible:
		return
	var size := get_viewport().get_visible_rect().size
	var at := _eye.global_position
	var a := _eye.project_position(Vector2.ZERO, 1) - at
	_look.set_shader_parameter("eye", at)
	_look.set_shader_parameter("whole", smoothstep(7.0, 11.0, at.length()))
	_look.set_shader_parameter("corner", a)
	_look.set_shader_parameter("across", _eye.project_position(Vector2(size.x, 0), 1) - at - a)
	_look.set_shader_parameter("down", _eye.project_position(Vector2(0, size.y), 1) - at - a)
