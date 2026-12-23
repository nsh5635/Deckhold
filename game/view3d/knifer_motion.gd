extends RefCounted
const Mesh3 = preload("knifer_mesh.gd")

# Broad side of the dagger stays level so the blade reads from above.
static func aim(dir:Vector3)->Quaternion:
	var down := -dir.normalized() # the blade is built along -Y
	var x := Vector3.UP.cross(dir).normalized()*-1.
	return Basis(x,down,x.cross(down)).get_rotation_quaternion()

static func base(rig,q:Array):
	for i in [9,10,12,13]: q[i] = rig._point(i,Vector3(.09 if i<12 else -.09,-1,0))
	q[2] = Quaternion(Vector3.RIGHT,.12)
	q[3] = rig._point(3,Vector3(.72,-1,-.05))
	q[4] = rig._point(4,Vector3(.25,-.62,.85))
	q[5] = Quaternion(Vector3.UP,.72)
	q[6] = rig._point(6,Vector3(-.8,-1,.02))
	q[7] = rig._point(7,Vector3(-.52,-.72,.55))
	q[8] = aim(Vector3(-.5,-.4,.75))

# Reverse-grip stab: coil with the dagger by the ear, lunge, drive it down.
static func strike(rig,p:Dictionary,tick:float,t:Dictionary):
	var hit:float = t.hit_ticks[0]
	var wind := smoothstep(0.,hit-2.5,tick)
	var swing := smoothstep(hit-2.5,hit,tick)
	var weight := wind*(1.-smoothstep(hit+3.,t.total-1.,tick))
	p.q[1] = p.q[1].slerp(Quaternion(Vector3.UP,lerpf(-.62,.62,swing))*Quaternion(Vector3.RIGHT,lerpf(-.16,.42,swing)),weight)
	p.q[2] = p.q[2].slerp(Quaternion(Vector3.UP,lerpf(.5,-.5,swing)),weight)
	p.p.z += lerpf(-.05,.15,swing)*weight/rig.S
	p.p.y -= lerpf(.03,.045,swing)*weight/rig.S
	p.merge({"phase":.18,"stride":.2*weight,"ik":weight})
	var over := sin(PI*swing)
	p.q[6] = p.q[6].slerp(rig._point(6,Vector3(-.75,.75,-.05).lerp(Vector3(.12,.1,1.),swing)+Vector3.UP*.4*over),weight)
	p.q[7] = p.q[7].slerp(rig._point(7,Vector3(.05,1.,.25).lerp(Vector3(.1,-.12,1.),swing)+Vector3.UP*.5*over),weight)
	p.q[8] = p.q[8].slerp(aim(Vector3(.05,-.45,.9).lerp(Vector3(.05,-.35,1.),swing)),weight)
	p.q[3] = p.q[3].slerp(rig._point(3,Vector3(.8,-.7,.35).lerp(Vector3(.95,-.8,-.35),swing)),weight)
	p.q[4] = p.q[4].slerp(rig._point(4,Vector3(-.1,-.1,1.).lerp(Vector3(.5,-.6,.5),swing)),weight)

# At contact the tip sits on the line to the enemy.
static func contact(rig,xf:Array,tick:float,hit:float):
	var weight := smoothstep(hit-1.5,hit,tick)*(1.-smoothstep(hit+2.,hit+6.,tick))
	var hand:Transform3D = xf[8]
	var reach:Vector3 = hand.basis*(rig.blade_b-rig.J[8])
	var want := Vector3(0,.4,0)-hand.origin
	want.z = sqrt(maxf(.001,reach.length_squared()-want.x**2-want.y**2))
	xf[8].basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(reach.normalized(),want.normalized()),weight))*hand.basis
