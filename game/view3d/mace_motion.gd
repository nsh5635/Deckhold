extends RefCounted

# Reflect the baked UAL1 Sword_Attack and UAL2 Sword_Heavy_B through the YZ
# plane. Override the grip for the short handle and hold the contact frame.
static func strike(rig,p:Dictionary,tick:float,t:Dictionary,slam:bool):
	var hit:float = t.hit_ticks[0]
	var dt := tick-hit
	var source := "heavy" if slam else "attack"
	var wind := smoothstep(0.,hit-4.,tick)
	var swing := smoothstep(-4.,0.,dt)
	var release := smoothstep(hit+2.,t.total-1.,tick)
	var weight := wind*(1.-release)
	var clip:Dictionary = rig.sample(source,.5*clampf((tick-2.)/(hit-2.),0.,1.))
	for pair in [[0,0],[1,1],[2,2],[3,6],[4,7],[6,3],[7,4],[9,12],[10,13],[12,9],[13,10]]:
		var q:Quaternion = clip.q[pair[1]]
		var i:int = pair[0]
		p.q[i] = p.q[i].slerp(Quaternion(q.x,-q.y,-q.z,q.w),weight*(.12 if i>=9 else .43))
	var lean := lerpf(-.53 if slam else -.34,.72 if slam else .27,swing)
	p.q[1] = p.q[1].slerp(Quaternion(Vector3.UP,lerpf(.6,-.52,swing))*Quaternion(Vector3.RIGHT,lean),weight*.86)
	p.q[2] = Quaternion(Vector3.RIGHT,.364+lean*weight)
	p.p.y -= (.102 if slam else .026)*weight*swing/rig.S
	p.p.z += lerpf(-.05,.104,swing)*weight/rig.S
	# Both feet support the crouch and push back up during recovery.
	p.merge({"phase":-.03,"stride":0.,"ik":weight})
	var arm := Vector3(.81,.89,-.32) if slam else Vector3(1,.22,-.51)
	var end := Vector3(-.28,-.72 if slam else -.21,1)
	for i in [3,4]:
		var dir := arm.slerp(end,swing)
		dir.x += .46*sin(PI*swing)
		p.q[i] = p.q[i].slerp(rig._point(i,dir),weight)
	var raised := Vector3(.12,1,-.44) if slam else Vector3(.85,.77,-.35)
	var axis := raised.slerp(Vector3(-.24,-.76 if slam else -.31,1),swing)
	axis.x += .58*sin(swing*PI)
	p.q[5] = p.q[5].slerp(Quaternion(Vector3.UP,axis.normalized()),weight)
	p.q[6] = p.q[6].slerp(rig._point(6,Vector3(-.89,-1,-.29)),weight)
	p.q[7] = p.q[7].slerp(rig._point(7,Vector3(-.5,-.38,1)),weight)
	p.q[8] = p.q[8].slerp(Quaternion(Vector3.UP,-1.29),weight)

static func contact(xf:Array,tick:float,hit:float,slam:bool,length:float):
	var weight := smoothstep(hit-2.,hit,tick)*(1.-smoothstep(hit+2.,hit+8.,tick))
	var hand:Transform3D = xf[5]
	var aim := Vector3(0,.166 if slam else .44,0)-hand.origin
	aim.z = sqrt(maxf(.001,length*length-aim.x**2-aim.y**2))
	var turn := Quaternion(hand.basis.y,aim.normalized())
	xf[5].basis = Basis(Quaternion.IDENTITY.slerp(turn,weight))*hand.basis
