extends RefCounted
func pic(p: String) -> Texture2D:
	var i := Image.load_from_file(p)
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)
func apply(main: Node) -> void:
	var dir := OS.get_environment("HOME") + "/trial/"
	var real := Shader.new()
	real.code = FileAccess.get_file_as_string(dir + "real.gdshader")
	var done := {}
	for n: Node in main.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).material_override as ShaderMaterial
		if not m or done.has(m) or not m.shader:
			continue
		done[m] = true
		var what: String = m.shader.resource_path.get_file()
		if what == "glow.gdshader":
			m.set_shader_parameter("strength", 0.0)
			(n as Node3D).visible = false
		if what == "flag.gdshader":
			n.set_instance_shader_parameter("cloth", n.get_instance_shader_parameter("tint"))
		if not what in ["land.gdshader", "prop.gdshader", "flag.gdshader"]:
			continue
		var p: Texture2D = m.get_shader_parameter("picture") if what == "land.gdshader" else null
		var of := p.resource_path.get_file() if p else ""
		m.shader = real
		m.set_shader_parameter("gain", Vector3.ONE)
		m.set_shader_parameter("gloss", 1.0 if of in ["crystal.jpg", "ice.jpg"] else 0.0)
		m.set_shader_parameter("lava", 1.0 if of == "lava.jpg" else 0.0)
		m.set_shader_parameter("kind", 3 if what[0] == "p" else 4 if what[0] == "f" else 1 if of == "wood.jpg" else 2 if of == "mat.jpg" else 0)
		if of == "wood.jpg":
			m.set_shader_parameter("picture", pic(dir + "tex/wood.png"))
			m.set_shader_parameter("relief", pic(dir + "tex/wood_h.png"))
	for n: Node in main.find_children("*", "MeshInstance3D", true, false): # flags share nothing
		var m := (n as MeshInstance3D).material_override as ShaderMaterial
		if m and m.shader == real and m.get_shader_parameter("kind") == 4:
			n.set_instance_shader_parameter("cloth", n.get_instance_shader_parameter("tint") if n.get_instance_shader_parameter("tint") else Color.WHITE)
	for l: DirectionalLight3D in main.find_children("*", "DirectionalLight3D", true, false):
		l.look_at_from_position(Vector3(-5.5, 6, -2.4), Vector3.ZERO)
		l.shadow_blur = 2.5
	var env: Environment = (main.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	env.background_color = Color("0b0807")
	env.fog_enabled = false
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.85
	if OS.has_environment("NOLENS"): return
	var c := CanvasLayer.new()
	c.layer = 90
	var q := ColorRect.new()
	q.set_anchors_preset(Control.PRESET_FULL_RECT)
	var lens := ShaderMaterial.new()
	lens.shader = Shader.new()
	lens.shader.code = FileAccess.get_file_as_string(dir + "lens.gdshader")
	q.material = lens
	c.add_child(q)
	main.add_child(c)
