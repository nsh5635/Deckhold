extends Node3D
# A castle that breaks as it loses health: bricks and a hole at 2/3, fire, smoke
# (and the keep's left turret) at 1/3, collapse at 0. View only. Everything is a
# plain function of the ticks at which each stage began.
const Parts = preload("scenery.gd")
const NEVER := 1<<30
const G = 13.
const SETTLE = 2.4 # seconds until all bricks lie still
const SMOKE = 3.6 # seconds the ruins keep smoking
const PUFFS = 12 # dust balls per tower
static var flame_mat:StandardMaterial3D
var level := 0
var began := [0,NEVER,NEVER,NEVER]
var towers := [] # {at,s,falls: stage in which it collapses,wait,burns}
var boxes := []
var rounds := []
var puffs := []
var flames := []
var box_mm:MultiMesh
var round_mm:MultiMesh
var puff_mm:MultiMesh
var flame_mm:MultiMesh
var settled := false
var rng := RandomNumberGenerator.new()

func build(spires:Array,team:int):
	rng.seed = 5
	var parts := Parts.new() # same call order as the standing castle, so bricks match
	for i in spires.size():
		var at:Vector3 = spires[i][0]
		var s:float = spires[i][1]
		var had := [parts.groups.get("box",[]).size(),parts.groups.get("round",[]).size()]
		parts.spire(at,s,team)
		var t := {"at":at,"s":s,"falls":2 if i==1 else 3,"wait":.16*i if i!=1 else 0.,"burns":i==0}
		towers.append(t)
		if spires[i][2]: parts.banner(spires[i][2],team)
		for item in parts.groups.box.slice(had[0]): _brick(t,item[0],item[1])
		for item in parts.groups.round.slice(had[1]): rounds.append({"t":t,"xf":item[0],"color":item[1],"core":item==parts.groups.round[had[1]]})
		for k in 16: # the band and the floor come apart too
			var a := TAU*k/16
			_brick(t,_place(t,Vector3(sin(a)*1.02,1.88,cos(a)*1.02),Vector3(.36,.15,.1),a),Parts.TEAM[team])
		for k in 7: _brick(t,_place(t,Vector3(-.6+k*.2,1.97,0),Vector3(.17,.05,1.1),0.),Color("#8d7c62"))
		if t.burns:
			for k in 9:
				var a := -.35+.12*(k%3)+(.55 if k>5 else 0.)
				var crack := _place(t,Vector3(sin(a)*.985,.45+k*.14,cos(a)*.985),Vector3(.035,.24,.02),0.)
				crack.basis = Basis.from_euler(Vector3(0,a,.7 if k%2 else -.6))*crack.basis
				boxes.append({"t":t,"xf":crack,"color":Color("#3a2e26"),"crack":1 if k<5 else 2})
			for k in 2:
				puffs.append({"t":t,"kind":"hole","stage":k+1,"p":Vector3(.33,1.5-.12*k,.84-.03*k),"size":Vector3(.55,.5,.36) if k==0 else Vector3(1.,1.1,.42)})
			for k in 8: flames.append({"t":t,"i":k/2,"inner":k%2})
		for k in PUFFS+10:
			puffs.append({"t":t,"kind":"dust" if k<PUFFS else "smoke","a":rng.randf()*TAU,"d":rng.randf(),"size":rng.randf_range(.6,1.15),"tone":Color("#d9c3a0").darkened(rng.randf()*.15) if k<PUFFS else Color("#5b5350")})
	box_mm = _multi("box",boxes)
	round_mm = _multi("round",rounds)
	puff_mm = _multi("ball",puffs,false)
	flame_mm = _multi("fir",flames,false)
	for i in puffs.size(): puff_mm.set_instance_color(i,Color("#2b211c") if puffs[i].kind=="hole" else puffs[i].tone)
	for i in flames.size(): flame_mm.set_instance_color(i,Color("#ffd24a") if flames[i].inner else Color("#ff7a1c"))
	hide()

func _place(t:Dictionary,p:Vector3,size:Vector3,turn:float)->Transform3D:
	return Transform3D(Basis(Vector3.UP,turn)*Basis.from_scale(size*t.s),t.at+p*t.s)

func _multi(shape:String,items:Array,solid:=true)->MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Parts.shape_mesh(shape)
	mm.instance_count = items.size()
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.custom_aabb = AABB(Vector3(-5,-1,-5),Vector3(10,11,10))
	if shape=="fir": node.material_override = _flame()
	if not solid: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		for i in items.size(): mm.set_instance_color(i,items[i].color)
	add_child(node)
	return mm

static func _flame()->StandardMaterial3D:
	if flame_mat==null:
		flame_mat = StandardMaterial3D.new()
		flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flame_mat.vertex_color_use_as_albedo = true
		flame_mat.vertex_color_is_srgb = true
	return flame_mat

func _air(rise:float,drop:float)->float:
	return (rise+sqrt(rise*rise+2.*G*maxf(.01,drop)))/G

func _brick(t:Dictionary,xf:Transform3D,color:Color):
	var p:Vector3 = (xf.origin-t.at)/t.s
	var flat := Vector2(p.x,p.z)
	var out := Vector3(p.x,0,p.z).normalized() if flat.length()>.1 else Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
	var b := {"t":t,"xf":xf,"color":color,"crack":0,"stage":0,
		"axis":Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)).normalized(),"turn":rng.randf_range(3.,9.)}
	b.stay = p.y<.62 and flat.length()<1.02 and xf.basis.get_scale().x<.4*t.s and rng.randf()<(.8 if p.y<.3 else .45)
	# Collapse: from the top down, piling up towards the middle.
	b.vel = out*(rng.randf_range(-1.5,.9) if p.y>.7 else rng.randf_range(.1,1.))+Vector3(.3*p.y,rng.randf_range(-.4,.7),.15*p.y)
	b.go = (2.2-minf(p.y,2.2))*.13+rng.randf()*.16+t.wait
	var tl := _air(b.vel.y,p.y-.1)
	b.rest = .08+maxf(0.,.85-.62*(flat+Vector2(b.vel.x,b.vel.z)*tl).length())*rng.randf_range(.35,1.)
	b.land = _air(b.vel.y,p.y-b.rest)
	if t.burns: # bricks knocked out before the end, mostly around the hole
		var near := Vector2(p.x-.35,p.z-.85).length()
		if (p.y>2.05 and p.y<2.4 and rng.randf()<.2) or (near<.34 and p.y>1.25 and p.y<1.72): b.stage = 1
		elif (near<.62 and p.y>.75 and p.y<2.2) or (p.y>2.05 and p.y<2.4 and rng.randf()<.35): b.stage = 2
		if b.stage>0:
			b.vel = out*rng.randf_range(.5,1.2)+Vector3(0,rng.randf_range(.4,1.6),0)
			b.go = 0.
			b.rest = .1
			b.land = _air(b.vel.y,p.y-.1)
	b.p = p
	boxes.append(b)

# Health decides the stage; a stage never goes back.
func damage(hp:int,full:int,tick:int)->bool:
	var now := 3 if hp<=0 else 2 if hp*3<=full else 1 if hp*3<=full*2 else 0
	if now<=level: return false
	for i in range(level+1,now+1): began[i] = tick
	level = now
	show()
	settled = false
	return true

func _since(stage:int,now:float)->float:
	return (now-began[stage])/20.

func present(now:float):
	if level==0 or settled: return
	var latest := _since(level,now)
	if latest<SETTLE+.2:
		for i in boxes.size(): box_mm.set_instance_transform(i,_box(boxes[i],now,i))
		for i in rounds.size():
			var r = rounds[i]
			var u:float = _since(r.t.falls,now)-r.t.wait
			var xf:Transform3D = r.xf
			if r.core:
				var k := clampf(u/.5,0.,1.)
				var h:float = lerpf(1.74,.2,k)*r.t.s
				xf = Transform3D(Basis.from_scale(Vector3(1.92-.2*k,0,1.92-.2*k)*r.t.s+Vector3.UP*h),r.t.at+Vector3.UP*h*.5)
				round_mm.set_instance_color(i,r.color.lerp(Color("#5d5040"),k))
			elif u>.12: xf = _none(xf)
			round_mm.set_instance_transform(i,xf)
	for i in puffs.size(): puff_mm.set_instance_transform(i,_puff(puffs[i],now))
	for i in flames.size():
		var f = flames[i]
		var xf := _none(Transform3D.IDENTITY)
		if level==2:
			var lick := 1.+.3*sin(now*1.05+f.i*2.)
			var w:float = (.21 if f.inner else .375)*f.t.s*smoothstep(0.,.3,latest)+.001
			var p := Vector3(.12+.16*f.i,1.28+.1*(f.i%2),1.02+.09*f.inner)
			xf = Transform3D(Basis.from_scale(Vector3(w,w*1.7*lick,w)),f.t.at+p*f.t.s+Vector3.UP*w*.7*lick)
		flame_mm.set_instance_transform(i,xf)
	settled = level==3 and latest>SMOKE+.4

func _none(xf:Transform3D)->Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE*.0001),xf.origin)

func _box(b:Dictionary,now:float,i:int)->Transform3D:
	var xf:Transform3D = b.xf
	var fall:float = _since(b.t.falls,now)
	if b.crack>0: return xf if level>=b.crack and fall<.1 else _none(xf)
	var t:float = (_since(b.stage,now) if b.stage>0 else fall)-b.go
	if t<=0. or b.stay:
		if fall>0.: xf.origin += Vector3(sin(now*4.5+i),0,cos(now*3.9+i))*.018*(1. if fall<.5 else 0.)
		return xf
	var s := minf(t,b.land)
	var p:Vector3 = b.p+b.vel*s-Vector3.UP*G*.5*s*s
	if t>b.land: # one small bounce, a short slide, then still
		var u := minf(t-b.land,.28)
		p = Vector3(p.x,b.rest+maxf(0.,1.5*u-5.36*u*u),p.z)+Vector3(b.vel.x,0,b.vel.z)*.35*u
	var size := 1.
	if Vector2(p.x,p.z).length()>1.55: size = maxf(.001,1.-smoothstep(1.4,1.9,t)) # nothing stays in the way
	return Transform3D(Basis(b.axis,b.turn*minf(t,b.land+.2))*b.xf.basis*size,b.t.at+p*b.t.s)

func _puff(q:Dictionary,now:float)->Transform3D:
	var t = q.t
	var fall:float = _since(t.falls,now)-t.wait
	var p := Vector3.ZERO
	var size := 0.
	match q.kind:
		"hole":
			if level>=q.stage and fall<.1: return _place(t,q.p,q.size,0.)
		"dust":
			var x := clampf((fall-q.d*.35)/1.25,0.,1.)
			size = (.45+x*1.1)*q.size*smoothstep(0.,.08,x)*(1.-x)*1.2
			p = Vector3(sin(q.a),0,cos(q.a))*(.75+1.5*sqrt(x)*q.size)+Vector3.UP*(.2+x*.9*q.d)
		"smoke":
			var from:float = _since(2,now)-q.d*.9
			if from>0. and (t.burns or fall>.2):
				var x := fmod(from,1.3)/1.3
				var left := 1. if fall<0. else 1.-smoothstep(SMOKE-1.6,SMOKE,fall)
				size = (.35+x)*q.size*sin(PI*x)*.95*left
				p = (Vector3(.35,1.5,.9) if fall<0. else Vector3(0,.5,0))+Vector3(sin(q.a)*.35+x*.7,x*2.6,cos(q.a)*.3)
	return Transform3D(Basis.from_scale(Vector3.ONE*maxf(.0001,size)*t.s),t.at+p*t.s)
