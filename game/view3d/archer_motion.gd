extends RefCounted
const MeshData = preload("archer_mesh.gd")
const BOW = preload("res://game/art/units3d/bow.res")
const FLIGHT := 4

static func loaded(t:Dictionary,tick:float)->bool:
	for hit in t.hit_ticks:
		var release:float = hit-FLIGHT
		if tick>=release-6. and tick<release: return true
	return false

# Map the source motions onto the two release windows. Keep the grip positions
# constrained to the short arms and oversized hood of this rig.
static func prepare(rig,p:Dictionary,t:Dictionary,tick:float):
	var first:float = t.hit_ticks.front()-FLIGHT
	var last:float = t.hit_ticks.back()-FLIGHT
	var aim := smoothstep(0.,first-2.,tick)*(1.-smoothstep(last+1.,t.total-1.,tick))
	var u := clampf(tick/first,0.,1.)
	var source:Dictionary = rig.mix(rig.sample("notch",2.5*u),rig.sample("aim",u*2.4),smoothstep(.32,.86,u))
	var draw := smoothstep(first-6.,first-.75,tick)
	if tick>=first:
		source = rig.sample("shoot",(tick-first)*.075)
		draw = 0.
		if last>first and tick>=first+1.:
			var v := (tick-first)/(last-first)
			source = rig.mix(source,rig.sample("rapid",v*rig.clips.rapid.dur),smoothstep(0.,.35,v)*(1.-smoothstep(1.,1.4,v)))
			if tick<last: draw = smoothstep(first+2.,last-.85,tick)
	for i in [0,1,2,3,4,6,7,9,10,12,13]:
		p.q[i] = p.q[i].slerp(source.q[i],aim*.38)
	p.q[1] = p.q[1].slerp(Quaternion(Vector3.UP,-.92),aim*.94)
	p.q[2] = p.q[2].slerp(Quaternion(Vector3.RIGHT,.34),aim)
	p.aim = aim
	p.draw = draw
	p.recoil = 0.
	for hit in t.hit_ticks:
		p.recoil += sin(PI*clampf((tick-hit+FLIGHT)/2.,0.,1.))

static func finish(rig,xf:Array,p:Dictionary):
	var blend:float = p.get("aim",0.)
	if blend>0.:
		var grip:Vector3 = xf[3].origin+Vector3(-.13,-.008+.021*p.recoil,.268)
		var nock := grip+Vector3(-.127,.01,MeshData.REST.z-.162*p.draw)
		_arm(rig,xf,3,grip,Vector3.RIGHT,blend)
		_arm(rig,xf,6,nock-Vector3(.058*p.recoil,0,.126*p.recoil),Vector3.LEFT,blend)
	if blend>0.:
		xf[5].basis = xf[5].basis.slerp(Basis(Vector3.RIGHT,.31),blend)
	var rest:Vector3 = xf[5]*MeshData.REST
	if blend>0.: rest = rest.lerp(xf[8].origin,blend*smoothstep(0.,.35,p.draw))
	xf[16] = Transform3D(xf[5].basis,rest)

static func _arm(rig,xf:Array,i:int,goal:Vector3,pole:Vector3,blend:float):
	var start:Vector3 = xf[i].origin
	var d := goal-start
	var upper:float = rig.profile.upper
	var lower:float = rig.profile.lower
	var axis := d.normalized()
	var reach := clampf(d.length(),.02,upper+lower)
	var h := (upper*upper-lower*lower+reach*reach)/(2.*reach)
	var elbow := start+axis*h+pole.slide(axis).normalized()*sqrt(maxf(0.,upper*upper-h*h))
	for j in [i,i+1]:
		var a := start if j==i else elbow
		var b := elbow if j==i else goal
		xf[j] = xf[j].interpolate_with(Transform3D(Basis(rig._point(j,b-a)),a),blend)
	xf[i+2] = xf[i+2].interpolate_with(Transform3D(Basis.IDENTITY,goal),blend)