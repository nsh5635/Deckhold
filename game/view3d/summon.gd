extends Node3D
# How a unit arrives while its deploy delay runs: the played card drops flat on the
# ground, the unit rises out of its picture and the card burns away into sparks.
# Only a picture: the rules decide when the unit may move and fight.
const FACE = "res://game/art/cards/face/%s.png"
const CardFace = preload("res://game/view/hud/card_face.gd")
const AFTER := 9. # ticks the sparks stay once the unit is ready
const SPARKS := 18
const GOLD := Color("#ffe08a")
static var shaders := {}
var delay:float
var size:float
var card:MeshInstance3D
var pillar:MeshInstance3D
var sparks := MultiMeshInstance3D.new()

func _init(e,color:Color):
	delay = maxf(1.,e.deploy_left)
	size = {"small":1.,"medium":1.25,"large":1.8}.get(e.def.get("size_class","medium"),1.25)
	var flat := PlaneMesh.new()
	flat.size = Vector2(1.32,1.84)*size
	card = _mesh(flat,"card")
	card.material_override.set_shader_parameter("face",load(FACE%CardFace.FACES[e.card_id]))
	card.material_override.set_shader_parameter("tint",color)
	var tube := CylinderMesh.new()
	tube.height = 3.6
	tube.top_radius = size*.62
	tube.bottom_radius = size*.5
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 24
	tube.rings = 1
	pillar = _mesh(tube,"light")
	pillar.position.y = 1.8
	pillar.material_override.set_shader_parameter("tint",color.lightened(.35))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = .075
	ball.height = .15
	ball.radial_segments = 6
	ball.rings = 3
	mm.mesh = ball
	mm.instance_count = SPARKS
	sparks.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GOLD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sparks.material_override = mat
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)

func _mesh(mesh:Mesh,kind:String)->MeshInstance3D:
	if not shaders.has(kind):
		shaders[kind] = Shader.new()
		shaders[kind].code = CODE[kind]
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = shaders[kind]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func over(age:float)->bool:
	return age>=delay+AFTER

# Everything follows from the age in ticks.
func present(age:float):
	var u := clampf(age/delay,0.,1.)
	var gone := clampf((age-delay)/AFTER,0.,1.)
	var fall := smoothstep(0.,.28,u)
	card.position.y = .035+2.6*(1.-fall)
	card.rotation = Vector3(-1.1*(1.-fall),.5*(1.-fall),0)
	card.material_override.set_shader_parameter("burn",smoothstep(.6,1.,u)*.7+gone*.6)
	var light := smoothstep(.22,.45,u)*(1.-smoothstep(.75,1.,u)*.6)*(1.-gone)*.6
	pillar.material_override.set_shader_parameter("power",light)
	pillar.visible = light>.01
	for i in SPARKS:
		var a := i*2.4
		var k := (age/delay-.35-.5*fmod(i*.37,1.))/.6
		var out := size*(.25+.65*fmod(i*.61,1.))
		var s := sin(PI*clampf(k,0.,1.))
		sparks.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*maxf(.001,s)),
				Vector3(sin(a)*out*.72,maxf(.05,k*2.1),cos(a)*out)))

# How the arriving unit stands at `age`: [height, size 0..1, tilt]. It starts lying
# in the picture and gets up.
func pose(age:float)->Array:
	var u := clampf(age/delay,0.,1.)
	var up := smoothstep(.34,.92,u)
	return [.05*(1.-up),maxf(.001,smoothstep(.28,.6,u)),-1.45*(1.-up)]

const CODE = {
"light":"""shader_type spatial;render_mode unshaded,blend_add,depth_draw_never,cull_disabled;
uniform vec4 tint:source_color;uniform float power=0.;
void fragment(){float ray=.75+.25*sin(UV.x*75.);
ALBEDO=tint.rgb*pow(clamp(UV.y*2.,0.,1.),1.6)*ray*power*.5;}""",
"card":"""shader_type spatial;render_mode unshaded,cull_disabled;
uniform sampler2D face:source_color;uniform vec4 tint:source_color;uniform float burn=0.;
float n(vec2 p){return fract(sin(dot(floor(p),vec2(12.99,78.23)))*43758.5);}
void fragment(){vec4 c=texture(face,UV);float h=n(UV*vec2(18.,25.))*.7+.3*UV.y;
if(c.a<.5||h<burn)discard;float glow=smoothstep(.12,0.,h-burn)*step(.001,burn);
vec2 e=min(UV,1.-UV);float rim=step(min(e.x*1.32,e.y*1.84),.075);
ALBEDO=mix(mix(c.rgb,tint.rgb,rim),vec3(1.4,1.2,.63),glow);}"""}
