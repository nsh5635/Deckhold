extends RefCounted
const BONES := ["pelvis","chest","head","ual","lal","hal","uar","lar","har","thl","cal","fol","thr","car","for","skirt","p0","p1","p2","p3","p4"]
const B := {"pelvis":0,"chest":1,"head":2,"ual":3,"lal":4,"hal":5,"uar":6,"lar":7,"har":8,"thl":9,"cal":10,"fol":11,"thr":12,"car":13,"for":14,"skirt":15,"p0":16,"p1":17,"p2":18,"p3":19,"p4":20}
const PLUME := [Vector3(0,.475,-.035), Vector3(.023,.603,-.10), Vector3(.116,.56,-.265), Vector3(.18,.42,-.39), Vector3(.20,.14,-.405), Vector3(.26,.135,-.50)]
const HEAD_C := Vector3(0,.235,.015)
const STEEL := [Color(.60,.65,.72), .75, .30]
const DARK := [Color(.24,.27,.33), .7, .36]
const GOLD := [Color(.86,.60,.24), .75, .33]
const RED := [Color(.65,.075,.09), 0.0, .72]
const BROWN := [Color(.33,.18,.11), 0.0, .55]
const SKIN := [Color(1.0,.79,.64), 0.0, .6]
const BLACK := [Color(.07,.06,.08), 0.0, .3]
const WHITE := [Color(.98,.98,1), 0.0, .3]

var mesh: ArrayMesh
var skin: Skin
var J := []
var S := 1.0
var blade_a: Vector3
var blade_b: Vector3
var V := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()
var U := PackedVector2Array()
var grain := PackedVector2Array()
var BI := PackedInt32Array()
var BW := PackedFloat32Array()
var IX := PackedInt32Array()

var blade_width: Vector3

var profile: Dictionary

func _palm(a: int) -> Vector3:
	return (J[a+2] - J[a+1]).normalized() * .045


# --- 메시 만들기 ---
func _init(m: Dictionary, spec: Dictionary) -> void:
	profile = spec
	var r: Dictionary = m.rest
	S = .30 / r["thigh_l"].origin.y
	J.resize(21)
	J[0] = Vector3(0, r["pelvis"].origin.y * S, 0)
	J[1] = J[0] + Vector3(0,.10,0)
	J[2] = J[0] + Vector3(0,.235,0)
	for s in 2:
		var sd: String = ["_l","_r"][s]
		var sx: float = 1.0 if s == 0 else -1.0
		var a := 3 + s*3
		J[a] = J[0] + Vector3(profile.shoulder*sx,.195,0)
		J[a+1] = J[a] + (r["lowerarm"+sd].origin - r["upperarm"+sd].origin).normalized() * profile.upper
		J[a+2] = J[a+1] + (r["hand"+sd].origin - r["lowerarm"+sd].origin).normalized() * profile.lower
		var l := 9 + s*3
		J[l] = Vector3(profile.hip*sx, .30, 0)
		J[l+1] = J[l] + (r["calf"+sd].origin - r["thigh"+sd].origin) * S
		J[l+2] = J[l+1] + (r["foot"+sd].origin - r["calf"+sd].origin) * S
	J[15] = J[0]
	for i in 5: J[16+i] = J[2] + PLUME[i]
	_build_body(m)
	_finish()

func _build_body(m: Dictionary):
	if profile.stars:
		_goblin()
	else:
		_knight(m)

func _knight(m: Dictionary):
	_torso()
	var start := V.size()
	_head()
	for i in range(start,V.size()):
		if BI[i*4] == 2 and V[i].y < J[2].y+.47:
			V[i] = J[2]+(V[i]-J[2])*Vector3(.92,1.,.94)
	_arms(m); _legs()

func _finish():
	mesh = ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_TEX_UV2] = grain
	arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_BONES] = BI; arr[Mesh.ARRAY_WEIGHTS] = BW; arr[Mesh.ARRAY_INDEX] = IX
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sh := Shader.new()
	sh.code = "shader_type spatial;render_mode cull_disabled;uniform bool blue=false; void fragment(){vec3 col=COLOR.rgb;if(col.r>col.g*3.0 && col.r>0.37){float k=clamp(col.r*1.54,0.61,1.0);col=k*(blue?vec3(.15,.535,1.):vec3(1.,.30,.21));EMISSION=col*0.095;}vec3 c=pow(col,vec3(2.05));float wood=UV2.x+0.16*sin(UV2.y); c*=1.0+0.048*sin(wood*7.0)+0.023*sin(wood*13.7); ALBEDO=c;SPECULAR=0.32;METALLIC=UV.x;ROUGHNESS=UV.y;RIM=0.14;RIM_TINT=0.6;}"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mesh.surface_set_material(0, mat)
	skin = Skin.new()
	for i in BONES.size(): skin.add_bind(i, Transform3D(Basis.IDENTITY, -J[i]))

func tris() -> int: return IX.size() / 3

func _grid(rows: int, cols: int, f: Callable, paint, w: Callable, center = null) -> void:
	var o := V.size()
	var P := PackedVector3Array()
	for i in rows + 1:
		for j in cols + 1: P.append(f.call(float(i)/rows, float(j)/cols))
	var nn := PackedVector3Array(); nn.resize(P.size())
	var tr := PackedInt32Array()
	var mid := Vector3.ZERO
	for p in P: mid += p
	mid /= P.size()
	if center != null: mid = center
	var vote := 0.0
	for i in rows:
		for j in cols:
			var a := i*(cols+1)+j
			var b := a+1; var c := a+cols+1; var d := c+1
			for t in [[a,b,c],[b,d,c]]:
				var n := (P[t[1]]-P[t[0]]).cross(P[t[2]]-P[t[0]])
				if n.length_squared() < 1e-18: continue
				for k in t: nn[k] += n; tr.append(k)
				vote += n.dot(P[t[0]] - mid)
	for i in rows + 1:
		var a := i*(cols+1); var b := a+cols
		if P[a].distance_to(P[b]) < 1e-4:
			var s := nn[a]+nn[b]; nn[a] = s; nn[b] = s
	for i in [0, rows]:
		var a: int = i*(cols+1)
		if P[a].distance_to(P[a+cols/2]) < 1e-4:
			var s := Vector3.ZERO
			for j in cols+1: s += nn[a+j]
			for j in cols+1: nn[a+j] = s
	var sg := 1.0 if vote > 0 else -1.0
	for i in P.size():
		var pt = paint.call(float(i/(cols+1))/rows, float(i%(cols+1))/cols) if paint is Callable else paint
		_vert(P[i], (nn[i]*sg).normalized(), pt, w.call(P[i]))
	# Godot 앞면은 시계 방향
	for i in range(0, tr.size(), 3):
		if sg > 0: IX.append_array([o+tr[i], o+tr[i+2], o+tr[i+1]])
		else: IX.append_array([o+tr[i], o+tr[i+1], o+tr[i+2]])

func _vert(p: Vector3, n: Vector3, pt: Array, w: Array) -> void:
	grain.append(Vector2(p.x*51.+p.z*25.,p.y*17.) if pt==WOOD or pt[2]==.561 else Vector2.ZERO)
	V.append(p); N.append(n if n.length() > .5 else Vector3.UP); C.append(pt[0]); U.append(Vector2(pt[1], pt[2]))
	for k in 4:
		BI.append(w[k*2] if k*2 < w.size() else 0)
		BW.append(w[k*2+1] if k*2 < w.size() else 0.0)

func _on(b: String) -> Callable:
	var i: int = B[b]
	return func(_p): return [i, 1.0]

func _ball(c: Vector3, r: Vector3, pt, w: Callable, bs := Basis.IDENTITY, n := 12) -> void:
	_grid(mini(n,7) if (profile.stars or profile.bow) and n==7 else mini(n,5), 14 if (profile.stars or profile.bow) and n==7 else mini(n,5)*2, func(u,v):
		var th: float = u*PI; var ph: float = v*TAU
		return c + bs * (Vector3(sin(th)*sin(ph), cos(th), sin(th)*cos(ph)) * r), pt, w, c)

func _tube(path: Array, rad: Callable, pt, w: Callable, cols := 14, steps := 20, squash := Vector2.ONE, side := Vector3.RIGHT) -> void:
	var cv := Curve3D.new()
	cv.bake_interval = .008
	for i in path.size():
		var tan := Vector3.ZERO
		if i > 0 and i < path.size()-1: tan = (path[i+1]-path[i-1])/6.0
		cv.add_point(path[i], -tan, tan)
	var L := cv.get_baked_length()
	var ring := func(u, v):
		var p := cv.sample_baked(u*L, true)
		var d := (cv.sample_baked(minf(u*L+.004,L), true) - cv.sample_baked(maxf(u*L-.004,0), true)).normalized()
		var x := (side - d*side.dot(d)).normalized()
		var y := d.cross(x)
		var r: float = rad.call(u, v)
		return p + x*cos(v*TAU)*r*squash.x + y*sin(v*TAU)*r*squash.y
	_grid(steps, cols, ring, pt, w)

func _box(c: Vector3, h: Vector3, bs: Basis, pt, b: String) -> void:
	# 모서리가 둥근 상자
	_grid(4, 8, func(u,v):
		var th: float = u*PI; var ph: float = v*TAU
		var d := Vector3(sin(th)*sin(ph), cos(th), sin(th)*cos(ph))
		var e := .32
		var s := Vector3(signf(d.x)*pow(absf(d.x),e), signf(d.y)*pow(absf(d.y),e), signf(d.z)*pow(absf(d.z),e))
		return c + bs*(s*h), pt, _on(b), c)

func _torso() -> void:
	var y0: float = J[0].y
	var w := func(p: Vector3):
		var t := smoothstep(y0-.01, y0+.12, p.y)
		return [0, 1.0-t, 1, t]
	var prof := [[-.03,.128],[.03,.132],[.09,.143],[.15,.150],[.195,.138],[.225,.095],[.25,.05]]
	_grid(6, 20, func(u,v):
		var x: float = u*(prof.size()-1); var i := mini(int(x), prof.size()-2)
		var h: float = lerpf(prof[i][0], prof[i+1][0], x-i); var r: float = lerpf(prof[i][1], prof[i+1][1], smoothstep(0,1,x-i))
		return Vector3(sin(v*TAU)*r, y0+h, cos(v*TAU)*r*.86), RED, w)
	# 치마: 허벅지를 반쯤 따라간다
	var ws := func(p: Vector3):
		var t := clampf((y0+.02-p.y)/.17, 0, 1)
		var l := smoothstep(-.09,.09,p.x)
		var leg := smoothstep(0.0,.75,t)*.86
		return [15, 1.0-leg, 9, leg*l, 12, leg*(1.0-l)]
	var sk_f := func(u,v):
		var fold: float = 1.0 + .065*u*cos(v*TAU*8)
		var r: float = lerpf(.132,.200,pow(u,.7))*fold
		return Vector3(sin(v*TAU)*r, y0+.02-.165*u, cos(v*TAU)*r*.88)
	_grid(6, 32, sk_f, func(u,_v): return GOLD if u > .90 else RED, ws)
	_grid(6, 20, func(u,v):
		var q: float = u*TAU
		var r: float = .134+.013*cos(q)
		return Vector3(sin(v*TAU)*r, y0+.022+.026*sin(q), cos(v*TAU)*r*.88), BROWN, func(_p): return [0,1.0], Vector3(0,y0+.022,0))
	_box(Vector3(0,y0+.022,.128), Vector3(.046,.038,.012), Basis.IDENTITY, GOLD, "pelvis")
	_box(Vector3(0,y0+.022,.137), Vector3(.018,.015,.008), Basis.IDENTITY, BROWN, "pelvis")
	# 붉은 목도리 겸 목 이음
	_ball(J[2]+Vector3(0,-.022,-.005), Vector3(.100,.069,.092), RED, func(_p): return [1,.6,2,.4])

func _head() -> void:
	var c: Vector3 = J[2] + HEAD_C
	var on := _on("head")
	var R := Vector3(.250,.245,.258)
	var sp := func(th: float, ph: float, k: float): return c + Vector3(sin(th)*sin(ph), cos(th), sin(th)*cos(ph))*R*k
	_grid(9,20,func(u,v): return sp.call(PI*u,TAU*v,.90),SKIN,on,c)
	_grid(8,32,func(u,v): return sp.call(1.29*u,TAU*v,1.0),[Color(.30,.37,.52),.74,.32],on,c)
	var plate := func(u: float,ph: float):
		return c+Vector3(.251*sin(ph),.081-.229*u,.258*cos(ph)) * Vector3(1-.063*u,1,1-.063*u)
	var hw := .68
	_grid(4,24,func(u,v): return plate.call(u,lerpf(hw,TAU-hw,v)),STEEL,on,c)
	_grid(2,32,func(u,v): return c+(plate.call(.22*u,TAU*v)-c)*1.022,GOLD,on,c)
	_grid(1,32,func(u,v): return sp.call(1.18+.06*u,TAU*v,1.005),DARK,on,c)
	for side: float in [-1.,1.]:
		_tube([plate.call(0,side*hw),plate.call(1,side*hw)],func(_u,_v): return .012,GOLD,on,6,2)
	_grid(1,24,func(u,v): return c+(plate.call(.94+.06*u,lerpf(hw,TAU-hw,v))-c)*1.014,GOLD,on,c)
	_grid(14,4,func(u,v):
		var t: float = lerpf(1.29,-1.29,u)
		return sp.call(t,0.,1.01)+Vector3((v-.5)*.048,0,0),GOLD,on,c)
	var mask := func(u: float,v: float):
		var side := absf(v)
		return c+Vector3(v*(.159-.013*u),-.058+.021*side-u*(.19-.088*side),.272-.080*side-.035*u)
	_grid(4,12,func(u,v): return mask.call(u,2*v-1),STEEL,on,c)
	for edge: float in [0.,1.]:
		_tube([mask.call(edge,-1.),mask.call(edge,0.),mask.call(edge,1.)],func(_u,_v): return .007,GOLD if edge else DARK,on,6,8,Vector2.ONE,Vector3.UP)
	for x: float in [-.54,-.21,.21,.54]:
		_grid(2,2,func(u,v): return mask.call(.14+.40*u,x+.049*(2*v-1))+Vector3.BACK*.003,DARK,on,c)
	for s: float in [-1.0, 1.0]:
		var ph := deg_to_rad(20)*s
		var bs := Basis(Vector3.UP, ph)
		var e: Vector3 = sp.call(deg_to_rad(90), ph, .905)
		_ball(e, Vector3(.045,.037,.012), WHITE, on, bs, 10)
		_ball(e + bs*Vector3(-.006*s,-.002,.008), Vector3(.029,.032,.010), [Color(.20,.11,.08),0.0,.2], on, bs, 10)
		_ball(e + bs*Vector3(-.006*s+.009,.012,.017), Vector3(.009,.010,.004), WHITE, on, bs, 6)
		_ball(e + bs*Vector3(-.004*s,.030,.020), Vector3(.055,.013,.014), [Color(.36,.09,.06),0.0,.7], on, bs*Basis(Vector3.BACK,.30*s), 8)
		_ball(c + Vector3(R.x*.975*s,-.002,.035), Vector3(.018,.029,.029), GOLD, on, Basis.IDENTITY, 8)
	# 볏
	_grid(3,12,func(u,v):
		var point: Vector3 = mask.call(1.,2*v-1)
		return point.lerp(c+Vector3((v-.5)*.22,-.194,-.045),u),DARK,on,c)
	_ball(J[2]+PLUME[0]+Vector3.ZERO, Vector3(.050,.040,.050), GOLD, on)
	_tube([J[2]+PLUME[0]-Vector3(0,.02,0), J[2]+PLUME[0].lerp(PLUME[1],.35)], func(_u,_v): return .036, GOLD, on, 12, 4)
	var pl := []
	for p in PLUME: pl.append(J[2]+p)
	pl.insert(5,J[2]+Vector3(.225,.098,-.45))
	var wp := func(p: Vector3):
		var best := 0; var bt := 0.0; var bd := 9.0
		for i in 5:
			var a: Vector3 = J[2]+PLUME[i]; var d: Vector3 = PLUME[i+1]-PLUME[i]
			var t := clampf((p-a).dot(d)/d.length_squared(),0,1)
			var dd := p.distance_to(a+d*t)
			if dd < bd: bd = dd; best = i; bt = t
		if bt > .5 and best < 4: return [16+best, 1.5-bt, 17+best, bt-.5]
		if bt < .5 and best > 0: return [16+best, .5+bt, 15+best, .5-bt]
		return [16+best, 1.0]
	_tube(pl, func(u,v):
		var r: float = .032 + .092*sin(pow(u,.75)*PI)
		return maxf(r*(1.0-smoothstep(.66,1.0,u)*.97)*(1.0+.09*cos(v*TAU*6)), .002),
		func(u,v): return [Color(.76,.09,.17).lerp(Color(.39,.035,.10), .5-.5*cos(v*TAU*6)), 0.0, .5], wp, 24, 29, Vector2(.94,1.0))

func _limb_w(a: int, blend: float) -> Callable:
	return func(p: Vector3):
		var d: Vector3 = (J[a+1]-J[a]).normalized()
		var t := smoothstep(-blend, blend, (p-J[a+1]).dot(d))
		return [a, 1.0-t, a+1, t]

func _arms(m: Dictionary) -> void:
	for s in 2:
		var a := 3+s*3
		var hb: String = ["hal","har"][s]
		var sd: String = ["_l","_r"][s]
		var d: Vector3 = (J[a+2]-J[a+1]).normalized()
		var w := _limb_w(a, .035)
		_ball(J[a], Vector3(.066,.064,.064), RED, func(_p): return [a,.6,1,.4])
		_tube([J[a], J[a+1], J[a+2]], func(u,_v): return .058 if u<.40 else (.064 if u<.46 else (.044 if u<.56 else lerpf(.050,.058,(u-.56)/.44))),
			func(u,_v): return RED if u<.40 else (GOLD if u<.46 else (BROWN if u<.56 else (GOLD if u<.61 or u>.94 else DARK))), w, 10, 16, Vector2.ONE, Vector3.UP)
		var pc: Vector3 = J[a+2] + _palm(a)
		_ball(pc, Vector3(.054,.052,.054), SKIN, _on(hb))
		var r: Dictionary = m.rest
		var across: Vector3 = (r["index_01"+sd].origin - r["pinky_01"+sd].origin)
		across = (across - d*across.dot(d)).normalized()
		_ball(pc + across*.040 + d*.012, Vector3(.020,.020,.024), SKIN, _on(hb), Basis.IDENTITY, 6)
		for finger in 4:
			_ball(pc+d*.035+across*(finger-1.5)*.021, Vector3.ONE*.017, SKIN, _on(hb), Basis.IDENTITY, 3)
		if s == 1:
			var z := across.cross(d).normalized()
			var bs := Basis(d, across, d.cross(across))
			_tube([pc-across*.085, pc+across*.075], func(_u,_v): return .016, BROWN, _on(hb), 10, 4, Vector2.ONE, d)
			_ball(pc-across*.095, Vector3(.026,.026,.026), GOLD, _on(hb), Basis.IDENTITY, 8)
			_ball(pc+across*.078, Vector3(.093,.016,.066), GOLD, _on(hb), bs, 6)
			blade_width = d
			blade_a = pc+across*.09
			blade_b = pc+across*.53
			_blade(blade_a, blade_b, d, z, hb)

func _blade(a: Vector3, b: Vector3, x: Vector3, z: Vector3, bone: String) -> void:
	var up := (b-a).normalized(); var L := a.distance_to(b)
	var st := [[0.0,.050,.019],[.82,.048,.016],[1.0,.0,.0]]
	var w: Array = _on(bone).call(Vector3.ZERO)
	for i in 2:
		for k in 4:
			var o: Array = [[1,0],[0,1],[-1,0],[0,-1],[1,0]]
			var P := []
			for e in [[i,k],[i,k+1],[i+1,k],[i+1,k+1]]:
				var q: Array = st[e[0]]
				P.append(a + up*L*q[0] + x*o[e[1]][0]*q[1] + z*o[e[1]][1]*q[2])
			var n: Vector3 = (x*(o[k][0]+o[k+1][0])*.36 + z*(o[k][1]+o[k+1][1])).normalized()
			var col := [Color(.86,.89,.94) if (k%2)==0 else Color(.70,.75,.82), .55, .25]
			for t in [[0,1,2],[1,3,2]]:
				var g: Vector3 = (P[t[1]]-P[t[0]]).cross(P[t[2]]-P[t[0]])
				if g.length() < 1e-9: continue
				var od: Array = t if g.dot(n) < 0 else [t[0],t[2],t[1]]
				for v in od:
					IX.append(V.size()); _vert(P[v], n, col, w)

func _legs() -> void:
	for s in 2:
		var l := 9+s*3
		var fb: String = ["fol","for"][s]
		_tube([J[l]+Vector3(0,.02,0), J[l+1], J[l+2]], func(u,_v): return lerpf(.060,.054,u/.5) if u<.5 else (.070 if u<.58 else .060),
			func(u,_v): return [Color(.22,.20,.25),0.0,.8] if u<.5 else ([Color(.45,.27,.16),0.0,.55] if u<.58 else BROWN), _limb_w(l,.04), 10, 12, Vector2.ONE, Vector3.RIGHT)
		var f: Vector3 = J[l+2]
		var fy := f.y
		_grid(6, 12, func(u,v):
			var th: float = u*PI; var ph: float = v*TAU
			var p := Vector3(sin(th)*sin(ph)*.064, cos(th)*.052, sin(th)*cos(ph)*.105)
			if p.z > 0: p.y *= 1.0-.18*p.z/.105
			return Vector3(f.x+p.x, maxf(.05+p.y, .004), f.z+.040+p.z), func(u,_v): return BLACK if u>.72 else BROWN, _on(fb), Vector3(f.x,.05,f.z+.04))
const GREEN = [Color("#80aa66"),0.,.55]
const HIDE = [Color("#905738"),0.,.65]
const WOOD = [Color("#bd8b65"),0.,.61]
const PANTS = [Color("#27212c"),0.,.74]
const IRON = [Color("#a9afbe"),.62,.34]

func _ring(c: Vector3, profile: Array, pt, w: Callable, n := 20, bs := Basis.IDENTITY, depth := 1.):
	_grid(profile.size()-1,n,func(u,v):
		var p = profile[roundi(u*(profile.size()-1))]
		return c+bs*Vector3(p[1]*sin(v*TAU),p[0],p[1]*cos(v*TAU)*depth),pt,w,c)

func _goblin():
	var on := _on("head")
	var c: Vector3 = J[2]+Vector3(0,.179,.013)
	# Broad cheeks and projecting lower lip
	_grid(14,28,func(u,v):
		var y := cos(u*PI)
		var r := sin(u*PI)
		return c+Vector3(.215*r*sin(v*TAU),.196*y,.204*r*cos(v*TAU)+.077*smoothstep(.02,.78,-y)),func(u,v):
			var cheek := exp(-100.*pow(u-.59,2.)-6.*pow(absf(sin(v*TAU))-.49,2.))
			var shade := 1.-.21*exp(-145.*pow(u-.44,2.))-.12*smoothstep(.72,.94,u)
			return [GREEN[0].lerp(Color("#d9a56d"),.25*cheek)*Color(shade,shade,shade),0.,.56],on,c)
	var cap := c+Vector3(0,.047,-.012)
	_grid(8,28,func(u,v):
		return cap+Vector3(.211*sin(u*1.55)*sin(v*TAU),.181*cos(u*1.55),.215*sin(u*1.55)*cos(v*TAU)),STEEL,on,cap)
	_ring(cap,[[-.024,.217],[-.024,.226],[-.017,.229],[.032,.229],[.039,.225],[.039,.216]],func(u,_v):return RED if u>.25 and u<.75 else IRON,on,28)
	for i in 12:
		var b := Basis(Vector3.UP,(i+.5)*TAU/12)
		_ball(cap+b*Vector3(0,.009,.23),Vector3(.013,.013,.009),IRON,on,b,4)
	for s:float in [-1.,1.]:
		var b := Basis(Vector3.UP,s*.422)
		var e := c+b*Vector3(0,-.011,.2)
		_ball(e,Vector3(.062,.045,.027),[Color("#dbdad6"),0.,.6],on,b,7)
		_ball(e+b*Vector3(-s*.019,0,.021),Vector3(.024,.032,.009),[Color("#462613"),0.,.34],on,b)
		_ball(e+b*Vector3(-s*.019,0,.028),Vector3(.017,.025,.005),BLACK,on,b,4)
		_ball(e+b*Vector3(-s*.019-.007,.012,.033),Vector3(.006,.008,.003),WHITE,on,b,3)
		_ball(e+b*Vector3(0,.036,.016),Vector3(.054,.012,.015),[Color("#351e12"),0.,.8],on,b*Basis(Vector3.BACK,s*-.095),4)
		_ball(c+Vector3(s*.018,-.077,.252),Vector3(.008,.006,.006),[Color("#274122"),0.,.85],on,Basis.IDENTITY,3)
	_ball(c+Vector3(0,-.062,.229),Vector3(.044,.028,.032),GREEN,on)
	_tube([c+Vector3(-.066,-.129,.218),c+Vector3(0,-.118,.235),c+Vector3(.066,-.129,.218)],func(u,_v):return .004*sin(PI*u),BLACK,on,6,10,Vector2.ONE,Vector3.UP)
	_goblin_body()
	_gear()

func _goblin_body():
	var p: Vector3 = J[0]
	var w := func(v):
		var t := smoothstep(p.y,p.y+.13,v.y)
		return [0,1.-t,1,t]
	_ring(p,[[-.089,.176],[-.078,.175],[.006,.142],[.052,.148],[.132,.166],[.193,.155],[.23,.113],[.245,.075]],func(u,_v): return RED if u<.31 else HIDE,w,22,Basis.IDENTITY,.88)
	_ball(J[2]+Vector3.UP*.04,Vector3(.104,.106,.101),GREEN,_on("chest"))
	_ring(p,[[.016,.145],[.019,.159],[.077,.16],[.081,.145]],BROWN,w,22,Basis.IDENTITY,.9)
	_box(p+Vector3(0,.048,.147),Vector3(.048,.042,.012),Basis.IDENTITY,IRON,"pelvis")
	_box(p+Vector3(0,.048,.157),Vector3(.031,.026,.01),Basis.IDENTITY,BROWN,"pelvis")
	_box(p+Vector3(-.143,.004,.073),Vector3(.047,.061,.04),Basis(Vector3.UP,-.8),BROWN,"pelvis")
	_box(p+Vector3(0,.048,.17),Vector3(.019,.004,.005),Basis.IDENTITY,IRON,"pelvis")
	_box(p+Vector3(-.092,.05,.122),Vector3(.012,.038,.012),Basis(Vector3.UP,-.65),HIDE,"pelvis")
	for s:float in [-1.,1.]:
		_ball(p+Vector3(.066*s,.048,.132),Vector3.ONE*.005,BLACK,w,Basis.IDENTITY,3)
		_tube([p+Vector3(0,.08,.14),p+Vector3(0,.166,.147),p+Vector3(.074*s,.228,.093)],func(_u,_v):return .003,BROWN,w,5,7,Vector2.ONE,Vector3.FORWARD)
	for i in 2:
		var a := 3+i*3
		var l := 9+i*3
		var hand := _on(BONES[a+2])
		_ball(J[a],Vector3(.08,.081,.079),RED,_on(BONES[a]))
		_tube([J[a],J[a+1],J[a+2]],func(u,_v):return .075 if u<.35 else .063+.016*sin((u-.35)*PI/.65),func(u,_v):return RED if u<.29 else (BROWN if u<.36 else GREEN),_limb_w(a,.044),12,12,Vector2.ONE,Vector3.UP)
		var palm:Vector3 = J[a+2]+_palm(a)
		_ball(palm,Vector3(.073,.078,.069),GREEN,hand)
		_ball(palm+Vector3(0,.01,.045),Vector3(.03,.034,.028),GREEN,hand,Basis.IDENTITY,4)
		_tube([J[l]+Vector3.UP*.03,J[l+1],J[l+2]],func(u,_v):return .089 if u<.53 else (.077 if u<.62 else .056),func(u,_v):return PANTS if u<.62 else GREEN,_limb_w(l,.045),12,12)
		var foot := _on(BONES[l+2])
		var f:Vector3 = J[l+2]
		f.y = .012
		f.z += .026
		_ring(f,[[0,.063],[.028,.067],[.055,.05],[.072,.024],[.074,0]],GREEN,foot,14,Basis.IDENTITY,1.35)
		_ring(f,[[-.012,0],[-.012,.065],[.003,.068],[.008,.062]],BROWN,foot,14,Basis.IDENTITY,1.35)

		_tube([f+Vector3(-.067,.012,.018),f+Vector3(-.046,.06,.018),f+Vector3(0,.075,.018),f+Vector3(.046,.06,.018),f+Vector3(.067,.012,.018)],func(_u,_v):return .005,BROWN,foot,5,10,Vector2.ONE,Vector3.FORWARD)

func _gear():
	var hand := _on("har")
	var p:Vector3 = J[8]+_palm(6)
	blade_a = p
	blade_b = p+Vector3.UP*.56
	blade_width = Vector3.RIGHT
	_ring(p,[[-.162,0],[-.16,.037],[-.15,.042],[.394,.046],[.41,.057],[.459,.058]],_grain,hand,16)
	_ring(p,[[.372,.046],[.377,.055],[.39,.055],[.394,.046]],BROWN,hand,16)
	for i in 3:
		var h := blade_b+Vector3(0,0,(i-1)*.079)
		_grid(8,16,func(u,v):
			var d := Vector3(sin(u*PI)*sin(v*TAU),cos(u*PI),sin(u*PI)*cos(v*TAU))
			var k := Vector3(signf(d.x)*pow(absf(d.x),.24),signf(d.y)*pow(absf(d.y),.24),signf(d.z)*pow(absf(d.z),.24))
			return h+k*Vector3(.105,.11,.04),_grain,hand,h)
	var shield := _on("hal")
	var c:Vector3 = J[5]+_palm(3)+Vector3.BACK*.072
	var bs := Basis(Vector3.RIGHT,PI/2)
	_ring(c,[[-.024,.151],[-.024,.185],[-.017,.193],[.018,.193],[.026,.185],[.026,.154],[.018,.151],[-.024,.151]],func(u,_v):return RED if u>.22 and u<.64 else IRON,shield,28,bs)
	_ring(c,[[-.021,0],[-.021,.157],[ .018,.157],[.018,0]],WOOD,shield,32,bs)
	for i in range(-2,3):
		var x := i*.06+.018
		var y := sqrt(.154**2-x*x)
		_tube([c+Vector3(x,-y,.018),c+Vector3(x,y,.018)],func(_u,_v):return .002,BROWN,shield,5,1)
	_ball(c+Vector3.BACK*.022,Vector3(.043,.043,.018),IRON,shield)

func _grain(_u,v):
	return [WOOD[0].lerp(BROWN[0],.12+.11*cos(v*TAU*7)),0.,.561]