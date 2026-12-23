extends "unit_mesh.gd"
# Local +X is the shield hand, -X the dagger hand (reverse grip, blade down).
const LEAF = [Color("#a6c97d"),0.,.56]
const HOOD = [Color("#bd7a52"),0.,.6]
const VEST = [Color("#a96f50"),0.,.66]
const BELT = [Color("#7a4a33"),0.,.58]
const SHORTS = [Color("#5d534c"),0.,.78]
const GILT = [Color("#ffc928"),.12,.36]
const GILT_DARK = [Color("#d8951c"),.12,.4]
const BLADE = .36

func _palm(a:int)->Vector3:
	return (J[a+2]-J[a+1]).normalized()*.03

func _build_body(_m:Dictionary):
	_hood()
	_scarf()
	_clothes()
	_dagger()
	_shield()

func _hood():
	var on := _on("head")
	var c:Vector3 = J[2]+Vector3(0,.158,.005)
	# Rings run from the back of the hood to the tip of the face.
	var rings := [[-.196,0],[-.186,.07],[-.153,.129],[-.092,.176],[-.015,.196],[.03,.195],[.032,.206],[.086,.194],[.088,.182],[.12,.172],[.139,.162],[.143,.153],[.137,.146],[.138,.143],[.16,.118],[.18,.072],[.187,0]]
	_grid(rings.size()-1,24,func(u,v):
		var i := roundi(u*(rings.size()-1))
		var x := sin(v*TAU)
		var y := cos(v*TAU)
		# The rim leans forward over the brow, the chin pulls back.
		var lean:float = .034*y*smoothstep(7.,11.,i)*(1. if i<13 else .2)
		return c+Vector3(x*rings[i][1]*(1.-.05*y),y*rings[i][1]*1.02-.014*smoothstep(8.,12.,i),rings[i][0]+lean),
		func(u,v):
			var i := roundi(u*(rings.size()-1))
			if i in [6,7]: return RED # team band over the crown
			if i<12: return HOOD
			var blush := exp(-pow((cos(v*TAU)+.42)*3.6,2.)-pow((i-14.2)*1.2,2.))
			return [LEAF[0].lerp(Color("#e79a78"),blush*.5),0.,.56],on,c)
	for s:float in [-1.,1.]:
		# Ears poke through round holes.
		var ear := c+Vector3(s*.188,-.02,.012)
		_ring(ear,[[-.012,.047],[.008,.056],[.016,.05],[.012,.038]],VEST,on,14,Basis(Vector3.BACK,-s*PI/2))
		_ball(ear+Vector3(s*.018,.004,.006),Vector3(.034,.043,.03),LEAF,on,Basis(Vector3.BACK,-s*.25),8)
		_ball(ear+Vector3(s*.03,.002,.024),Vector3(.018,.026,.012),[Color("#6d9a45"),0.,.7],on,Basis.IDENTITY,5)
		# Flat eyes that lie on the face.
		var b := Basis(Vector3.UP,s*.36)*Basis(Vector3.RIGHT,.03)
		var e := c+Vector3(s*.064,-.006,.181)
		_ball(e,Vector3(.034,.041,.007),BLACK,on,b,7)
		_ball(e+b*Vector3(.009,.016,.0055),Vector3(.01,.011,.003),WHITE,on,b,4)
		_tube([e+b*Vector3(-s*.03,.046,.002),e+b*Vector3(s*.004,.059,.001),e+b*Vector3(s*.034,.057,-.006)],func(u,_v):return .0085*sin(PI*clampf(u*.8+.1,0.,1.)),[Color("#5a3622"),0.,.8],on,6,6,Vector2.ONE,Vector3.UP)
	_ball(c+Vector3(0,-.032,.194),Vector3(.021,.016,.016),LEAF,on,Basis.IDENTITY,6)
	# A crooked grin.
	_tube([c+Vector3(-.052,-.066,.176),c+Vector3(-.02,-.081,.179),c+Vector3(.022,-.08,.179),c+Vector3(.06,-.056,.177)],func(u,_v):return .0062*sin(PI*clampf(u*.86+.07,0.,1.)),BLACK,on,6,10,Vector2.ONE,Vector3.UP)

func _scarf():
	var w := func(p:Vector3):
		var up := smoothstep(J[2].y-.03,J[2].y+.05,p.y)*.35
		return [1,1.-up,2,up]
	var c:Vector3 = J[2]+Vector3(0,-.028,0)
	_grid(6,22,func(u,v):
		var q:float = u*TAU
		var a:float = v*TAU
		var r:float = .137+.036*cos(q)*(1.+.12*sin(a*5.))
		return c+Vector3(sin(a)*r*1.05,.034*sin(q)-.012*cos(a)+.006*sin(a*3.),cos(a)*r*.96),RED,w,c)
	var chest := _on("chest")
	# The bib in front, a smaller one behind.
	for face in [1.,-1.]:
		var drop := .125 if face>0. else .085
		_grid(6,8,func(u,v):
			var x:float = (2.*v-1.)*.125*(1.-u*.96)
			var bulge:float = .162-.02*u
			return c+Vector3(x,-.012-drop*u,face*(sqrt(maxf(.002,bulge*bulge-x*x*.8))*.96+.012)),RED,chest,c+Vector3(0,-.05,0))
	# Long end over the right breast, short end down the back.
	_tail([Vector3(-.075,-.005,.148),Vector3(-.098,-.09,.172),Vector3(-.112,-.185,.165)],chest,.041)
	_tail([Vector3(-.07,.0,-.15),Vector3(-.1,-.075,-.185),Vector3(-.12,-.15,-.215)],chest,.04)

func _tail(path:Array,w:Callable,width:float):
	var from:Vector3 = J[2]+Vector3(0,-.028,0)
	var line := path.map(func(p):return from+p)
	_tube(line,func(u,_v):return width*(.62+.5*u)*(1. if u<.93 else .45),RED,w,6,7,Vector2(1.,.3))

func _clothes():
	var p:Vector3 = J[0]
	var w := func(v):
		var t := smoothstep(p.y,p.y+.13,v.y)
		return [0,1.-t,1,t]
	_ring(p,[[.0,.13],[.05,.137],[.12,.148],[.18,.143],[.222,.11],[.24,.06]],VEST,w,18,Basis.IDENTITY,.86)
	_ring(p,[[.016,.135],[.02,.15],[.066,.152],[.07,.138]],BELT,w,18,Basis.IDENTITY,.88)
	_box(p+Vector3(0,.043,.137),Vector3(.036,.032,.011),Basis.IDENTITY,IRON,"pelvis")
	_box(p+Vector3(0,.043,.146),Vector3(.022,.019,.008),Basis.IDENTITY,BELT,"pelvis")
	_ball(p+Vector3(.072,.155,.118),Vector3(.013,.013,.008),IRON,w,Basis.IDENTITY,5)
	_box(p+Vector3(-.122,-.012,.082),Vector3(.036,.046,.027),Basis(Vector3.UP,-.85),BELT,"pelvis")
	_box(p+Vector3(-.127,.008,.09),Vector3(.039,.022,.029),Basis(Vector3.UP,-.85),VEST,"pelvis")
	_ball(p+Vector3(-.15,-.002,.111),Vector3.ONE*.009,IRON,_on("pelvis"),Basis.IDENTITY,4)
	_ring(p,[[-.085,0],[-.07,.11],[-.01,.14],[.03,.134]],SHORTS,_on("pelvis"),18,Basis.IDENTITY,.88)
	for i in 2:
		var a := 3+i*3
		var l := 9+i*3
		var hand := _on(BONES[a+2])
		_ball(J[a],Vector3(.06,.06,.06),LEAF,_on(BONES[a]))
		_tube([J[a],J[a+1],J[a+2]],func(u,_v):return .054+.011*sin(u*PI*2.4),LEAF,_limb_w(a,.044),11,12,Vector2.ONE,Vector3.UP)
		var palm:Vector3 = J[a+2]+_palm(a)
		_ball(palm,Vector3(.061,.06,.058),LEAF,hand)
		for k in 3:
			_ball(palm+Vector3(0,.024-.024*k,.046),Vector3(.036,.015,.022),LEAF,hand,Basis.IDENTITY,4)
		_tube([J[l]+Vector3.UP*.03,J[l+1],J[l+2]],func(u,_v):return .083+.012*smoothstep(.1,.36,u) if u<.4 else lerpf(.06,.046,(u-.4)/.6)+.011*sin((u-.4)*PI/.6),func(u,_v):return SHORTS if u<.4 else LEAF,_limb_w(l,.045),12,11)
		var foot := _on(BONES[l+2])
		var f:Vector3 = J[l+2]
		f.y = 0.
		f.z += .03
		_ring(f,[[0,0],[0,.066],[.012,.071],[.04,.066],[.064,.052],[.082,.05],[.086,.042]],VEST,foot,16,Basis.IDENTITY,1.36)

func _dagger():
	var on := _on("har")
	var p:Vector3 = J[8]+_palm(6)
	blade_a = p
	blade_b = p+Vector3.DOWN*BLADE
	blade_width = Vector3.RIGHT
	_ball(p+Vector3.UP*.098,Vector3.ONE*.028,GILT,on)
	_ring(p,[[-.09,.017],[.08,.017]],GILT_DARK,on,10)
	_box(p+Vector3.DOWN*.078,Vector3(.066,.015,.024),Basis.IDENTITY,GILT_DARK,"har")
	# Broad leaf blade with a raised spine.
	var st := [[.085,.033,.012],[.13,.049,.014],[.23,.047,.013],[.30,.032,.01],[BLADE,.002,.002]]
	_grid(4,4,func(u,v):
		var s:Array = st[roundi(u*4)]
		var d:Vector2 = [Vector2(1,0),Vector2(0,1),Vector2(-1,0),Vector2(0,-1),Vector2(1,0)][roundi(v*4)]
		return p+Vector3(d.x*s[1],-s[0],d.y*s[2]),GILT,on,p+Vector3.DOWN*.2)

func _shield():
	var on := _on("hal")
	var c:Vector3 = J[5]+_palm(3)+Vector3.BACK*.066
	var bs := Basis(Vector3.RIGHT,PI/2)
	_ring(c,[[-.018,0],[-.018,.128],[.014,.128],[.014,0]],WOOD,on,20,bs)
	_ring(c,[[-.021,.122],[-.021,.148],[-.013,.155],[.015,.155],[.023,.148],[.023,.125],[.014,.122]],IRON,on,22,bs)
	for i in range(-1,3):
		var x := (i-.5)*.062
		var y := sqrt(.124**2-x*x)
		_tube([c+Vector3(x,-y,.015),c+Vector3(x,y,.015)],func(_u,_v):return .0025,BROWN,on,5,1)
	for i in 8:
		var a := TAU*(i+.5)/8.
		_ball(c+Vector3(.138*sin(a),.138*cos(a),.023),Vector3(.009,.009,.006),STEEL,on,Basis.IDENTITY,3)
	_ring(c,[[.012,.05],[.02,.052],[.036,.043],[.047,.024],[.05,0]],IRON,on,16,bs)
