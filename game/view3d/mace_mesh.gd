extends "unit_mesh.gd"
# Local +X is the knight's left. Dimensions include the 1.1 height ratio.
const SILVER = [Color("#cfc8c9"),.36,.46]
const SLATE = [Color("#93989e"),.09,.62]
const LEATHER = [Color("#ae7654"),0.,.56]
const BRASS = [Color("#f6bd61"),.4,.42]
const SLOT = [Color("#313140"),.1,.57]

func _palm(_a:int)->Vector3:
	return Vector3.ZERO

func _build_body(_m:Dictionary):
	J[0].y = .39
	J[15] = J[0]
	J[1].y = .56
	J[2].y = .79
	for side in 2:
		for j in 3: J[3+side*3+j].y = .724
		J[9+side*3].y = .39
		J[10+side*3].y = .207
	_helm()
	_armor()
	_weapons()

const EYE = [Color("#fff6d8"),0.,.4]
const PUPIL = [Color("#2a2027"),0.,.3]

func _helm():
	var c:Vector3 = J[2]
	var on := _on("head")
	var R := .262
	var Z := .97
	_ring(c,[[-.012,0],[-.012,.235],[0,R-.008],[.014,R],[.39,R+.004],[.40,R+.022],[.446,R+.022],[.455,R+.008],[.452,R-.03],[.425,.17],[.42,0]],SILVER,on,36,Basis.IDENTITY,Z)
	_ring(c,[[.396,R],[.4,R+.026],[.448,R+.026],[.459,R+.008],[.455,R-.02]],RED,on,36,Basis.IDENTITY,Z)
	for s in [-1,1]:
		var axis := Basis(Vector3.BACK,-s*PI/2)
		_ring(c+Vector3(s*(R-.006),.17,0),[[-.01,.058],[.01,.062],[.024,.055],[.03,.043],[.038,.028],[.04,0]],SILVER,on,16,axis)
	# Brow slit with eyes, and the breathing slit under it.
	var top := .235
	var low := .118
	for rim in [true,false]:
		var pad := .018 if rim else 0.
		for bar in [true,false]:
			var half := (.192 if bar else .036)+pad
			var b := (low if bar else .02)-pad
			var t := (top if bar else low+.004)+pad
			_grid(1,18,func(u,v):
				var x:float = (2*v-1)*half
				return c+Vector3(x,lerpf(b,t,u),Z*sqrt((R+.004)**2-x*x)+(.005 if rim else .009)),SILVER if rim else SLOT,on,c)
	var edge := [Vector2(-.192,top),Vector2(.192,top),Vector2(.192,low),Vector2(.036,low),Vector2(.036,.02),Vector2(-.036,.02),Vector2(-.036,low),Vector2(-.192,low)]
	for i in edge.size():
		var line := []
		for k in 7:
			var q:Vector2 = edge[i-1].lerp(edge[i],k/6.)
			line.append(c+Vector3(q.x,q.y,Z*sqrt((R+.004)**2-q.x*q.x)+.012))
		_tube(line,func(_u,_v):return .011,SILVER,on,6,6,Vector2(.99,1),Vector3.BACK)
	for s in [-1,1]:
		var x:float = s*.088
		var e := c+Vector3(x,(top+low)/2.-.002,Z*sqrt(R*R-x*x)+.008)
		var b := Basis(Vector3.UP,s*.33)
		_ball(e,Vector3(.036,.044,.014),EYE,on,b,10)
		_ball(e+b*Vector3(-s*.008,-.002,.011),Vector3(.019,.028,.008),PUPIL,on,b,8)
		# A heavy brow reads as grim instead of surprised.
		_ball(e+b*Vector3(0,.044,.012),Vector3(.056,.018,.016),SLOT,on,b*Basis(Vector3.BACK,s*.3),8)
	# A team-coloured plume rises from the flat crown and falls behind.
	var tail := []
	for k in 12:
		var u := k/11.
		tail.append(c+Vector3(0,.44+.36*sin(u*2.5)*(1.-.35*u)-.2*u*u,.03-.42*u))
	_tube(tail,func(u,_v):return .062*sin(PI*clampf(u*.86+.12,0.,1.))+.012,RED,on,14,12,Vector2(.99,1),Vector3.RIGHT)
	_ring(c+Vector3(0,.42,.03),[[-.02,0],[-.02,.062],[.03,.056],[.05,.03],[.055,0]],BRASS,on,14)

func _armor():
	_ring(J[1],[[-.097,.18],[-.065,.239],[.025,.264],[.107,.269],[.18,.245],[.233,.18],[.24,0]],SILVER,_on("chest"),24,Basis.IDENTITY,.84)
	_ring(J[0],[[-.09,0],[-.07,.172],[.019,.244],[.115,.225],[.14,0]],SLATE,_on("pelvis"),20,Basis.IDENTITY,.85)
	_ring(J[0],[[.081,.216],[.088,.25],[.162,.25],[.17,.23]],RED,_on("pelvis"),24,Basis.IDENTITY,.88)
	for s in 2:
		var l := 9+3*s
		var a := 3+3*s
		var basis := Basis(Quaternion(Vector3.DOWN,(J[a+1]-J[a]).normalized()))
		_ring(J[a],[[-.218,0],[-.198,.079],[-.05,.079],[0,.068]],SKIN,_on(BONES[a]),14,basis)
		_ring(J[a],[[-.10,.076],[-.096,.107],[-.08,.111],[-.025,.11],[.028,.095],[.069,.06],[.08,0]],SILVER,_on(BONES[a]),18,basis)
		basis = Basis(Quaternion(Vector3.DOWN,(J[a+2]-J[a+1]).normalized()))
		_ring(J[a+1],[[-.13,.053],[-.117,.082],[-.077,.089],[-.074,.081],[-.067,.093],[-.019,.094],[.01,.085],[.019,0]],SILVER,_on(BONES[a+1]),16,basis)
		var hand:Vector3 = J[a+2]+_palm(a)
		_ball(hand,Vector3(.082,.082,.08),SKIN,_on(BONES[a+2]))
		_ball(hand+Vector3(0,.02,.055),Vector3(.04,.052,.034),SKIN,_on(BONES[a+2]))
		_ring(J[l],[[-.19,.091],[-.14,.113],[-.04,.123],[.045,.103],[.079,0]],SLATE,_on(BONES[l]),16)
		_ring(J[l+1],[[-.14,.085],[-.042,.092],[.02,.097],[.034,0]],LEATHER,_on(BONES[l+1]),14)
		_ring(J[l+1],[[-.045,.086],[-.039,.11],[-.026,.115],[.015,.116],[.025,.108],[.026,.086]],SILVER,_on(BONES[l+1]),16)
		_ring(J[l+2]+Vector3(0,0,.032),[[-.033,0],[-.033,.088],[-.023,.1],[.019,.099],[.058,.081],[.071,0]],LEATHER,_on(BONES[l+2]),16,Basis.IDENTITY,1.32)

	# Team-coloured cloth, front and back, over the plate.
	# It hangs from the chest above the belt and follows the hips below it.
	var hang := func(p:Vector3):
		var up := smoothstep(.45,.58,p.y)
		return [B["chest"],up,B["pelvis"],1.-up]
	for face in [1,-1]:
		_grid(10,8,func(u,v):
			var x:float = (2*v-1)*lerpf(.115,.15,u)
			var r:float = lerpf(.235,.3,smoothstep(0.,.35,u))
			return Vector3(x*face,lerpf(.75,.36,u),face*(.86*sqrt(maxf(.001,r*r-x*x))+.006)),RED,hang,J[1])
	_box(Vector3(0,.515,.275),Vector3(.07,.062,.022),Basis.IDENTITY,BRASS,"pelvis")

func _weapons():
	var shield := _on("har")
	var c:Vector3 = J[8]+Vector3.BACK*.094+Vector3.UP*.043
	var front := Basis(Vector3.RIGHT,PI/2)
	_ring(c,[[-.033,0],[-.033,.231],[.03,.231],[.03,0]],WOOD,shield,32,front)
	_ring(c,[[-.032,.218],[-.037,.24],[-.031,.255],[.032,.255],[.042,.244],[.042,.219],[.03,.214]],BRASS,shield,32,front)
	_ring(c,[[.028,.116],[.056,.113],[.09,.087],[.108,.051],[.114,0]],SILVER,shield,24,front)
	for i in 4:
		var r := .13+i*.022
		_ring(c,[[.031,r],[.031,r+.003]],LEATHER,shield,28,front)
	var hand := _on("hal")
	blade_a = J[5]
	blade_width = Vector3.RIGHT
	blade_b = blade_a+Vector3.UP*.44
	_ring(blade_a,[[-.086,0],[-.082,.042],[.298,.04],[.318,0]],LEATHER,hand,12)
	for i in 6:
		var h := .074+i*.033
		_ring(blade_a,[[h,.04],[h+.005,.043],[h+.03,.043],[h+.033,.04]],LEATHER,hand,10)
	_ring(blade_a,[[.272,.04],[.28,.055],[.339,.055],[.35,.044]],BRASS,hand,14)
	_ring(blade_b,[[-.132,0],[-.119,.06],[-.079,.107],[0,.132],[.079,.107],[.119,.06],[.132,0]],BRASS,hand,18)
	for axis in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		_ring(blade_b,[[.115,.04],[.13,.044],[.212,.009],[.216,0]],SILVER,hand,10,Basis(Quaternion(Vector3.UP,axis)))
