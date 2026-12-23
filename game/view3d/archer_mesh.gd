extends "unit_mesh.gd"
# Local +Z is forward, +X is the bow hand.
const HOOD = [Color("#78a653"),0.,.68]
const CREAM = [Color("#f3d8b9"),0.,.64]
const TUNIC = [Color("#a97d5c"),0.,.74]
const STRAP = [Color("#b5865f"),0.,.61]
const YELLOW = [Color("#ffbf22"),.06,.47]
const STRING = [Color("#e4c284"),0.,.68]
const TIP = Vector3(0,.336,-.095)
const REST = Vector3(0,0,TIP.z)

func _build_body(_m:Dictionary):
	_hood()
	_clothes()
	_quiver()
	_bow()

func _hood():
	var on := _on("head")
	var c:Vector3 = J[2]+Vector3(0,.35,0)
	# Continuous rounded hood, rolled team piping and inset face.
	var rings := [[-.33,0],[-.31,.14],[-.255,.232],[-.16,.288],[-.045,.309],[.072,.308],[.16,.288],[.217,.261],[.245,.244],[.252,.229],[.245,.214],[.239,.21],[.26,.196],[.294,.155],[.315,.09],[.321,0]]
	_grid(rings.size()-1,32,func(u,v):
		var i := roundi(u*(rings.size()-1))
		var ring = rings[i]
		var x := sin(v*TAU)
		var y := cos(v*TAU)
		var k := smoothstep(4,10,i)
		var off := -.048*k
		var power := .83
		return c+Vector3(signf(x)*pow(absf(x),power)*ring[1]*(1.-y*.052),off+signf(y)*pow(absf(y),power)*ring[1]*1.04,ring[0]),func(u,v):
			var i := roundi(u*(rings.size()-1))
			if i<9: return HOOD
			if i<=10: return RED
			var blush := exp(-pow((cos(v*TAU)+.49)*4.,2.)-pow((i-13.)*1.3,2.))
			return [CREAM[0].lerp(Color("#ff977e"),blush*.32),0.,.6],on,c)
	for side in [-1.,1.]:
		var eye := c+Vector3(side*.112,-.038,.301)
		_ball(eye,Vector3(.039,.062,.027),BLACK,on,Basis.IDENTITY,7)
		_ball(eye+Vector3(-.009,.027,.025),Vector3(.008,.011,.005),WHITE,on,Basis.IDENTITY,3)
	_tube([c+Vector3(-.065,.12,-.098),c+Vector3(-.22,.145,-.21),c+Vector3(-.337,.108,-.29),c+Vector3(-.427,.093,-.315)],func(u,_v):return .169*pow(1.-u,.55),HOOD,on,15,12,Vector2.ONE,Vector3.UP)

func _clothes():
	var p:Vector3 = J[0]
	_ball(J[2]+Vector3.UP*.042,Vector3(.175,.091,.151),TUNIC,_on("chest"))
	var w := func(v):
		var t := smoothstep(p.y,p.y+.155,v.y)
		return [0,1.-t,1,t]
	_ring(p,[[-.156,0],[-.156,.231],[-.145,.257],[-.118,.26],[.042,.252],[.166,.229],[.222,.207],[.256,.145],[.266,0]],TUNIC,w,22,Basis.IDENTITY,.77)
	for s in [-1.,1.]:
		var path := [p+Vector3(-.21,.222,0),p+Vector3(-.155,.19,s*.135),p+Vector3(0,.077,.196*s),p+Vector3(.17,-.047,.148*s),p+Vector3(.26,-.099,0)]
		_tube(path,func(_u,_v):return .035,STRAP,w,8,12,Vector2(1.,.48),Vector3.UP)
		_tube(path,func(_u,_v):return .023,RED,w,8,12,Vector2(1.,.96),Vector3.UP)
	for i in 2:
		var a := 3+i*3
		var l := 9+i*3
		var f:Vector3 = J[l+2]
		var glove := _on(BONES[a+2])
		_ball(J[a],Vector3.ONE*.076,CREAM,_on(BONES[a]))
		_tube([J[a],J[a+1],J[a+2]],func(u,_v):return .072 if u<.48 else .078,func(u,_v):return CREAM if u<.49 else HOOD,_limb_w(a,.05),12,12,Vector2.ONE,Vector3.UP)
		_ball(J[a+2],Vector3(.075,.084,.077),HOOD,glove)
		_ball(J[a+2]+Vector3(.048,.018,.038),Vector3(.034,.04,.04),HOOD,glove)
		_tube([J[l],J[l+1],f],func(u,_v):return .098-.019*u,TUNIC,_limb_w(l,.04),12,8)
		var center := Vector3(f.x,0,f.z+.048)
		_ring(center,[[0,0],[0,.085],[.015,.09],[.022,.09],[.055,.087],[.078,.066],[.088,0]],func(u,_v):return BLACK if u<.4 else HOOD,_on(BONES[l+2]),16,Basis.IDENTITY,1.29)

func _quiver():
	var w := _on("chest")
	var b := Basis(Vector3.BACK,.44)
	var p:Vector3 = J[1]+Vector3(-.164,-.129,-.21)
	_ring(p,[[0,0],[.005,.058],[.022,.065],[.33,.085],[.34,.097],[.405,.098],[.42,.09],[.42,.078],[.38,.073],[.38,0]],func(u,_v):return STRAP if u>.42 and u<.76 else TUNIC,w,16,b)
	for j in 9:
		var a := TAU*j/9
		_ball(p+b*Vector3(.098*sin(a),.366,.098*cos(a)),Vector3.ONE*.007,GOLD,w,Basis.IDENTITY,3)
	for j in 4:
		var axis := b*Basis(Vector3.BACK,(j-1.5)*.155)
		var start := p+b*Vector3(.03*(j-1.5),.38,.028*(1 if j%2 else -1))
		var end := start+axis.y*(.214+.021*(j%3))
		_tube([start,end],func(_u,_v):return .009,STRAP,w,6,2)
		for k in 3:
			var wing := axis*Basis(Vector3.UP,k*TAU/3.)
			_ball(end-wing.y*.065+wing.x*.017,Vector3(.022,.078,.007),YELLOW,w,wing,4)

func _bow():
	var w := _on("hal")
	var p:Vector3 = J[5]
	var path := []
	for i in range(-4,5):
		path.append(p+Vector3(0,TIP.y*i/4.,TIP.z*pow(absf(i/4.),2.4)))
	_tube(path,func(u,_v):return .014+.015*sin(PI*u),TUNIC,w,12,20)
	J[16] = p+REST
	for side in [-1.,1.]:
		var tip := p+Vector3(0,side*TIP.y,TIP.z)
		_ball(tip,Vector3.ONE*.03,STRAP,w)
		_tube([tip,J[16]],func(_u,_v):return .003,STRING,func(v):
			var t := clampf(absf(v.y-p.y)/TIP.y,0,1)
			return [5,t,16,1.-t],6,1)