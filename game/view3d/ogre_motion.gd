extends RefCounted
const Ogre = preload("ogre_mesh.gd")

# Follow the baked two-handed heavy timing with a wider swing for the giant.
static func strike(rig,p:Dictionary,tick:float,t:Dictionary):
	var hit:float = t.hit_ticks[0]
	var wind := smoothstep(0.,hit-5.,tick)
	var swing := smoothstep(hit-5.,hit,tick)
	var recover := smoothstep(hit+2.,t.total-1.,tick)
	var weight := wind*(1.-recover)
	var source:Dictionary = rig.sample("heavy",.5*clampf(tick/hit,0.,1.))
	for i in [0,1,2,9,10,12,13]:
		p.q[i] = p.q[i].slerp(source.q[i],weight*.17)
	var lean := lerpf(-.54,.72,swing)*weight
	p.q[1] = Quaternion(Vector3.RIGHT,lean)*p.q[1]
	p.q[2] = Quaternion(Vector3.RIGHT,.31+.64*lean)
	p.p.y -= (.06*sin(PI*wind)+.121*swing*weight)/rig.S
	p.p.z += lerpf(-.082,.14,swing)*weight/rig.S
	p.merge({"phase":-.03,"stride":0.,"ik":weight,"wind":wind,"swing":swing,"recover":recover})

const CATCH = [26.,32.] # the left hand lets go for the sweep and is back on the bone here

# One-handed sweep from the right. Its end pose is the start of the slam.
static func sweep(rig,p:Dictionary,tick:float,t:Dictionary):
	var hit:float = t.hit_ticks[0]
	var wind := smoothstep(0.,hit-5.,tick)
	var swing := smoothstep(hit-5.,hit+5.,tick)*2. # 1 at contact, 2 at the end of the arc
	var back := smoothstep(hit+6.,t.total-1.,tick)
	var weight := wind*(1.-back)
	p.q[1] = Quaternion(Vector3.UP,lerpf(-.58,.5,swing*.5)*weight)*Quaternion(Vector3.RIGHT,lerpf(-.12,.3,minf(swing,1.))*weight)*p.q[1]
	p.q[2] = Quaternion(Vector3.UP,lerpf(.4,-.35,swing*.5)*weight)*p.q[2]
	p.p.y -= .07*weight/rig.S
	p.p.z += lerpf(-.05,.1,minf(swing,1.))*weight/rig.S
	p.merge({"phase":-.03,"stride":0.,"ik":weight,"sweep":swing,"wind":wind,"back":back,
		"hold":1.-smoothstep(0.,3.,tick)+smoothstep(CATCH[0],CATCH[1],tick)})

static func _shaft(yaw:float,rise:float)->Basis:
	var x := Vector3(sin(yaw)*cos(rise),sin(rise),cos(yaw)*cos(rise))
	var y := Vector3.UP.slide(x).normalized()
	return Basis(x,y,x.cross(y))

# The right fist leads and the bone follows it round the front of the body.
static func sweep_path(p:Dictionary,rest:Transform3D)->Transform3D:
	var x := rest.basis.x
	var yaw := atan2(x.x,x.z)
	var rise := asin(clampf(x.y,-1.,1.))
	var away:float = p.wind*(1.-p.back)
	var roll := Quaternion.IDENTITY.slerp((_shaft(yaw,rise).inverse()*rest.basis).get_rotation_quaternion(),1.-away)
	var a:float = minf(p.sweep,1.)
	var b:float = maxf(p.sweep-1.,0.)
	var hit := Vector3(0,.47,.98)-_shaft(.5,-.04).x*Ogre.GRIP
	var fist := Vector3(-.76,1.0,-.02).lerp(hit,a).lerp(Vector3(.2,.72,.7),b)
	yaw = lerpf(yaw,lerpf(lerpf(-2.25,.5,a),1.75,b),away)
	rise = lerpf(rise,lerpf(lerpf(.62,-.04,a),.22,b),away)
	var turn := _shaft(yaw,rise)
	fist = (rest*(Vector3.LEFT*Ogre.GRIP)).lerp(fist,away)
	return Transform3D(turn*Basis(roll),fist+turn.x*Ogre.GRIP)

static func swing_path(xf:Array,p:Dictionary,rest:Transform3D)->Transform3D:
	var lift:float = p.wind*(1.-p.swing)
	var down:float = p.swing*(1.-p.recover)
	var center:Vector3 = (xf[3].origin+xf[6].origin)*.5
	var raised := center+Vector3(0,.908,.112)
	var impact := Vector3(0,.39,1.01)
	var pos := rest.origin*(1.-lift-down)+raised*lift+impact*down
	# Keep the shaft out in front of the nose until it clears the hair.
	pos.z += .365*sin(PI*lift)
	pos.y += .23*sin(PI*p.swing)
	var turn := Basis(Vector3.BACK,.49*(1.-lift-down))
	return Transform3D(turn,pos)

static func grip(rig,xf:Array,p:Dictionary):
	var club:Transform3D = xf[1]*Transform3D(Basis(Vector3.UP,.19)*Basis(Vector3.BACK,.49),Vector3(0,-.061,.475))
	if p.has("sweep"): club = sweep_path(p,club)
	elif p.has("wind"): club = swing_path(xf,p,club)
	# Keep both double knobs above the floor throughout the tumble.
	var bottom := club.origin.y-Ogre.END*absf(club.basis.x.y)-.093*absf(club.basis.y.y)-.16
	club.origin.y -= minf(0.,bottom)
	xf[16] = club
	for a in [3,6]:
		var s := 1. if a==3 else -1.
		var shoulder:Vector3 = xf[a].origin
		var hand := club*Vector3(s*Ogre.GRIP,0,0)
		var turn := club.basis
		var free:float = 1.-p.get("hold",1.) if a==3 else 0.
		if free>0.: # balance with the open hand
			var out:float = lerpf(-.1,.32,clampf(1.-p.sweep,0.,1.))
			hand = hand.lerp(shoulder+Vector3(.46,-.3,out),free)
			turn = Basis(club.basis.get_rotation_quaternion().slerp(Quaternion(Vector3.UP,.5),free))
		var d := hand-shoulder
		# The shoulder girdle rises and reaches with the hands.
		shoulder += d.normalized()*maxf(0.,d.length()-2.*rig.profile.upper+.004)
		xf[a].origin = shoulder
		d = hand-shoulder
		var pole := Vector3(s,-.74,-.34).slide(d.normalized()).normalized()
		var elbow := shoulder+d*.5+pole*sqrt(maxf(0.,rig.profile.upper**2-d.length_squared()*.25))
		xf[a].basis = Basis(rig._point(a,elbow-shoulder))
		xf[a+1] = Transform3D(Basis(rig._point(a+1,hand-elbow)),elbow)
		xf[a+2] = Transform3D(turn,hand)
