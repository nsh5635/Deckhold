class_name Butterflies
extends MultiMeshInstance3D
## Butterflies ("butterflies" in its unit.json says how many) and little spirits of light ("spirits": groups, each with
## a "kind", how many, in which "colors", how large ("size") and with how much of a "tail") that live around
## a unit, all in one draw call. They follow when it walks, some butterflies shoot forward with a blow and the
## spirits stir, and all are gone when it falls.

const WINGS: Array[Color] = [Color("a4f26a"), Color("74ea84"), Color("c6f57a"), Color("5fe090")]
const KINDS: Array[String] = ["lights", "souls", "sparks", "petals", "wind"]
const COLORS: Array = [["7dff9a"], ["cbb8ff", "e9e2ff"], ["62b4ff"], ["ffa9c9", "ffd0de"], ["d6ecff"]] ## where the unit names none
const UPPER: Array[Vector2] = [Vector2(0.003, 0.004), Vector2(0.018, 0.032), Vector2(0.044, 0.058), Vector2(0.068, 0.066), Vector2(0.079, 0.058), Vector2(0.074, 0.036), Vector2(0.063, 0.014), Vector2(0.04, -0.001)]
const LOWER: Array[Vector2] = [Vector2(0.003, 0.002), Vector2(0.036, -0.002), Vector2(0.055, -0.014), Vector2(0.057, -0.034), Vector2(0.043, -0.049), Vector2(0.031, -0.066), Vector2(0.022, -0.05), Vector2(0.008, -0.028)]

var kinds: Array[int] = [] ## of its groups of spirits, by their place in KINDS
var _look := ShaderMaterial.new()
var _away := 1.0
var _dart := 0.0
var _hurry := 0.0
var _staff: Array[Vector3] = [] ## its ends in the resting figure, from the bone that holds it
var _hand: Skeleton3D
var _bone := -1


func _init(n: int, groups: Array = []) -> void:
	var spirits := 0
	for g: Dictionary in groups:
		spirits += int(g.get("count", 0))
		kinds.append(maxi(0, KINDS.find(g.get("kind", "lights"))))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = _shape(kinds)
	many.instance_count = n + spirits
	for i in n:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		var c := WINGS[i % WINGS.size()]
		many.set_instance_color(i, Color(c.r, c.g, c.b, [1.0, 0.72, 1.2, 0.85, 0.62][i % 5]))
		var high: float = [0.72, 0.92, 0.56, 1.02, 0.3, 0.8, 0.64][i % 7]
		var speed := randf_range(0.5, 0.8) * (-1.0 if i % 3 == 1 else 1.0)
		many.set_instance_custom_data(i, Color(TAU * i / n + randf_range(-0.25, 0.25), (0.46 if high < 0.5 else 0.36) + randf_range(-0.03, 0.07), high, speed))
	var at := n
	for k in groups.size():
		var g: Dictionary = groups[k]
		var colors: Array = g.get("colors", COLORS[kinds[k]])
		for i: int in g.get("count", 0):
			var c := Color(str(colors[i % colors.size()]))
			many.set_instance_transform(at, Transform3D.IDENTITY)
			many.set_instance_color(at, Color(c.r, c.g, c.b, [1.0, 0.7, 1.3, 0.85, 0.6, 1.1, 0.75][i % 7] * float(g.get("size", 1))))
			var way := randf_range(0.12, 0.24) * (-1.0 if i % 2 else 1.0)
			many.set_instance_custom_data(at, Color(TAU * i * 0.618, -randf_range(0.26, 0.5) - 10 * kinds[k], 0.28 + 0.78 * fposmod(i * 0.382, 1.0), way))
			at += 1
	multimesh = many
	_look.shader = preload("res://shaders/butterflies.gdshader")
	for g: Dictionary in groups:
		if g.has("tail"):
			_look.set_shader_parameter("tail", float(g["tail"]))
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2
	visible = false


static func _edge(wing: Array[Vector2], at: float) -> Vector2:
	var i := int(at)
	var n := wing.size()
	return wing[i % n].cubic_interpolate(wing[(i + 1) % n], wing[(i + n - 1) % n], wing[(i + 2) % n], at - i)


static func _shape(kinds: Array[int]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(p: Vector3, uv: Vector2, kind: float, along: float = 0) -> void:
		st.set_uv(uv)
		st.set_uv2(Vector2(kind, along))
		st.add_vertex(p)
	for q: Array in [[0.1, 2], [0.039, 3]] + ([[0.017, 6]] if 3 in kinds else []) + ([[0.055, 4]] if 1 in kinds else []): # the lights first, the wings over them; a spirit has room for its tail
		for k: Vector2 in ([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)] as Array[Vector2]):
			put.call(Vector3(k.x * 2 - 1, k.y * (3 if q[1] == 3 else 2) - 1, 0) * q[0], k, q[1], -1.0 if q[1] == 4 else 0.0) # below 0: the head of a soul
	for r: Array in [[1, 4, 14, 0.0], [2, 5, 14, 0.0], [4, 7, 14, 0.0]]: # ribbons: kind, part, pieces, where they begin
		if r[0] in kinds:
			for i: int in r[2]:
				for k: Vector2 in ([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)] as Array[Vector2]):
					var on := lerpf(r[3], 1, (i + k.y) / r[2])
					put.call(Vector3(k.x * 2 - 1, 0, 0), Vector2(k.x, on), r[1], on)
	for side: float in [1, -1]:
		for wing: Array[Vector2] in [LOWER, UPPER]:
			var mid := Vector2.ZERO
			for p in wing:
				mid += p / wing.size()
			var n := wing.size()
			for i in n * 2: # a round edge through the points
				var a := _edge(wing, i * 0.5)
				var b := _edge(wing, (i + 1) * 0.5)
				put.call(Vector3(mid.x * side, 0, mid.y), Vector2(0, (i + 0.5) / (n * 2)), 0)
				put.call(Vector3(a.x * side, 0, a.y), Vector2(1, float(i) / (n * 2)), 0)
				put.call(Vector3(b.x * side, 0, b.y), Vector2(1, float(i + 1) / (n * 2)), 0)
	for p: Vector3 in ([Vector3(-0.0035, 0.002, 0), Vector3(0.0035, 0.002, 0), Vector3(0, 0.002, 0.03), Vector3(-0.0035, 0.002, 0), Vector3(0, 0.002, -0.036), Vector3(0.0035, 0.002, 0)] as Array[Vector3]):
		put.call(p, Vector2.ZERO, 1)
	return st.commit()



## Sparks may run along a held thing: "staff" of a group names its two ends in the resting figure
func hold(groups: Array, root: Node, bone: String) -> void:
	for g: Dictionary in groups:
		var ends: Array = g.get("staff", [])
		for k: Skeleton3D in root.find_children("*", "Skeleton3D", true, false) if ends.size() == 2 else []:
			_bone = k.find_bone(bone)
			if _bone >= 0:
				_hand = k
				_staff.clear()
				for e: Array in ends:
					_staff.append(k.get_bone_global_rest(_bone).affine_inverse() * Vector3(e[0], e[1], e[2]))
				return


## They come from around, not all at once out of nothing
func begin(at: Vector3) -> void:
	position = at
	_away = 1
	_dart = 0
	visible = false


## One picture later: here he stands and looks that way; "sent" while a blow lets them loose, "gone" when he has fallen
func follow(dt: float, at: Vector3, face: float, sent: bool, gone: bool) -> void:
	position = position.lerp(at, 1 - exp(-5 * dt))
	_away = move_toward(_away, 1.0 if gone else 0.0, dt / 0.8)
	_dart = lerpf(_dart, 1.0 if sent and not gone else 0.0, 1 - exp(-(9.0 if sent else 3.5) * dt))
	_hurry = fmod(_hurry + dt * _dart * 2.5, 1000)
	visible = _away < 0.99
	_look.set_shader_parameter("hurry", _hurry)
	_look.set_shader_parameter("away", _away * _away)
	_look.set_shader_parameter("dart", _dart)
	_look.set_shader_parameter("ahead", Vector3(sin(face), 0, cos(face)))
	if _hand:
		var here := global_transform.affine_inverse() * _hand.global_transform * _hand.get_bone_global_pose(_bone)
		_look.set_shader_parameter("staff_low", here * _staff[0])
		_look.set_shader_parameter("staff_top", here * _staff[1])
