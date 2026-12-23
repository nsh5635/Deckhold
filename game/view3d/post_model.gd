extends Node3D
# Watch post (card W7): a slim stone tower with a lit lantern room under a team
# coloured roof. View only; every motion is a function of the ticks passed in.
const Parts = preload("scenery.gd")
const S = 1.04
const LANTERN = 2.08
const SINK = 14. # ticks to fall down
var glow := StandardMaterial3D.new()
var body := Node3D.new()

func _init(team:int):
	add_child(body)
	var parts := Parts.new(23)
	var wall := Color("#d4c39d")
	var dark := Color("#58463b")
	var cloth:Color = Parts.TEAM[team]
	parts.put("round",Vector3.UP*.1,Vector3(1.62,.2,1.62)*S,wall.darkened(.2))
	parts.put("round",Vector3.UP*.8*S,Vector3(1.12,1.5,1.12)*S,wall.darkened(.24))
	for i in 7: # courses of stone, slimmer towards the top
		var r := .6-.018*i
		for j in 11:
			var a := TAU*(j+.5*(i%2))/11
			parts.put("box",Vector3(sin(a)*r,.24+i*.205,cos(a)*r)*S,Vector3(.32,.195,.1)*S,wall.darkened(parts.rng.randf_range(0.,.1)),Vector3(0,a,0))
	parts.put("round",Vector3.UP*1.68*S,Vector3(1.5,.13,1.5)*S,wall)
	parts.put("round",Vector3.UP*1.77*S,Vector3(1.4,.07,1.4)*S,cloth)
	for i in 6: # posts of the lantern room
		var a := TAU*(i+.5)/6
		parts.put("box",Vector3(sin(a)*.58,2.14,cos(a)*.58)*S,Vector3(.11,.74,.11)*S,wall.darkened(.3),Vector3(0,a,0))
	parts.put("round",Vector3.UP*2.53*S,Vector3(1.24,.08,1.24)*S,wall.darkened(.1))
	parts.put("fir",Vector3.UP*2.98*S,Vector3(1.3,.88,1.3)*S,cloth)
	parts.put("round",Vector3.UP*3.5*S,Vector3(.05,.5,.05)*S,Color("#a77132"))
	parts.put("box",Vector3(.19,3.63,0)*S,Vector3(.36,.22,.04)*S,cloth.lightened(.1))
	for side in [-1,1]: # a door on the near and on the far side
		parts.put("box",Vector3(0,.42,.6*side)*S,Vector3(.4,.6,.14)*S,dark)
		parts.put("round",Vector3(0,.72,.6*side)*S,Vector3(.4,.14,.4)*S,dark,Vector3(PI/2,0,0))
		parts.put("box",Vector3(0,1.25,.56*side)*S,Vector3(.16,.3,.1)*S,Color("#ffd873"))
	parts.flush(body)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lamp := MeshInstance3D.new()
	lamp.mesh = Parts.shape_mesh("ball")
	lamp.material_override = glow
	lamp.scale = Vector3(.98,.62,.98)*S
	lamp.position.y = LANTERN*S
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(lamp)
	glow.albedo_color = Color("#ffd873")

func muzzle()->Vector3:
	return position+Vector3.UP*LANTERN*S

## `age` ticks since it was placed, `build` ticks until it works, `gone` ticks
## since it fell (-1 = standing). False once nothing is left to show.
func present(age:float,build:float,gone:float,now:float)->bool:
	var up := smoothstep(0.,1.,clampf(age/maxf(1.,build),0.,1.))
	body.position.y = -4.2*(1.-up)
	body.rotation.z = 0.
	glow.albedo_color = Color("#ffd873").lerp(Color("#ff9d3c"),.3+.3*sin(now*.35))
	if gone>=0.:
		var k := clampf(gone/SINK,0.,1.)
		body.position = Vector3(sin(gone*2.7)*.05*(1.-k),-4.2*k*k,0)
		body.rotation.z = .16*k
	return gone<SINK
