extends SceneTree
const Unit = preload("res://game/view3d/unit_model.gd")
var out := ProjectSettings.globalize_path("res://../3d_test/out2/")
var vp := SubViewport.new()
var cam: Camera3D
var hero
var title := Label.new()
var stage := Node3D.new()

func _initialize():
	call_deferred("_run")

func _run():
	vp.size = Vector2i(896,896)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	vp.add_child(stage)
	vp.add_child(title)
	title.position = Vector2(22,12)
	title.add_theme_font_size_override("font_size",46)
	title.add_theme_color_override("font_color",Color("#234338"))
	_stage()
	_set_unit("goblin_warrior",false)
	await process_frame
	var sheet := Image.create_empty(1792,896,false,Image.FORMAT_RGB8)
	var src := Image.load_from_file(out+"../input/goblin_painted.png")
	src.convert(Image.FORMAT_RGB8)
	_put(sheet,src,0,0)
	_put(sheet,await _shot(-.68,.105,1.255,.483),1,0)
	_save(sheet,"goblin_likeness")
	if "quick" in OS.get_cmdline_user_args():
		quit()
		return
	sheet = Image.create_empty(1920,960,false,Image.FORMAT_RGB8)
	for i in 8:
		_put(sheet,await _shot(i*TAU/8,.19,1.63,.52,480),i%4,i/4)
	_save(sheet,"goblin_turn")
	var teams := Image.create_empty(2048,512,false,Image.FORMAT_RGB8)
	for j in 2:
		var id:String = ["goblin_warrior","swordsman"][j]
		for i in 2:
			_set_unit(id,i==0)
			_put(teams,await _shot(-.68 if j==0 else .55,.19,1.55,.56,512),2*j+i,0)
		var timing:Dictionary = hero.rig.timing
		sheet = Image.create_empty(4*340,timing.size()*340,false,Image.FORMAT_RGB8)
		var row := 0
		for key in timing:
			var t:Dictionary = timing[key]
			var end:float = t.total-1
			var ticks := [0.,round(end*.33),round(end*.66),end]
			if t.has("period"):
				var h:float = t.hit_ticks[0]
				ticks = [h-3,h,t.hit_ticks[-1] if key=="special" else h+2,end]
				if key=="spin": ticks = [0,2,4,end]
			for i in 4:
				hero.show_pose(key,ticks[i])
				title.text = "%s    %02d / %02d" % [key,ticks[i],t.total]
				_put(sheet,await _shot(-.94,.32,2.08,.605,340),i,row)
			row += 1
		title.text = ""
		_save(sheet,"poses_goblin" if j==0 else "poses_swordsman")
	_save(teams,"teams")
	quit()

func _set_unit(id,blue):
	if hero: hero.free()
	hero = Unit.new(id,blue)
	stage.add_child(hero)
	print(id," triangles ",hero.rig.model.tris())

func _put(sheet,img,x,y):
	sheet.blit_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(x,y)*img.get_size())

func _save(sheet,file):
	print(file," ",sheet.save_png(out+file+".png"))
	if "small" in OS.get_cmdline_user_args():
		sheet.resize(sheet.get_width()/2,sheet.get_height()/2,Image.INTERPOLATE_LANCZOS)
		sheet.save_png(out+file+"_small.png")

func _shot(yaw,pitch,size,height,width=896):
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	var center := Vector3(-.017,height,-.017)
	cam.position = center+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*3.
	cam.look_at(center)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if width!=896: img.resize(width,width,Image.INTERPOLATE_LANCZOS)
	return img

func _stage() -> void:
	var env := Environment.new()
	var sky := Sky.new(); var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(.45,.62,.85); ps.sky_horizon_color = Color(.95,.93,.85); ps.ground_horizon_color = Color(.75,.80,.62); ps.ground_bottom_color = Color(.32,.42,.24)
	sky.sky_material = ps; env.sky = sky; env.background_mode = Environment.BG_COLOR; env.background_color = Color(.76,.89,.81)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = .78
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; env.tonemap_white = 1.6
	var we := WorldEnvironment.new(); we.environment = env; stage.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.68,-1.22,0); sun.light_color = Color(1,.95,.84); sun.light_energy =  1.34
	sun.shadow_enabled = false; sun.shadow_blur = 1.6; sun.shadow_bias = .03; sun.shadow_normal_bias = .8; sun.directional_shadow_max_distance = 14; sun.shadow_opacity = .75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; stage.add_child(sun)
	cam = Camera3D.new(); cam.fov = 26; stage.add_child(cam)

	var plane := PlaneMesh.new()
	plane.size = Vector2(80,80)
	var floor_mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
vec3 col=vec3(.81,.914,.856);
vec2 d=p.xz-vec2(.07,-.04);
float shade=exp(-dot(d*d,vec2(9.,18.)));
float contact=exp(-dot(p.xz*p.xz,vec2(25.,62.)));
ALBEDO=col-vec3(.17,.14,.105)*shade-vec3(.19,.18,.16)*contact;
}"""
	floor_mat.shader = shader
	plane.material = floor_mat
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = plane
	stage.add_child(floor_node)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-.45,2.2,0)
	rim.light_color = Color("#9dd6ff")
	rim.light_energy = 1.46
	stage.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-.29,.07,0)
	fill.light_color = Color("#e0efff")
	fill.light_energy = 1.05
	stage.add_child(fill)