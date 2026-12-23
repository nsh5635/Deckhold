extends MeshInstance3D
# Transient presentation only. Never queues or resolves damage.
const Motion = preload("archer_motion.gd")
const Guard = preload("garrison.gd")
const TICKS = Motion.FLIGHT
const LENGTH = .51
var shooter:int
var target_id:int
var action:String
var elapsed:int
var start:Vector3
var end:Vector3
var size_factor:float

func launch(e,origin:Vector3,target:Vector3):
	mesh = Guard._mesh("arrow")
	material_override = Guard._material()
	layers = 3
	shooter = e.id
	target_id = e.target_id
	action = e.attack_name()
	elapsed = e.phase_elapsed
	start = origin
	aim(target)
	size_factor = clampf(start.distance_to(end)*.85,.6,2.25)
	start = start.move_toward(end,minf(.49,start.distance_to(end)*.23))
	present(0.)

func matches(e,age:int)->bool:
	return e.attack_name()==action and e.target_id==target_id and e.phase_elapsed==elapsed+age

func aim(point:Vector3):
	end = point+Vector3.UP*1.05

func present(age:float):
	var u := clampf(age/TICKS,0.,1.)
	var lift := minf(.38,start.distance_to(end)*.085)
	var path := end-start
	var velocity := path+Vector3.UP*(4.*lift*(1.-2.*u))
	var axis := velocity.normalized()
	if axis.length_squared()<.5: axis = Vector3.BACK
	var up := Vector3.RIGHT if absf(axis.y)>.99 else Vector3.UP
	basis = Basis.looking_at(axis,up,true).scaled(Vector3.ONE*size_factor)
	var head := start.lerp(end,u)+Vector3.UP*(4.*lift*u*(1.-u))
	position = head-basis.z*LENGTH

func tip()->Vector3:
	return position+basis.z*LENGTH
