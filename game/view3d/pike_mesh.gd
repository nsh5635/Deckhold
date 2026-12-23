extends "unit_mesh.gd"
# Local +X is the spear hand, -X the shield hand, as on the card picture (W4).
const SILVER = [Color("#cfd0d6"),.34,.44]
const SHADE = [Color("#4a3a35"),0.,.7]
const FACE = [Color("#f6efe8"),0.,.6]
const CLOTH = [Color("#a5714f"),0.,.72]
const LEATHER = [Color("#9a6544"),0.,.6]
const SHAFT = [Color("#8a5f49"),0.,.62]
const REACH = .7

func _palm(_a:int)->Vector3:
	return Vector3.ZERO

func _build_body(_m:Dictionary):
	_helmet()
	_clothes()
	_shield()
	_spear()

func _helmet():
	var on := _on("head")
	var c:Vector3 = J[2]+Vector3(0,.29,0)
	# Brown hood with a round, pale face.
	var rings := [[-.255,0],[-.235,.13],[-.16,.222],[-.04,.262],[.08,.256],[.165,.228],[.2,.205],[.203,.19],[.193,.18],[.196,.176],[.225,.14],[.243,.08],[.247,0]]
	_grid(rings.size()-1,26,func(u,v):
		var i := roundi(u*(rings.size()-1))
		return c+Vector3(sin(v*TAU)*rings[i][1],cos(v*TAU)*rings[i][1]-.03*smoothstep(4.,9.,i),rings[i][0]),
		func(u,_v):return CLOTH if roundi(u*(rings.size()-1))<9 else FACE,on,c)
	for s in [-1.,1.]:
		# Flat eyes that lie on the face.
		var b := Basis(Vector3.UP,s*.34)
		var e := c+Vector3(s*.082,-.045,.232)
		_ball(e,Vector3(.029,.044,.008),BLACK,on,b,7)
		_ball(e+b*Vector3(-.007,.016,.0065),Vector3(.008,.01,.003),WHITE,on,b,3)
	_tube([c+Vector3(-.018,-.122,.234),c+Vector3(0,-.117,.236),c+Vector3(.018,-.122,.234)],func(_u,_v):return .0045,BLACK,on,5,4,Vector2.ONE,Vector3.UP)
	# Steel cap: dome, rolled rim over a team band, ridge and two vents.
	var top := c+Vector3(0,.045,-.012)
	var tilt := Basis(Vector3.RIGHT,-.1)
	_ring(top,[[.0,.272],[.045,.281],[.12,.262],[.19,.21],[.24,.13],[.262,.05],[.265,0]],SILVER,on,26,tilt,1.)
	_ring(top,[[-.052,.268],[-.05,.285],[.0,.291],[.006,.276]],RED,on,26,tilt,1.)
	_ring(top,[[.0,.276],[.004,.296],[.026,.298],[.034,.28]],SILVER,on,26,tilt,1.)
	var ridge := []
	for i in 7:
		var a := lerpf(1.28,-1.28,i/6.)
		ridge.append(top+tilt*Vector3(0,.266*cos(a)+.006,.276*sin(a)))
	_tube(ridge,func(u,_v):return .02+.014*sin(PI*u),SILVER,on,6,8,Vector2(1.,.8),Vector3.RIGHT)
	for s in [-1.,1.]:
		_ball(top+tilt*Vector3(s*.11,.172,.17),Vector3(.026,.044,.012),SHADE,on,Basis(Vector3.UP,s*.5)*Basis(Vector3.RIGHT,-.75),6)
		_ring(top+Vector3(s*.268,-.05,.005),[[-.02,.078],[.012,.086],[.026,.074],[.03,.05],[.038,.046],[.042,0]],SILVER,on,16,Basis(Vector3.BACK,-s*PI/2))
	# Team ribbon from the back of the cap.
	for s in [-1.,1.]:
		_tube([top+Vector3(s*.03,-.02,-.27),top+Vector3(s*.085,-.06,-.36),top+Vector3(s*.115,-.17,-.41)],func(u,_v):return .038*(1. if u<.92 else .4),RED,on,8,6,Vector2(1.,.3))

func _clothes():
	var p:Vector3 = J[0]
	var w := func(v):
		var t := smoothstep(p.y,p.y+.15,v.y)
		return [0,1.-t,1,t]
	_ring(p,[[-.1,0],[-.1,.212],[-.085,.222],[.02,.205],[.12,.2],[.2,.186],[.245,.14],[.26,0]],CLOTH,w,20,Basis.IDENTITY,.8)
	_ring(p,[[.105,.2],[.11,.222],[.19,.212],[.24,.168],[.262,.12],[.262,0]],SILVER,w,20,Basis.IDENTITY,.82)
	_ring(p,[[.03,.2],[.034,.219],[.092,.219],[.096,.2]],LEATHER,w,20,Basis.IDENTITY,.83)
	_box(p+Vector3(0,.063,.186),Vector3(.045,.038,.012),Basis.IDENTITY,SILVER,"pelvis")
	_box(p+Vector3(0,.063,.195),Vector3(.028,.022,.01),Basis.IDENTITY,LEATHER,"pelvis")
	for s in [-1.,1.]:
		_ball(p+Vector3(s*.1,.17,.155),Vector3(.014,.014,.008),STEEL,w,Basis.IDENTITY,3)
	# Team apron with a steel point, in front and behind.
	for face in [1.,-1.]:
		_grid(5,6,func(u,v):
			var x:float = (2.*v-1.)*.135*(1.-.75*smoothstep(.45,1.,u))
			return p+Vector3(x,.03-.155*u,face*(.84*sqrt(maxf(.001,.232**2-x*x))+.006)),func(u,_v):return SILVER if u>.75 else RED,_on("pelvis"),p)
	for i in 2:
		var a := 3+i*3
		var l := 9+i*3
		var glove := _on(BONES[a+2])
		_ball(J[a],Vector3(.084,.075,.084),SILVER,_on(BONES[a]))
		_tube([J[a],J[a+1],J[a+2]],func(u,_v):return .062 if u<.5 else .066,func(u,_v):return CLOTH if u<.62 else LEATHER,_limb_w(a,.05),10,10,Vector2.ONE,Vector3.UP)
		_ball(J[a+2],Vector3(.07,.076,.072),LEATHER,glove)
		_ball(J[a+2]+Vector3(-.03 if i==0 else .03,.012,.045),Vector3(.034,.038,.034),LEATHER,glove)
		_tube([J[l],J[l+1],J[l+2]],func(u,_v):return .098-.016*u if u<.42 else .07,func(u,_v):return CLOTH if u<.42 else FACE,_limb_w(l,.04),11,8)
		var f:Vector3 = J[l+2]
		_ring(Vector3(f.x,0,f.z+.04),[[0,0],[0,.082],[.02,.09],[.05,.085],[.08,.066],[.1,0]],SILVER,_on(BONES[l+2]),16,Basis.IDENTITY,1.33)
		_ring(Vector3(f.x,.085,f.z),[[0,.07],[.01,.084],[.045,.086],[.05,.07]],SILVER,_on(BONES[l+2]),14)

func _shield():
	var on := _on("har")
	var c:Vector3 = J[8]+Vector3(0,.03,.085)
	var bs := Basis(Vector3.RIGHT,PI/2)
	# Upright oval: the ring is stretched along the height.
	var oval := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN*1.16)
	_ring(c,[[-.02,0],[-.02,.178],[.02,.178],[.026,.1],[.028,0]],WOOD,on,24,oval)
	_ring(c,[[-.026,.17],[-.028,.206],[-.018,.216],[.02,.216],[.034,.206],[.034,.18],[.022,.17]],SILVER,on,24,oval)
	_ring(c,[[.02,.15],[.03,.152],[.03,.174],[.02,.176]],RED,on,24,oval)
	_ring(c,[[.02,.045],[.034,.044],[.046,.026],[.05,0]],SILVER,on,14,bs)

func _spear():
	var on := _on("hal")
	var p:Vector3 = J[5]
	blade_a = p
	blade_b = p+Vector3.UP*REACH
	blade_width = Vector3.RIGHT
	_ring(p,[[-.4,0],[-.396,.018],[-.36,.026],[-.35,.02],[.46,.02],[.47,0]],func(u,_v):return SILVER if u<.42 else SHAFT,on,10)
	_ring(p,[[.4,.02],[.405,.034],[.45,.034],[.462,.024]],SILVER,on,10)
	# Broad leaf head with a ridge.
	var st := [[.45,.024,.02],[.5,.05,.022],[.6,.044,.018],[REACH,.002,.002]]
	_grid(3,4,func(u,v):
		var s:Array = st[roundi(u*3)]
		var d:Vector2 = [Vector2(1,0),Vector2(0,1),Vector2(-1,0),Vector2(0,-1),Vector2(1,0)][roundi(v*4)]
		return p+Vector3(d.x*s[1],s[0],d.y*s[2]),SILVER,on,p+Vector3.UP*.56)
