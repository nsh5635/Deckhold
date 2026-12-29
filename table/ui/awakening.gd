class_name Awakening
extends Node2D
## A legend comes to life: its picture turns to light dust that rises out of the card, moves, and rushes to the place on
## the table where it stands from then on. All grains are one drawing and move by themselves (shaders/awaken.gdshader).

const GRAINS := 3000
const ALIVE := 0.42 ## seconds after the card has come
const LEAPS := 1.3
const LANDS := 1.9
const LONG := 2.15
var _look := ShaderMaterial.new()
var _ghost := ShaderMaterial.new()
var _many := MultiMesh.new()
var _shape: Vector2 ## of the picture, its longer side 1


func _init() -> void:
	for m: ShaderMaterial in [_ghost, _look]:
		m.shader = preload("res://shaders/awaken.gdshader")
	_ghost.set_shader_parameter("whole", true)
	var net := PlaneMesh.new() # fine enough to bend with the grains
	net.orientation = PlaneMesh.FACE_Z
	net.subdivide_width = 14
	net.subdivide_depth = 10
	var body := MeshInstance2D.new()
	body.mesh = net
	body.material = _ghost
	add_child(body)
	var quad := QuadMesh.new()
	_many.transform_format = MultiMesh.TRANSFORM_2D
	_many.use_colors = true
	_many.use_custom_data = true
	_many.mesh = quad
	var node := MultiMeshInstance2D.new()
	node.multimesh = _many
	node.material = _look
	add_child(node)
	for c: CanvasItem in [body, node]:
		RenderingServer.canvas_item_set_custom_rect(c.get_canvas_item(), true, Rect2(-4000, -4000, 8000, 8000))
	visible = false


## Whether there is a picture without its background to make dust of
static func can(card: String) -> bool:
	return Fresh.on("awaken") and Packs.grade_of(card) == Packs.LEGEND and ResourceLoader.exists("%s/%s/hero.webp" % [UnitLibrary.FOLDER, card])


func take(card: String) -> void:
	var picture: Texture2D = load("%s/%s/hero.webp" % [UnitLibrary.FOLDER, card])
	_ghost.set_shader_parameter("picture", picture)
	var i := picture.get_image()
	if i.is_compressed():
		i.decompress()
	var s := Vector2(i.get_size())
	_shape = s / maxf(s.x, s.y)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	_many.instance_count = GRAINS
	var n := 0
	for tries in GRAINS * 6:
		var p := Vector2(dice.randf(), dice.randf())
		var c := i.get_pixelv(Vector2i(p * (s - Vector2.ONE)))
		if c.a < 0.5 or c.get_luminance() < dice.randf() * 0.1: # dark parts are thinner, as they give no light
			continue
		_many.set_instance_transform_2d(n, Transform2D())
		_many.set_instance_color(n, c)
		_many.set_instance_custom_data(n, Color(p.x, p.y, dice.randf(), dice.randf()))
		n += 1
		if n == GRAINS:
			break
	_many.visible_instance_count = n


## t: seconds since the card came; card: where the picture lies on it; goal: its place now, and how large it is there
func run(t: float, card: Rect2, room: Vector2, goal: Vector2, tall: float) -> void:
	visible = t > ALIVE and t < LONG
	var wide := minf(room.x * 0.98, room.y * 0.62)
	var box := _shape * wide
	box *= minf(1, room.y * 0.5 / box.y)
	var middle := Vector2(room.x / 2, card.get_center().y - room.y * 0.03)
	var on_card := _shape * card.size.x * 0.95 / _shape.x
	for q: Array in [["now", t], ["form", clampf((t - ALIVE) / 0.5, 0, 1)], ["fly", clampf((t - LEAPS) / (LANDS - LEAPS), 0, 1)],
			["from", card.position + card.size * Vector2(0.5, 0.36)], ["from_box", on_card], ["mid", middle], ["mid_box", box * (1 + 0.06 * (t - ALIVE))],
			["goal", goal], ["goal_box", _shape * tall], ["grain", clampf(sqrt(box.x * box.y / GRAINS) * 0.55, 2.2, 5)], ["ahead", 1.0 if goal.x >= middle.x else -1.0]]:
		_look.set_shader_parameter(q[0], q[1])
		_ghost.set_shader_parameter(q[0], q[1])
	modulate.a = 1 - smoothstep(LANDS, LONG, t)
