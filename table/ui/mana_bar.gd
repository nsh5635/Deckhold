class_name ManaBar
extends Control
## The mana as ten crystals; a drop of light on the left carries the number.

const LEFT := 40.0
const HALO := 6.0 ## room for the light round the crystals
var _mana: float = -1
var _whole := -1
var _pop: float
var _flash: Array[float] = []
var _look := ShaderMaterial.new()
var _gems := ColorRect.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_look.shader = preload("res://shaders/mana.gdshader")
	_gems.material = _look
	_gems.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_gems)
	_flash.resize(10)
	_flash.fill(0)


## need: what the chosen card costs, 0 for nothing
func show_mana(v: float, need: int, dt: float, flow: float = 1) -> void:
	var whole := floori(v + 0.0001)
	if _whole >= 0 and whole > _whole:
		for i in range(_whole, mini(whole, 10)):
			_flash[i] = 1
		_pop = 1
	_whole = whole
	for i in 10:
		_flash[i] *= exp(-3.2 * dt) if i < whole else 0.0
		if flow > 1 and i < whole: # it pours in: light runs along the crystals
			_flash[i] = maxf(_flash[i], 0.45 * maxf(0, sin(Time.get_ticks_msec() * 0.004 * flow - i * 0.7)))
	_pop *= exp(-5 * dt)
	_mana = v
	_gems.position = Vector2(LEFT, -HALO)
	_gems.size = size + Vector2(-LEFT, HALO * 2)
	_look.set_shader_parameter("size", _gems.size)
	_look.set_shader_parameter("mana", v)
	_look.set_shader_parameter("flash", _flash)
	_look.set_shader_parameter("need", float(need))
	queue_redraw()


func _draw() -> void:
	var c := Vector2(18, size.y / 2)
	var rich := _mana >= 9.99
	var light := Color("ffc24a") if rich else Color("3f9bff")
	var r := 17.0 + _pop * 4
	for i in 5:
		draw_circle(c, r + 2 + i * (1.6 + _pop * 2), Color(light, 0.13 + _pop * 0.12), true, -1, true)
	draw_circle(c, r, Color("ecc566"), true, -1, true)
	draw_circle(c, r - 2, Color("7a4510") if rich else Color("123a86"), true, -1, true)
	draw_circle(c + Vector2(0, 2), r - 4.5, light.darkened(0.25), true, -1, true)
	draw_circle(c + Vector2(-4, -7), 4.5, Color(1, 1, 1, 0.3), true, -1, true)
	var text := str(maxi(0, _whole))
	var px := 22 + roundi(_pop * 5)
	var w := Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := c + Vector2(-w / 2, px * 0.355)
	draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.04, 0.06, 0.2, 0.85))
	draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
