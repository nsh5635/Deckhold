extends MeshInstance3D
# One ground decal per swing, even when every enemy in reach takes damage.
static var shader:Shader
var radius:float

func _init(r:float):
	radius = r
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*2.*r
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not shader:
		shader = Shader.new()
		shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float age = 0.;
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float a = atan(p.y,p.x+.00001);
	float t = clamp(age/10.,0.,1.);
	float front = .96 - .54*pow(max(0.,1.-t*4.),2.);
	float wave = 1.-smoothstep(.012,.054,abs(r-front));
	float bend = .15*sin(23.*r)+.075*sin(52.*r+sin(7.*a));
	float seam = abs(sin(5.*a+bend*3.))*r;
	float crack = (1.-smoothstep(.024,.107,seam))*smoothstep(.06,.18,r)*(1.-smoothstep(.65,.95,r));
	float cloud = .5+.23*sin(13.*a+2.*t)+.17*cos(19.*a-5.*r)+.1*sin(37.*a);
	float dust = (1.-smoothstep(.02,.25,abs(r-(.48+.44*t)-.12*cloud)))*cloud;
	float flash = (1.-smoothstep(0.,.24,t))*(1.-smoothstep(.1,.93,r));
	vec3 soil = mix(vec3(.14,.054,.018),vec3(1.,.69,.34),dust);
	ALBEDO = mix(soil,vec3(1.,.92,.55),max(wave,flash));
	ALPHA = max(max(wave,flash),max(crack,dust))*(1.-smoothstep(.38,1.,t))*(1.-smoothstep(.98,1.,r));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material_override = mat

func present(age:float):
	material_override.set_shader_parameter("age",age)
