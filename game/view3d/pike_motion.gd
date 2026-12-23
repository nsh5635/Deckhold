extends RefCounted
const Mesh3 = preload("pike_mesh.gd")

static func base(rig,q:Array):
	for i in [9,10,12,13]: q[i] = rig._point(i,Vector3.DOWN)
	q[2] = Quaternion(Vector3.RIGHT,.36)
	q[3] = rig._point(3,Vector3(.8,-1,.2))
	q[4] = rig._point(4,Vector3(.35,-.25,1))
	q[5] = Quaternion(Vector3.UP,Vector3(.08,1,.1).normalized())
	q[6] = rig._point(6,Vector3(-.7,-1,.05))
	q[7] = rig._point(7,Vector3(.1,-.5,1))
	q[8] = Quaternion(Vector3.UP,-.5)

# The spear comes down level, draws back past the hip and is driven straight in
# behind the shield.
static func strike(rig,p:Dictionary,tick:float,t:Dictionary):
	var hit:float = t.hit_ticks[0]
	var wind := smoothstep(0.,hit-3.5,tick)
	var thrust := smoothstep(hit-3.,hit,tick)
	var weight := wind*(1.-smoothstep(hit+3.,t.total-1.,tick))
	p.q[1] = p.q[1].slerp(Quaternion(Vector3.UP,lerpf(.62,-.45,thrust))*Quaternion(Vector3.RIGHT,lerpf(-.04,.26,thrust)),weight)
	p.q[2] = p.q[2].slerp(Quaternion(Vector3.UP,lerpf(-.5,.36,thrust))*Quaternion(Vector3.RIGHT,.3),weight)
	p.p.z += lerpf(-.07,.12,thrust)*weight/rig.S
	p.p.y -= .035*weight/rig.S
	p.merge({"phase":-.03,"stride":0.,"ik":weight})
	p.q[3] = p.q[3].slerp(rig._point(3,Vector3(.75,-.62,-.75).lerp(Vector3(.1,-.8,.75),thrust)),weight)
	p.q[4] = p.q[4].slerp(rig._point(4,Vector3(.1,-.12,1.).lerp(Vector3(-.12,.1,1.),thrust)),weight)
	p.q[5] = p.q[5].slerp(Quaternion(Vector3.UP,Vector3(-.12,lerpf(.1,-.04,thrust),1.).normalized()),weight)
	p.q[6] = p.q[6].slerp(rig._point(6,Vector3(-.75,-.8,.45).lerp(Vector3(-1.,-.75,-.1),thrust)),weight)
	p.q[7] = p.q[7].slerp(rig._point(7,Vector3(.35,-.1,1.)),weight)
	p.q[8] = p.q[8].slerp(Quaternion(Vector3.UP,-.25),weight)

# The point meets the enemy level with the chest.
static func contact(rig,xf:Array,tick:float,hit:float):
	var weight := smoothstep(hit-2.,hit,tick)*(1.-smoothstep(hit+2.,hit+7.,tick))
	var hand:Transform3D = xf[5]
	var aim := Vector3(0,.4,0)-hand.origin
	aim.z = sqrt(maxf(.001,Mesh3.REACH**2-aim.x**2-aim.y**2))
	var turn := Quaternion(hand.basis.y.normalized(),aim.normalized())
	xf[5].basis = Basis(Quaternion.IDENTITY.slerp(turn,weight))*hand.basis
