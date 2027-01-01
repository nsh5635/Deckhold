extends RefCounted
## Turns the table into the one of the photo and back
const LOTS := {"desert": [8, 496, 561, 1249], "graveyard": [8, 467, 565, 1237], "crystal": [639, 348, 1233, 1176], "lava": [8, 221, 655, 1110], "storm": [8, 401, 586, 1188]}
const OURS := ["land.gdshader", "prop.gdshader", "flag.gdshader", "unit.gdshader"]
var dir := "res://trial/"
var real: Shader
var pics := {}
var old := {} ## material -> its own shader
var bare: Array[Node3D] = []
var flames: Array = []
var env: Environment
var was: Environment
var lamp: DirectionalLight3D
var lamp_was: Transform3D
var lens: CanvasLayer
var on := true

func pic(name_: String) -> Texture2D:
	if not pics.has(name_):
		var p := dir + "tex/" + name_ + ".png"
		if dir.begins_with("res"):
			pics[name_] = load(p) if ResourceLoader.exists(p) else null
		elif FileAccess.file_exists(p):
			var i := Image.load_from_file(p)
			i.generate_mipmaps()
			pics[name_] = ImageTexture.create_from_image(i)
		else:
			pics[name_] = null
	return pics[name_]

func code(name_: String) -> Shader:
	if dir.begins_with("res"):
		return load(dir + name_)
	var s := Shader.new()
	s.code = FileAccess.get_file_as_string(dir + name_)
	return s

func apply(main: Node) -> void:
	real = code("real.gdshader")
	var flame := ShaderMaterial.new()
	flame.shader = code("flame.gdshader")
	var tall := QuadMesh.new()
	tall.size = Vector2(0.17, 0.30)
	tall.center_offset = Vector3(0, 0.14, 0)
	for f: MeshInstance3D in main.fight.find_children("*", "MeshInstance3D", true, false):
		if f.has_meta("size"):
			flames.append([f, f.mesh, f.material_override, tall, flame])
	lamp = main.find_children("*", "DirectionalLight3D", true, false)[0]
	lamp_was = lamp.transform
	was = (main.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	env = was.duplicate()
	env.background_color = Color("0b0807")
	env.fog_enabled = false
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 0.9
	lens = CanvasLayer.new()
	lens.layer = 90
	var q := ColorRect.new()
	q.set_anchors_preset(Control.PRESET_FULL_RECT)
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.material = ShaderMaterial.new()
	q.material.shader = code("lens.gdshader")
	lens.add_child(q)
	main.add_child(lens)
	keep(main)
	turn(true, true)

## Whoever came since then gets the same look
func keep(main: Node) -> void:
	if not on:
		return
	for n: MeshInstance3D in main.fight.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta("seen") or n.has_meta("size"):
			continue
		n.set_meta("seen", true)
		for i in range(-1, n.get_surface_override_material_count()):
			_dress(n, (n.material_override if i < 0 else n.get_surface_override_material(i)) as ShaderMaterial)

func _dress(n: MeshInstance3D, m: ShaderMaterial) -> void:
	if not m or not m.shader:
		return
	var what := m.shader.resource_path.get_file()
	if what == "glow.gdshader":
		bare.append(n)
		return
	if what == "flag.gdshader" or m.get_shader_parameter("kind") == 4:
		var c: Variant = n.get_instance_shader_parameter("tint")
		n.set_instance_shader_parameter("cloth", c if c else Color.WHITE)
	if old.has(m) or not what in OURS:
		return
	old[m] = m.shader
	var p: Texture2D = m.get_shader_parameter("picture") if what == "land.gdshader" else null
	var id := p.resource_path.get_file().get_basename() if p else ""
	m.shader = real
	m.set_shader_parameter("kind", {"u": 5, "p": 3, "f": 4}.get(what[0], {"wood": 1, "mat": 2}.get(id, 0)))
	m.set_shader_parameter("gloss", 1.0 if id in ["crystal", "ice"] else 0.0)
	m.set_shader_parameter("lava", 1.0 if id == "lava" else 0.0)
	if what == "land.gdshader" and not id in ["wood", "mat", ""] and not "card" in id:
		m.set_shader_parameter("detail", pic("stone"))
		m.set_shader_parameter("stony", 0.15 if id == "crystal" else 0.3 if id == "lava" else 0.8)
	if LOTS.has(id) and pic(id):
		var q: Array = LOTS[id]
		m.set_shader_parameter("ground", pic(id))
		m.set_shader_parameter("lot", Vector4(q[0], q[1], q[2], q[3]) / 2048.0)
	if id == "wood":
		m.set_meta("wood", p)
		m.set_shader_parameter("picture", pic("wood"))
		m.set_shader_parameter("relief", pic("wood_h"))

func turn(real_: bool, soft: bool) -> void:
	on = real_
	for m: ShaderMaterial in old:
		m.shader = real if on else old[m]
		if m.has_meta("wood"):
			m.set_shader_parameter("picture", pic("wood") if on else m.get_meta("wood"))
	for n in bare:
		if is_instance_valid(n):
			n.visible = not on
	for f: Array in flames:
		f[0].mesh = f[3] if on else f[1]
		f[0].material_override = f[4] if on else f[2]
		if on:
			f[0].rotation = Vector3.ZERO
			f[0].scale = Vector3.ONE * float(f[0].get_meta("size")) * 0.95
	(lamp.get_parent().find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment = env if on else was
	lamp.transform = lamp_was
	if on:
		lamp.look_at_from_position(Vector3(-5.5, 6, -2.4), Vector3.ZERO)
	lamp.shadow_blur = 2.5 if on else 1.2
	lens.visible = on and soft
