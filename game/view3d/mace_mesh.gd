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

func _helm():
	var c:Vector3 = J[2]
	var on := _on("head")
	_ring(c,[[-.012,0],[-.012,.241],[0,.272],[.014,.282],[.453,.282],[.486,.281],[.506,.274],[.528,.236],[.555,.155],[.57,.08],[.574,0]],SILVER,on,36,Basis.IDENTITY,.96)
	_ring(c,[[.436,.28],[.442,.286],[.497,.285],[.515,.268],[.54,.21],[.534,.207]],RED,on,36,Basis.IDENTITY,.96)
	for s in [-1,1]:
		var axis := Basis(Vector3.BACK,-s*PI/2)
		_ring(c+Vector3(s*.276,.21,0),[[-.01,.069],[.01,.074],[.025,.066],[.026,.055],[.033,.051],[.04,.033],[.042,0]],SILVER,on,16,axis)
	# The brow and vertical slit wrap around the barrel.
	c.y += .027
	for rim in [true,false]:
		var pad := .018 if rim else 0.
		for bar in [true,false]:
			var half := (.20 if bar else .061)+pad
			var bottom := (.19 if bar else .024)-pad
			var top := (.298 if bar else .191)+pad
			_grid(1,18,func(u,v):
				var x:float = (2*v-1)*half
				return c+Vector3(x,lerpf(bottom,top,u),.96*sqrt(.282**2-x*x)+(.005 if rim else .009)),SILVER if rim else SLOT,on,c)
	var edge := [Vector2(-.2,.298),Vector2(.2,.298),Vector2(.2,.19),Vector2(.061,.19),Vector2(.061,.024),Vector2(-.061,.024),Vector2(-.061,.19),Vector2(-.2,.19)]
	for i in edge.size():
		var line := []
		for j in 9:
			var t:Vector2 = edge[i-1].lerp(edge[i],j/8.)
			line.append(c+Vector3(t.x,t.y,.96*sqrt(.282**2-t.x*t.x)+.016))
		_tube(line,func(_u,_v):return .012,SILVER,on,6,8,Vector2(0.99,1),Vector3.BACK)

func _armor():
	_ring(J[1],[[-.097,.18],[-.065,.239],[.025,.264],[.107,.269],[.18,.245],[.233,.18],[.24,0]],SILVER,_on("chest"),24,Basis.IDENTITY,.84)
	_ring(J[0],[[-.09,0],[-.07,.172],[.019,.244],[.115,.225],[.14,0]],SLATE,_on("pelvis"),20,Basis.IDENTITY,.85)
	_ring(J[0],[[.081,.216],[.088,.25],[.162,.25],[.17,.23]],RED,_on("pelvis"),24,Basis.IDENTITY,.88)
	_box(Vector3(0,.515,.222),Vector3(.07,.062,.022),Basis.IDENTITY,SILVER,"pelvis")
	_box(Vector3(0,.515,.244),Vector3(.042,.036,.01),Basis.IDENTITY,LEATHER,"pelvis")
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
	blade_b = blade_a+Vector3.UP*.43
	_ring(blade_a,[[-.086,0],[-.082,.042],[.298,.04],[.318,0]],LEATHER,hand,12)
	for i in 6:
		var h := .074+i*.033
		_ring(blade_a,[[h,.04],[h+.005,.043],[h+.03,.043],[h+.033,.04]],LEATHER,hand,10)
	_ring(blade_a,[[.272,.04],[.28,.055],[.339,.055],[.35,.044]],BRASS,hand,14)
	_ring(blade_b,[[-.102,0],[-.092,.046],[-.061,.082],[0,.102],[.061,.082],[.092,.046],[.102,0]],BRASS,hand,18)
	for axis in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		_ring(blade_b,[[.089,.034],[.102,.038],[.17,.008],[.173,0]],SILVER,hand,10,Basis(Quaternion(Vector3.UP,axis)))
