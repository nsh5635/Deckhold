class_name DragonRise
extends Control
## A dragon is played: its card comes large, burns and tears in the fire of its people, and the painted dragon leaps out of it,
## lands, beats its wings, breathes fire and flies off. All four stand in the same place, equally large. Times: data/flight.json

const WIDE := Vector2(1536, 1024) ## of the painting, for the places in it
const MOUTH := Vector2(722, 334)
const ROOT := Vector2(480, 600) ## of its neck, as in shaders/rise.gdshader
const FEET := Vector2(610, 960)
const FIRE: Dictionary[String, Color] = {"human": Color("59b4ff"), "elf": Color("7dff3c"), "goblin": Color("ff6a1c"), "dark": Color("a04cff")}
const GRID := Vector2i(54, 36)

static var _grid: ArrayMesh
var _card_torn: SpentView
var _body := Control.new()
var _stream := ColorRect.new()
var _light := Control.new()
var _look := ShaderMaterial.new()
var _fire := ShaderMaterial.new()
var _picture: Texture2D
var _hue: Color
var _tribe: String
var _t: float
var _times: Dictionary
var _large: float
var _here: Vector2 ## where its feet are
var _sparks: Array[PackedFloat32Array] = [] ## x, y, speed, speed, age, life, size
var _dice := RandomNumberGenerator.new()


static func has(card: String) -> bool:
	return Flight.rises(card)


func _init(faces: CardFaces) -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_times = Flight.data()["rise"]
	_card_torn = SpentView.new(faces)
	add_child(_card_torn)
	_look.shader = preload("res://shaders/rise.gdshader")
	_body.material = _look
	_body.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.draw.connect(func() -> void:
		if _picture:
			_body.draw_mesh(_mesh(), _picture))
	_fire.shader = preload("res://shaders/dragon_fire.gdshader")
	_fire.set_shader_parameter("grain", SpentView.noise())
	_stream.material = _fire
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(_draw_light)
	for c: Control in [_body, _stream, _light]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	_light.set_anchors_preset(PRESET_FULL_RECT)


## A sheet of small squares, 1.5 wide and 1 high, that the shader can bend
static func _mesh() -> ArrayMesh:
	if _grid:
		return _grid
	var spots := PackedVector2Array()
	var share := PackedVector2Array()
	var order := PackedInt32Array()
	for y in GRID.y + 1:
		for x in GRID.x + 1:
			share.append(Vector2(x, y) / Vector2(GRID))
			spots.append(share[-1] * Vector2(1.5, 1))
	for y in GRID.y:
		for x in GRID.x:
			var a := y * (GRID.x + 1) + x
			var b := a + GRID.x + 1
			order.append_array([a, a + 1, b, b, a + 1, b + 1])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = spots
	parts[Mesh.ARRAY_TEX_UV] = share
	parts[Mesh.ARRAY_INDEX] = order
	_grid = ArrayMesh.new()
	_grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return _grid


func long() -> float:
	return _times["long"]


func play(c: CardDef, team: int) -> void:
	_t = 0
	_tribe = c.tribe
	_hue = FIRE[c.tribe]
	_picture = load(Flight.painting(c.id))
	_sparks.clear()
	var room := size.y - HandView.high()
	_large = minf(size.x * 1.19, room * 0.82 * 1.5) / WIDE.x
	var at := Vector2(size.x / 2, room * (0.5 if ScreenFit.wide else 0.54))
	_here = Vector2(size.x / 2, at.y + 480 * _large)
	_look.set_shader_parameter("hue", _hue)
	_fire.set_shader_parameter("hue", _hue)
	visible = true
	_card_torn.tear(c, _hue, Rect2(at.x - 30, size.y if team == 0 else -90.0, 60, 84), at, minf(1.3, room * 0.62 / SpentView.CARD.y))
	run(0)


func hush() -> void:
	visible = false
	_picture = null
	_card_torn.hush()


func run(dt: float) -> void:
	if not visible:
		return
	var before := _t
	_t += dt
	if _t >= long():
		hush()
		return
	_card_torn.run(dt)
	var out: float = _times["out"]
	var land: float = _times["land"]
	var breath: float = _times["breath"]
	var ends: float = _times["ends"]
	var off: float = _times["off"]
	var at := func(s: float) -> bool: return before < s and _t >= s
	if at.call(out):
		Sound.play("cry_" + _tribe)
	if at.call(land):
		Sound.play("slam")
		for i in 46:
			_spark(_here + Vector2(_dice.randf_range(-190, 190), 0), Vector2(_dice.randfn(0, 170), _dice.randf_range(-190, -10)), _dice.randf_range(0.5, 1.3), _dice.randf_range(0.8, 2.2))
	if at.call(breath):
		Sound.play("fire")
		Sound.play("boom")
	if at.call(off):
		Sound.play("swing")
	# how it moves
	var come := clampf((_t - out) / (land - out), 0, 1)
	var grown := lerpf(0.16, 1.0, 1 - pow(1 - come, 2.4))
	var hop := sin(come * PI) * 0.10
	var pressed := exp(-maxf(_t - land, 0) * 7) * sin(maxf(_t - land, 0) * 19) * 0.055 if _t > land else 0.0
	var draws := smoothstep(breath - 0.45, breath - 0.08, _t) * (1 - smoothstep(breath - 0.05, breath + 0.12, _t)) # breathes in
	var blows := smoothstep(breath - 0.05, breath + 0.12, _t) * (1 - smoothstep(ends - 0.1, ends + 0.25, _t))
	var away := clampf((_t - off) / (long() - off), 0, 1)
	var crouch := sin(clampf((_t - off + 0.22) / 0.3, 0, 1) * PI) * 0.05
	var fast := 4.2 + 7.0 * (1 - smoothstep(land, land + 0.4, _t)) + 9.0 * smoothstep(off - 0.1, off + 0.1, _t)
	_phase += dt * fast
	var beat := sin(_phase)
	var wide := 0.055 + 0.13 * (1 - smoothstep(land, land + 0.5, _t)) + 0.16 * smoothstep(off - 0.1, off + 0.1, _t)
	var neck := Vector3(-0.10 * draws + 0.045 * blows + 0.012 * sin(_t * 2.6), -26 * draws + 24 * blows + 2.5 * blows * sin(_t * 83), -10 * draws + 12 * blows)
	_look.set_shader_parameter("flap", beat * wide + 0.03)
	_look.set_shader_parameter("fold", 0.05 + 0.05 * sin(_phase + 1.2) + 0.30 * (1 - come))
	_look.set_shader_parameter("neck", neck)
	_look.set_shader_parameter("chest", 0.018 * sin(_t * 3.1) + 0.11 * draws - 0.03 * blows)
	_look.set_shader_parameter("sway", 16 * sin(_t * 2.3))
	_look.set_shader_parameter("fire", blows * (0.26 + 0.06 * sin(_t * 47)) + 0.9 * (1 - smoothstep(out, land, _t)))
	_look.set_shader_parameter("shade", 1 - smoothstep(out, out + 0.3, _t))
	var k := _large * grown * (1 + 0.45 * away * away)
	var stretch := Vector2(1 + pressed + crouch * 0.6, 1 - pressed - crouch)
	var rises := Vector2(0, -hop * 1000 * _large - 1500 * _large * away * away - (1 - grown) * 330 * _large)
	_body.visible = _t > out
	_body.scale = Vector2.ONE * WIDE.y * k * stretch
	_body.position = _here + rises - FEET * k * stretch
	_body.modulate.a = smoothstep(out, out + 0.12, _t) * (1 - smoothstep(0.7, 1, away))
	_body.queue_redraw()
	var head := MOUTH - ROOT
	_mouth = _body.position + (ROOT + head.rotated(neck.x) + Vector2(neck.y, neck.z)) * k * stretch
	# its fire
	_stream.visible = _t > breath and _t < ends + 0.5
	_stream.size = Vector2(980, 700) * _large * 1.15
	_stream.pivot_offset = Vector2(0, _stream.size.y / 2)
	_stream.position = _mouth - _stream.pivot_offset
	_stream.rotation = 0.46 + 0.06 * sin(_t * 3.7)
	_fire.set_shader_parameter("clock", _t)
	_fire.set_shader_parameter("far", clampf((_t - breath) / 0.28, 0, 1) * 1.28)
	_fire.set_shader_parameter("gone", maxf(0, (_t - ends) / 0.45) * 1.25)
	if blows > 0.3 and _dice.randf() < dt * 90:
		_spark(_mouth + Vector2(_dice.randf_range(20, 230), _dice.randf_range(0, 90)), Vector2(_dice.randf_range(60, 330), _dice.randf_range(-160, 90)), _dice.randf_range(0.4, 1.1), _dice.randf_range(0.8, 2))
	for s in _sparks:
		s[3] += 60 * dt
		s[0] += s[2] * dt
		s[1] += s[3] * dt
		s[4] += dt
	_sparks = _sparks.filter(func(s: PackedFloat32Array) -> bool: return s[4] < s[5])
	_light.queue_redraw()


var _phase: float
var _mouth: Vector2


func _spark(at: Vector2, speed: Vector2, life: float, large: float) -> void:
	_sparks.append(PackedFloat32Array([at.x, at.y, speed.x, speed.y, 0, life, large]))


func _draw_light() -> void:
	var breath: float = _times["breath"]
	var ends: float = _times["ends"]
	var blows := smoothstep(breath - 0.5, breath + 0.1, _t) * (1 - smoothstep(ends, ends + 0.3, _t))
	if blows > 0:
		var r := 120 * blows * (1 + 0.1 * sin(_t * 61))
		_light.draw_texture_rect(Flair.GLOW, Rect2(_mouth - Vector2(r, r), Vector2(r, r) * 2), false, Color(_hue, 0.45 * blows))
	for s in _sparks:
		var k := 1 - s[4] / s[5]
		var p := Vector2(s[0], s[1])
		_light.draw_line(p, p - Vector2(s[2], s[3]) * 0.03, Color(_hue.lightened(0.45), k), s[6], true)
