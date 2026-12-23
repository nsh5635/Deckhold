extends "unit_mesh.gd"
# Local +X is the left hand. p0 carries the whole club as a rigid body.
const LIME = [Color("#b4c84a"),0.,.55]
const MOSS = [Color("#7e942b"),0.,.63]
const BLUSH = [Color("#f4ab83"),0.,.5]
const IVORY = [Color("#f9e3c9"),0.,.43]
const HAIR = [Color("#ddd9d7"),.05,.48]
const HIDE_OGRE = [Color("#a7785c"),0.,.69]
const GRIP = .219
const END = .604

func _build_body(_m:Dictionary):
	J[0].y = .47
	J[15] = J[0]
	J[1].y = .755
	J[2] = Vector3(0,1.09,.14)
	J[16] = Vector3(0,.68,.51)
	for side in 2:
		for j in 3: J[3+side*3+j].y = 1.016
		J[9+side*3].y = .45
		J[10+side*3].y = .208
	_face()
	_mane()
	_body()
	_club()

func _face():
	var h := _on("head")
	var c:Vector3 = J[2]
	_ring(c,[[-.13,0],[-.104,.145],[-.028,.221],[.084,.244],[.197,.19],[.351,.152],[.421,.107],[.436,0]],LIME,h,20,Basis.IDENTITY,1.02)
	_ball(c+Vector3(0,.04,.138),Vector3(.244,.18,.189),LIME,h)
	_ball(c+Vector3(0,.129,.165),Vector3(.179,.073,.135),LIME,h)
	for s in [-1,1]:
		var ear := c+Vector3(s*.173,.174,0)
		_grid(6,12,func(u,v):
			var r:float = [0.,.054,.073,.075,.06,.048,0.][roundi(u*6)]
			var z:float = [-.05,-.028,.015,.06,.077,.059,.01][roundi(u*6)]
			var y:float = cos(v*TAU)
			return ear+Vector3(s*(.055+r*(sin(v*TAU)+.48*y)),y*r*1.37,z),
			func(u,_v):return MOSS if u>.7 else LIME,h,ear)
		var eye := c+Vector3(s*.091,.263,.168)
		_ball(eye,Vector3(.066,.054,.03),WHITE,h)
		_ball(eye+Vector3(-s*.011,0,.025),Vector3(.033,.036,.014),BLACK,h,Basis.IDENTITY,4)
		_ball(eye+Vector3(-s*.022,.011,.038),Vector3.ONE*.008,WHITE,h,Basis.IDENTITY,3)
		_tube([c+Vector3(0,.302,.204),c+Vector3(s*.062,.317,.202),c+Vector3(s*.126,.342,.122),c+Vector3(s*.166,.288,.071)],
			func(u,_v):return .045*sin(PI*pow(u,.66))**.46,LIME,h,9,8,Vector2(1,1.1),Vector3.UP)
		_tube([c+Vector3(s*.128,.055,.236),c+Vector3(s*.161,.111,.244),c+Vector3(s*.15,.201,.265)],
			func(u,_v):return .045*(1.-u*u),IVORY,h,10,5)
		_ball(c+Vector3(s*.047,.201,.228),Vector3(.043,.034,.043),BLUSH,h,Basis.IDENTITY,4)
		_ball(c+Vector3(s*.046,.187,.263),Vector3(.017,.011,.01),BLACK,h,Basis.IDENTITY,3)
	_ball(c+Vector3(0,.209,.244),Vector3(.074,.051,.053),BLUSH,h)
	_tube([c+Vector3(-.119,.104,.27),c+Vector3(0,.149,.294),c+Vector3(.119,.104,.27)],func(u,_v):return .007*sin(PI*u),MOSS,h,5,9,Vector2.ONE,Vector3.UP)

func _mane():
	var c:Vector3 = J[2]
	var h := _on("head")
	_ball(c+Vector3(0,.419,-.14),Vector3(.15,.27,.262),HAIR,h)
	# Swept locks, with the lower layers following the back of the neck.
	for row in 5:
		var angle := .22+row*.5
		for s in [-1,0,1]:
			var start := c+Vector3(s*.07,.35,-.07)
			var dir := Vector3(.34*s,cos(angle),-sin(angle))
			var offset := Vector3(0,-sin(angle),-cos(angle))
			var end := start+dir*(.45-.05*absi(s))+offset*.145+Vector3(-.055+row*.013,-.024*absi(s),.04*absi(s))
			_tube([start,start+dir*.22-offset*.034,end],
				func(u,_v):return .109*(1.-u**2.05)*(1.+.07*cos(_v*TAU*3)),HAIR,h,8,6,Vector2(.92,1.12))

func _body():
	_ring(J[1],[[-.32,0],[-.245,.304],[-.105,.369],[.105,.409],[.237,.411],[.319,.299],[.364,.13],[.38,0]],LIME,_on("chest"),20,Basis.IDENTITY,.82)
	_ring(J[0],[[-.202,0],[-.176,.216],[-.083,.348],[.029,.365],[.134,.322],[.158,0]],HIDE_OGRE,_on("pelvis"),20,Basis.IDENTITY,.8)
	_ring(J[0],[[.044,.336],[.055,.372],[.139,.372],[.15,.346]],RED,_on("pelvis"),20,Basis.IDENTITY,.84)
	_box(Vector3(0,.56,.32),Vector3(.084,.06,.024),Basis.IDENTITY,IRON,"pelvis")
	_box(Vector3(0,.56,.345),Vector3(.06,.036,.01),Basis.IDENTITY,HIDE_OGRE,"pelvis")
	for side in 2:
		var s := 1 if side==0 else -1
		var l := 9+side*3
		var a := 3+side*3
		_tube([Vector3(.2*s,.52,.299),Vector3(.21*s,.84,.342),Vector3(.271*s,1.119,.11),Vector3(.259*s,1.117,-.113),Vector3(.204*s,.9,-.303),Vector3(.193*s,.53,-.271)],
			func(_u,_v):return .066,RED,_on("chest"),8,14,Vector2(1,.46))
		_box(Vector3(.21*s,.818,.364),Vector3(.057,.014,.015),Basis.IDENTITY,IRON,"chest")
		_ring(J[l],[[-.28,.124],[-.174,.158],[-.078,.173],[.037,.154],[.086,0]],HIDE_OGRE,_on(BONES[l]),14)
		_ring(J[l+1],[[-.095,.104],[-.038,.111],[.018,.105]],LIME,_on(BONES[l+1]),12)
		_ring(J[l+1],[[-.074,.105],[-.068,.148],[-.011,.151],[.008,.12]],HIDE_OGRE,_on(BONES[l+1]),14)
		var foot:Vector3 = J[l+2]+Vector3(0,0,.028)
		_ring(foot,[[-.033,0],[-.032,.121],[.011,.134],[.068,.112],[.11,0]],LIME,_on(BONES[l+2]),14,Basis.IDENTITY,1.25)
		for j in [-1,0,1]:
			_ball(foot+Vector3(.077*j,.012,.131-.018*abs(j)),Vector3(.054,.046,.077),LIME,_on(BONES[l+2]),Basis.IDENTITY,4)
		_arm_parts(a)

func _arm_parts(a:int):
	var axis := Basis(Quaternion(Vector3.UP,(J[a+1]-J[a]).normalized()))
	_ring(J[a],[[-.145,0],[-.111,.123],[0,.169],[.122,.155],[.221,.152],[.31,.128],[.4,0]],LIME,_on(BONES[a]),14,axis)
	axis = Basis(Quaternion(Vector3.UP,(J[a+2]-J[a+1]).normalized()))
	var w := _on(BONES[a+1])
	_ring(J[a+1],[[-.135,0],[-.079,.126],[.046,.15],[.228,.134],[.304,.089],[.33,0]],LIME,w,14,axis)
	_ring(J[a+1],[[.071,.137],[.081,.156],[.103,.157],[.11,.149],[.216,.14],[.225,.147],[.25,.144],[.255,.12]],IRON,w,14,axis)
	for j in 7:
		var t := TAU*j/7.
		_ball(J[a+1]+axis*Vector3(.146*cos(t),.147,.146*sin(t)),Vector3.ONE*.015,STEEL,w,Basis.IDENTITY,3)
	var hand := _on(BONES[a+2])
	_ball(J[a+2],Vector3(.136,.134,.14),LIME,hand)
	for j in [-1,0,1]:
		_ball(J[a+2]+Vector3(j*.064,.011,.084),Vector3(.05,.111,.055),LIME,hand,Basis.IDENTITY,4)

func _club():
	var on := _on("p0")
	var c:Vector3 = J[16]
	blade_a = c-Vector3.RIGHT*END
	blade_b = c+Vector3.RIGHT*END
	blade_width = Vector3.UP
	_ring(c,[[-END,.133],[-.46,.103],[-.36,.094],[.36,.094],[.46,.103],[END,.133]],IVORY,on,16,Basis(Vector3.BACK,-PI/2))
	for s in [-1,1]:
		for j in [-1,1]:
			_ball(c+Vector3(END*s,j*.093,0),Vector3(.153,.145,.16),IVORY,on)
