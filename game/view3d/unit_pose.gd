extends RefCounted
const MeshBuilder = preload("unit_mesh.gd")
const Loader = preload("res://game/data/units/unit_def_loader.gd")
const DATA = preload("res://game/art/units3d/motion.res")
const FPS = 30.
const HEAD_C = MeshBuilder.HEAD_C
const PLUME = MeshBuilder.PLUME
# Tiles per model unit on the battlefield. The walk stride follows it, so feet
# stay planted at any size.
const SCALE = 2.5
const PX_PER_UNIT = 24.*SCALE
var clips: Dictionary = DATA.get_meta("clips")
var model: MeshBuilder
var timing := {}
var J: Array
var S: float
var blade_a: Vector3
var blade_b: Vector3
var blade_width: Vector3
const ArcherMotion = preload("archer_motion.gd")
const ArcherMesh = preload("archer_mesh.gd")
const MaceMotion = preload("mace_motion.gd")
const MaceMesh = preload("mace_mesh.gd")
const OgreMotion = preload("ogre_motion.gd")
const KniferMotion = preload("knifer_motion.gd")
const PikeMotion = preload("pike_motion.gd")
const PROFILES = {
	"pikeman":{"shoulder":.19,"upper":.135,"lower":.125,"hip":.105,"sole":0.,"stars":false,"bow":false,"twist":.1,"lean":.07,"swing":[.12,.1],"walk":.38},
	"goblin_knifer":{"shoulder":.146,"upper":.135,"lower":.125,"hip":.088,"sole":0.,"stars":false,"bow":false,"twist":.2,"lean":.3,"swing":[.55,.3],"walk":.6},
	"bone_ogre":{"shoulder":.337,"upper":.347,"lower":.347,"hip":.214,"sole":0.,"stars":false,"bow":false,"twist":.11,"lean":.06,"swing":[0.,0.],"walk":.24},
	"mace_knight":{"shoulder":.257,"upper":.173,"lower":.161,"hip":.14,"sole":0.,"stars":false,"bow":false,"twist":.11,"lean":.07,"swing":[.11,.23],"walk":.24},
	"swordsman":{"shoulder":.135,"upper":.125,"lower":.115,"hip":.082,"sole":.004,"stars":false,"bow":false,"twist":.17,"lean":.09,"swing":[.42,.55],"walk":.65},
	"goblin_warrior":{"shoulder":.151,"upper":.145,"lower":.14,"hip":.102,"sole":0.,"stars":true,"bow":false,"twist":.13,"lean":.13,"swing":[.20,.12],"walk":.42},
	"wall_archer":{"shoulder":.198,"upper":.152,"lower":.147,"hip":.123,"sole":0.,"stars":false,"bow":true,"twist":.12,"lean":.085,"swing":[.35,.18],"walk":.35}
}
var profile:Dictionary
var ogre:bool
var knifer:bool
var mace:bool
var pike:bool
var goblin:bool
var stride: float

func _init(id:String):
	profile = PROFILES[id]
	goblin = id=="goblin_warrior"
	mace = id=="mace_knight"
	var builder = ArcherMesh if profile.bow else (MaceMesh if mace else MeshBuilder)
	ogre = id=="bone_ogre"
	if ogre: builder = OgreMotion.Ogre
	knifer = id=="goblin_knifer"
	if knifer: builder = KniferMotion.Mesh3
	pike = id=="pikeman"
	if pike: builder = PikeMotion.Mesh3
	model = builder.new({"rest":DATA.get_meta("rest")},profile)
	J = model.J
	S = model.S
	blade_a = model.blade_a
	blade_b = model.blade_b
	blade_width = model.blade_width
	var art := Loader.read_json(Loader.art_path(id))
	var data := Loader.read_json(Loader.DATA_DIR+id+".json")
	var ctx := {"art":art,"data":data,"out":{"sources":{},"errors":[]}}
	if profile.bow:
		clips = clips.duplicate()
		clips.merge(ArcherMotion.BOW.get_meta("clips"))
	if profile.bow or mace or ogre or knifer or pike:
		art = data.prototype
		var shared := Loader.read_json(Loader.art_path("swordsman"))
		for key in ["idle","hit","knockback","death"]:
			timing[key] = Loader.clip_timing({"art":shared,"data":data,"out":ctx.out},key)
		timing.knockback.total = int(data.states.knockback.fallback_ticks)
	for key in art.clips:
		timing[key] = Loader.clip_timing(ctx,key)
	for key in data.attacks:
		var attack:Dictionary = data.attacks[key]
		var t:Dictionary = timing[attack.clip].duplicate(true)
		var period:int = t.total
		for loop in range(1,int(attack.get("loops",1))):
			for hit in timing[attack.clip].hit_ticks:
				t.hit_ticks.append(loop*period+hit)
			t.total += period
		t.period = period
		timing[key] = t
	if ogre: timing.sweep = timing.attack.duplicate(true) # one-handed first blow of the pair
	if not timing.has("getup"):
		ctx.art = Loader.read_json(Loader.art_path("goblin_warrior"))
		timing.getup = Loader.clip_timing(ctx,"getup")
	stride = art.walk_speed_px_per_s*timing.walk.total/art.get("ticks_per_second",20.)/PX_PER_UNIT

func sample(key: String, t: float) -> Dictionary:
	var c: Dictionary = clips[key]
	t = fposmod(t, c.dur) if c.loop else clampf(t, 0.0, c.dur)
	var x := t * FPS
	var i := mini(int(x), c.f.size() - 1)
	return mix(c.f[i], c.f[mini(i + 1, c.f.size() - 1)], x - i)

static func mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0: return a.duplicate(true)
	var q := []
	for i in a.q.size(): q.append(a.q[i].slerp(b.q[i], w))
	return {"q": q, "p": a.p.lerp(b.p, w)}


func _base() -> Dictionary:
	var q := []
	for i in 15: q.append(Quaternion.IDENTITY)
	for side in 2:
		var sign_x := 1.0 if side == 0 else -1.0
		var a := 3+side*3
		for j in 2:
			var dir := Vector3(sign_x*(.87 if j == 0 else .40),-1,.14 if side == 0 else .46)
			q[a+j] = Quaternion((J[a+j+1]-J[a+j]).normalized(),dir.normalized())
		q[a+2] = q[a+1]
		var l := 9+side*3
		for j in 2:
			q[l+j] = Quaternion((J[l+j+1]-J[l+j]).normalized(),Vector3(sign_x*(.14 if goblin else .26),-1,0).normalized())
		q[l+2] = Quaternion(Vector3.UP,.27*sign_x)
	if knifer:
		KniferMotion.base(self,q)
		return {"p":J[0]/S,"q":q}
	if pike:
		PikeMotion.base(self,q)
		return {"p":J[0]/S,"q":q}
	if ogre:
		for i in [9,10,12,13]: q[i] = _point(i,Vector3.DOWN)
		q[2] = Quaternion(Vector3.RIGHT,.31)
		return {"p":J[0]/S,"q":q}
	if mace:
		for i in [9,10,12,13]: q[i] = _point(i,Vector3.DOWN)
		q[2] = Quaternion(Vector3.RIGHT,.364)
		q[3] = _point(3,Vector3(.53,-1,.12))
		q[4] = _point(4,Vector3(.14,-1,.58))
		q[5] = Quaternion(Vector3.UP,Vector3(.62,-.59,.68).normalized())
		q[6] = _point(6,Vector3(-.39,-1,-.60))
		q[7] = _point(7,Vector3(.12,-.55,1))
		q[8] = Quaternion(Vector3.UP,-1.06)
		return {"p":J[0]/S,"q":q}
	if profile.bow:
		for i in [9,10,12,13]:
			q[i] = _point(i,Vector3.DOWN)
		q[2] = Quaternion(Vector3.RIGHT,.36)
		q[3] = _point(3,Vector3(.61,-1,.37))
		q[4] = _point(4,Vector3(1,.43,.57))
		q[5] = Quaternion(Vector3.UP,1.26)
		q[6] = _point(6,Vector3(-.56,-1,0))
		q[7] = _point(7,Vector3(-.16,-1,.26))
		q[8] = q[7]
		return {"p":J[0]/S,"q":q}
	var axis := (blade_b-blade_a).normalized()
	var aim := Vector3(-.54,-.45,.81).normalized()
	var edge := Vector3(.60,-.78,.24).slide(aim).normalized()
	q[8] = (Basis(edge,aim,edge.cross(aim))*Basis(blade_width,axis,blade_width.cross(axis)).inverse()).get_rotation_quaternion()
	q[2] = Quaternion(Vector3.RIGHT,.21)
	if goblin:
		q[6] = _point(6,Vector3(-1.06,-1,-.30))
		q[7] = _point(7,Vector3(.64,-.51,-.28))
		q[8] = Quaternion(Vector3.RIGHT,-.34)*Quaternion(Vector3.BACK,.215)*Quaternion(Vector3.UP,-.11)
		q[3] = _point(3,Vector3(.49,-1,.08))
		q[4] = _point(4,Vector3(-.11,.81,1))
		q[5] = Quaternion(Vector3.UP,.43)
		q[2] = Quaternion(Vector3.RIGHT,.018)
	return {"p":J[0]/S,"q":q}


# Hips turn with the leading leg, chest and arms turn against them, weight
# leans forward. Bob is left to _plant(). Left foot is mid-stance at phase .2.
func _stride_body(p:Dictionary,phase:float):
	var left := cos((phase+.05)*TAU) # +1: left foot in front
	var twist:float = profile.twist
	p.q[0] = Quaternion(Vector3.UP,-twist*left)*p.q[0]
	p.q[1] = Quaternion(Vector3.UP,twist*1.25*left)*Quaternion(Vector3.RIGHT,profile.lean)*p.q[1]
	var right_arm:float = profile.swing[0]*left
	var left_arm:float = profile.swing[1]*left
	for i in [6,7]: p.q[i] = Quaternion(Vector3.RIGHT,-right_arm)*p.q[i]
	for i in [3,4]: p.q[i] = Quaternion(Vector3.RIGHT,left_arm)*p.q[i]
	p.q[8] = Quaternion(Vector3.RIGHT,-right_arm*.35)*p.q[8]

func _point(i:int,dir:Vector3)->Quaternion:
	return Quaternion((J[i+1]-J[i]).normalized(),dir.normalized())

func pose(key:String,tick:float)->Array:
	var t:Dictionary = timing[key]
	var u := clampf(tick/maxf(1,t.total-1),0,1)
	var p := _base()
	var yaw := 0.
	var roll := 0.
	var down := 0.
	if key == "idle":
		p.p.y += .019*sin(tick*TAU/t.total)
	elif key == "walk":
		var phase:float = fposmod(tick/t.total,1.)
		var walk := sample("walk",phase*clips.walk.dur)
		p = mix(p,walk,profile.walk)
		p.q[8] = _base().q[8]
		if goblin or profile.bow or mace or knifer or pike: p.q[5] = _base().q[5]
		_stride_body(p,phase)
		if ogre:
			var sway := cos(TAU*(phase-.22))
			p.p.x += .052*sway/S
			p.p.y -= .024*(1.-sway*sway)/S
			p.q[1] = Quaternion(Vector3.BACK,-.078*sway)*p.q[1]
		if profile.bow: p.q[5] = Quaternion(Vector3.RIGHT,.14*cos(TAU*phase))*p.q[5]
		p.merge({"phase":phase,"stride":stride,"ik":1.})
	elif knifer and t.has("period"):
		KniferMotion.strike(self,p,tick,t)
	elif pike and t.has("period"):
		PikeMotion.strike(self,p,tick,t)
	elif ogre and t.has("period"):
		OgreMotion.sweep(self,p,tick,t) if key=="sweep" else OgreMotion.strike(self,p,tick,t)
	elif mace and t.has("period"):
		MaceMotion.strike(self,p,tick,t,key=="slam")
	elif profile.bow and t.has("period"):
		ArcherMotion.prepare(self,p,t,tick)
	elif key == "spin":
		yaw = PI/2+TAU*tick/t.period
		for i in [6,7]: p.q[i] = _point(i,Vector3(-1,-.18,0))
		p.q[8] = Quaternion(Vector3.BACK,PI/2)
		p.q[4] = _point(4,Vector3(1,.08,0))
		p.q[5] = Quaternion(Vector3.UP,1.45)
	elif key in ["attack","special","smash"]:
		_strike(p,key,tick,t)
	elif key == "hit":
		var recoil := sin(PI*u)
		p = mix(p,sample("hit",.04+.29*u),recoil*.5)
		p.q[1] = Quaternion(Vector3.RIGHT,-.42*recoil)*p.q[1]
		p.q[2] = Quaternion(Vector3.RIGHT,-.58*recoil)*p.q[2]
	elif key in ["knockback","death","fall","getup"]:
		if key == "fall":
			roll = sin(u*PI*6)*.34*(1.-u)
			down = smoothstep(.45,.94,u)
		elif key == "getup":
			down = 1.-smoothstep(0.,1.,u)
		else:
			down = smoothstep(.10,.7,u) if key=="knockback" else smoothstep(.32,.9,u)
			p = mix(p,sample(key,u*clips[key].dur),.52*sin(PI*u))
			p.p.z = 0.
			p.p.y += .32*sin(PI*down)
		for i in [9,10,12,13]:
			p.q[i] = p.q[i].slerp(Quaternion(Vector3.RIGHT,-1.35),down)
		for i in [3,4,6,7]:
			p.q[i] = p.q[i].slerp(_point(i,Vector3(1 if i<6 else -1,-.16,.15)),down)
		if mace or pike:
			p.q[5] = p.q[5].slerp(Quaternion(Vector3.UP,Vector3.RIGHT),down)
			p.q[8] = p.q[8].slerp(Quaternion(Vector3.RIGHT,-PI/2),down)
		elif profile.bow:
			p.q[5] = p.q[5].slerp(Quaternion(Vector3.RIGHT,PI/2),down)
		else:
			p.q[8] = p.q[8].slerp(KniferMotion.aim(Vector3(-1,.02,.3)) if knifer else _aim(Vector3(-1,.1,.18)),down)
			p.q[5] = p.q[5].slerp(Quaternion.IDENTITY,down)
		p.p.y = lerpf(p.p.y,.157/S,down)
		p.q[0] = p.q[0].slerp(Quaternion(Vector3.RIGHT,-.32),down)
		p.q[1] = p.q[1].slerp(Quaternion(Vector3.RIGHT,-1.17),down)
		p.q[2] = p.q[2].slerp(Quaternion(Vector3.RIGHT,-1.78),down)
	if key=="getup":
		var fold := sin(PI*u)**2
		p.q[1] = Quaternion(Vector3.RIGHT,.43*fold)*p.q[1]
		for thigh in [9,12]:
			p.q[thigh] = Quaternion(Vector3.RIGHT,-.53*fold)*p.q[thigh]
			p.q[thigh+1] = Quaternion(Vector3.RIGHT,1.15*fold)*p.q[thigh+1]
	var xf := _solve(p)
	if key=="smash": _smash(xf,tick,t.hit_ticks[0])
	if ogre:
		OgreMotion.grip(self,xf,p)
	elif knifer:
		if t.has("period"): KniferMotion.contact(self,xf,tick,t.hit_ticks[0])
	elif pike:
		if t.has("period"): PikeMotion.contact(self,xf,tick,t.hit_ticks[0])
	elif mace and t.has("period"):
		MaceMotion.contact(xf,tick,t.hit_ticks[0],key=="slam",blade_a.distance_to(blade_b))
	elif not profile.bow and t.has("period"):
		# Center the tool on the strike line at contact, preserving wrist-to-tip length.
		var weight := 1. if key=="spin" else 1.-smoothstep(0.,2.,_nearest(tick,t.hit_ticks))
		var wrist:Transform3D = xf[8]
		var reach := wrist.basis*(blade_b-J[8] as Vector3)
		var goal := Vector3.LEFT*.9 if key=="spin" else Vector3.BACK*.8
		goal.y = .41 if key!="smash" else .35
		var correction := Quaternion(reach.normalized(),(goal-wrist.origin).normalized())
		xf[8].basis = Basis(Quaternion.IDENTITY.slerp(correction,weight))*wrist.basis
	var turn := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)
	for i in xf.size(): xf[i] = Transform3D(turn,Vector3.ZERO)*xf[i]
	if profile.bow: ArcherMotion.finish(self,xf,p)
	return xf

# Both palms follow a common handle. The shield stays on the outside of the left wrist.
func _smash(xf:Array,tick:float,hit:float):
	var dt := tick-hit
	var grip := smoothstep(0.,hit-3.,tick)*(1.-smoothstep(2.,8.,dt))
	var swing := smoothstep(-2.8,.8,dt)
	var dir := Vector3(-.16*(1.-swing),cos(swing*1.94),sin(swing*1.94)).normalized()
	var base:Vector3 = xf[1].origin+Vector3(-.025,.257-.316*swing,.26)
	var hammer := Basis(Quaternion(Vector3.UP,dir))*Basis(Vector3.UP,PI/2)
	for i in [6,3]:
		var hand := hammer if i==6 else Basis(Vector3.UP,1.35)
		var goal := base+dir*(.048 if i==6 else -.06)-hand*model._palm(i)
		var d:Vector3 = goal-xf[i].origin
		var pole := Vector3(-1 if i==6 else 1,-.6,0).slide(d.normalized()).normalized()
		var elbow:Vector3 = xf[i].origin+d*.5+pole*sqrt(maxf(0.,.144**2-d.length_squared()*.25))
		for j in [i,i+1]:
			var at:Vector3 = xf[i].origin if j==i else elbow
			var end:Vector3 = elbow if j==i else goal
			xf[j] = xf[j].interpolate_with(Transform3D(Basis(_point(j,end-at)),at),grip)
		xf[i+2] = xf[i+2].interpolate_with(Transform3D(hand,goal),grip)

func _nearest(tick:float,hits:Array)->float:
	var d := INF
	for h in hits: d = minf(d,absf(tick-h))
	return d

func _aim(dir:Vector3)->Quaternion:
	var y := dir.normalized()
	var x := Vector3.DOWN.slide(y).normalized()
	return (Basis(x,y,x.cross(y))*Basis(blade_width,(blade_b-blade_a).normalized(),blade_width.cross((blade_b-blade_a).normalized())).inverse()).get_rotation_quaternion()

func _strike(p:Dictionary,key:String,tick:float,t:Dictionary):
	var second:bool = key=="special" and tick>(t.hit_ticks[0]+t.hit_ticks[-1])*.5
	var hit:float = t.hit_ticks[-1] if second else t.hit_ticks[0]
	var dt := tick-hit
	var side := -1. if second else 1.
	var heavy := key=="smash"
	var wind := smoothstep(0.,t.hit_ticks[0]-2.,tick)
	var end := smoothstep(t.hit_ticks[-1]+2.,t.total-1.,tick)
	var amount := wind*(1.-end)
	var source := "heavy" if goblin else ("cross" if second else "attack")
	var body := sample(source,clampf(.5+dt*.07,0.,clips[source].dur))
	var reset := 0.
	if key=="special":
		var start:float = t.hit_ticks[0]+1.8
		var finish:float = t.hit_ticks[1]-1.8
		reset = smoothstep(start,finish,tick)
		body = mix(sample("attack",.5+(tick-t.hit_ticks[0])*.07),sample("cross",.5+(tick-t.hit_ticks[1])*.07),reset)
	for i in [0,1,2,3,4,9,10,12,13]:
		p.q[i] = p.q[i].slerp(body.q[i],amount*.42)
	var arc := clampf(dt/(3. if heavy else 2.5),-1.,1.)
	var dir := Vector3(side*arc,-.8*arc,.96-.58*absf(arc))
	if goblin:
		dir = Vector3(-.03-.5*maxf(0,-arc),-arc,.98-maxf(0.,-arc)*(1.65 if heavy else 1.15))
		if heavy:
			var slam := smoothstep(-2.8,.35,dt)
			var leap := sin(PI*smoothstep(-5.,0.,dt))
			p.q[1] = Quaternion(Vector3.RIGHT,amount*lerpf(-.72,.72,slam))
			p.q[2] = Quaternion(Vector3.RIGHT,amount*lerpf(-.63,.82,slam))
			p.p.y += (.158*leap-.048*amount*slam)/S
			p.p.z += amount*lerpf(-.065,.11,slam)/S
	if goblin:
		p.q[3] = p.q[3].slerp(_point(3,Vector3(.85,-1,-.25)),amount)
		p.q[4] = p.q[4].slerp(_point(4,Vector3(.74,-.12,1)),amount)
		p.q[5] = p.q[5].slerp(Quaternion(Vector3.UP,.92),amount)
	var arm := Vector3(.31+side*.74*arc,-.25-.63*arc,1.-.58*absf(arc))
	if goblin:
		arm.x = .34-.99*maxf(-arc,0.)
		arm.y = maxf(arm.y,-.42)
		arm.z = maxf(arm.z,.8)
	elif key=="special" and tick>t.hit_ticks[0]+1.8 and tick<t.hit_ticks[1]-1.8:
		var y := lerpf(-.72,.72,reset)
		dir = Vector3(.72,.8*y,.54)
		arm = Vector3(.843,-.25+.63*y,.582)
	for i in [6,7]: p.q[i] = p.q[i].slerp(_point(i,arm),amount)
	p.q[8] = p.q[8].slerp(_aim(dir),amount)

func _solve(p:Dictionary)->Array:
	var xf := []
	xf.resize(21)
	var q: Array = p.q
	var pos := []
	pos.resize(21)
	pos[0] = Vector3(p.p.x * S, p.p.y * S, p.p.z * S)
	var R := []
	for i in 15: R.append(Basis(q[i]))
	pos[1] = pos[0] + R[0] * (J[1] - J[0])
	pos[2] = pos[1] + R[1] * (J[2] - J[1])
	# 큰 머리는 몸보다 덜 돌린다
	R[2] = Basis(Quaternion.IDENTITY.slerp(q[2], .55)) * Basis(Vector3.RIGHT, -.20)
	for s in 2:
		var a := 3 + s * 3
		pos[a] = pos[1] + R[1] * (J[a] - J[1])
		_arm(a, pos, R)
		if not profile.bow and not mace and not ogre and not knifer: _clear_head(a, pos, R, s == 1)
		if s == 1 and not profile.bow and not mace and not ogre:
			# 검 끝이 땅속으로 들어가면 손목을 들어 준다
			var arm: Vector3 = R[a+2] * (blade_b - J[a+2])
			var need: float = (.192 if goblin else .02) - (pos[a+2].y + arm.y)
			if need > 0:
				var y := clampf((arm.y + need) / arm.length(), -1, 1)
				var flat := Vector3(arm.x, 0, arm.z).normalized()
				R[a+2] = Basis(Quaternion(arm.normalized(), flat*sqrt(1-y*y) + Vector3.UP*y)) * R[a+2]
		var l := 9 + s * 3
		pos[l] = pos[0] + R[0] * (J[l] - J[0])
		pos[l+1] = pos[l] + R[l] * (J[l+1] - J[l])
		pos[l+2] = pos[l+1] + R[l+1] * (J[l+2] - J[l+1])
	if p.has("phase"): _plant(p, pos, R)
	for i in 15: xf[i] = Transform3D(R[i], pos[i])

	xf[15] = xf[0]
	for i in 5: xf[16+i] = xf[2]*Transform3D(Basis.IDENTITY,PLUME[i])
	return xf

func _plant(p: Dictionary, pos: Array, R: Array) -> void:
	var targets := []
	var drop := 0.0
	for s in 2:
		var l := 9+3*s
		var phase := fposmod(p.phase+.05+.5*s, 1.0)
		var swing := clampf((phase-.54)/.41,0,1)
		var lift := sin(PI*swing)**2 if swing > 0 and swing < 1 else 0.0
		var z: float = p.stride*(.25-phase+smoothstep(0,1,swing))
		var goal := Vector3(J[l].x, J[l+2].y-profile.sole+.068*lift, z)
		targets.append(pos[l+2].lerp(goal,p.ik))
		var reach: float = J[l].distance_to(J[l+1])+J[l+1].distance_to(J[l+2])-.001
		var d: Vector3 = pos[l]-goal
		drop = maxf(drop,d.y-sqrt(maxf(.001,reach*reach-d.x*d.x-d.z*d.z)))
		R[l+2] = Basis(R[l+2].get_rotation_quaternion().slerp(Quaternion.IDENTITY,p.ik*(1.0-.68*lift)))
	for i in 15: pos[i].y -= drop*p.ik
	for s in 2:
		var l := 9+3*s
		var d: Vector3 = targets[s]-pos[l]
		var axis := d.normalized()
		var a: float = J[l].distance_to(J[l+1])
		var b: float = J[l+1].distance_to(J[l+2])
		var h := (a*a-b*b+d.length_squared())/(2*d.length())
		var pole := Vector3.BACK.slide(axis).normalized()
		var knee: Vector3 = pos[l]+axis*h+pole*sqrt(maxf(0,a*a-h*h))
		pos[l+1] = pos[l+1].lerp(knee,p.ik)
		pos[l+2] = targets[s]
		for i in [l,l+1]:
			var old: Vector3 = R[i]*(J[i+1]-J[i])
			R[i] = Basis(Quaternion(old.normalized(),(pos[i+1]-pos[i]).normalized()))*R[i]


func _arm(a: int, pos: Array, R: Array) -> void:
	pos[a+1] = pos[a] + R[a] * (J[a+1] - J[a])
	pos[a+2] = pos[a+1] + R[a+1] * (J[a+2] - J[a+1])

# 팔과 검이 큰 머리를 뚫으면 어깨에서 바깥으로 돌려 피한다
func _clear_head(a: int, pos: Array, R: Array, sword: bool) -> void:
	var c: Vector3 = pos[2] + R[2] * (Vector3(0,.179,.013) if goblin else HEAD_C)
	for it in 6:
		var worst := 0.0
		var at := Vector3.ZERO
		var probes := [[pos[a+2] + R[a+2] * model._palm(a), .335], [pos[a+1], .32]]
		if sword:
			for t in [.25, .5, .75, 1.0]:
				probes.append([pos[a+2] + R[a+2] * (blade_a.lerp(blade_b, t) - J[a+2]), .30])
		for pr in probes:
			var d: float = pr[1] - (pr[0] - c).length()
			if d > worst:
				worst = d
				at = pr[0]
		if worst < .002: return
		var out: Vector3 = (at - c).normalized()
		out = (out + (R[1] * Vector3(1.0 if a == 3 else -1.0, 0, .3)) * .35).normalized()
		var from: Vector3 = at - pos[a]
		var to := from + out * worst
		if from.length() < .02: return
		var fix := Basis(Quaternion(from.normalized(), to.normalized()))
		for i in 3: R[a+i] = fix * R[a+i]
		_arm(a, pos, R)
