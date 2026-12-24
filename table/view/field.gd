class_name Field
extends RefCounted
## From points of the rules to places on the table (in body heights), and how high the ground is there.

const FILE := "res://data/ground.json"
const W := 89
const H := 131
const S := Shapes.S
## Places as they are drawn, wider than the part people walk on: x, y, half width, half height
const NEAR: Array[Array] = [[95, 612, 52, 48], [110, 487, 102, 74], [330, 487, 102, 74], [220, 325, 102, 74], [110, 163, 102, 74], [330, 163, 102, 74], [345, 43, 52, 48]]
const KINDS: Array[String] = ["wheat", "forest", "canyon", "swamp", "ice"] ## as they lie in the model, places 1 to 5; the newer lands are flat
const FLAT := 34.0 ## thousandths

var _model: PackedFloat32Array
var _now: PackedFloat32Array


func _init() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	_model = PackedFloat32Array(rows)
	_now = _model


func at(x: float, y: float) -> Vector3:
	return Vector3((x - 220) / 100 / S, 0, (y - 325) / 100 / S)


## The same, standing on the ground
func on(x: float, y: float) -> Vector3:
	var p := at(x, y)
	p.y = height(p.x, p.z)
	return p


func height(x: float, z: float) -> float:
	var u := clampf((x * S * 100 + 220) / 5, 0, W - 1.01)
	var v := clampf((z * S * 100 + 325) / 5, 0, H - 1.01)
	var i := int(u)
	var j := int(v)
	var q := j * W + i
	var above := lerpf(_now[q], _now[q + 1], u - i)
	var below := lerpf(_now[q + W], _now[q + W + 1], u - i)
	return lerpf(above, below, v - j) / 1000 / S


## Any land may lie on any place: copy its ground there. `roads`: what joins them
func arrange(lands: Array[Land], roads: Array[Vector3]) -> void:
	_now = PackedFloat32Array()
	_now.resize(_model.size())
	for n in 7:
		var here := NEAR[n]
		var from := here
		if n >= 1 and n <= 5:
			if not lands[n].kind:
				continue
			from = NEAR[KINDS.find(lands[n].kind) + 1] # a newer land: its ground follows below
		for j in range(maxi(0, ceili((here[1] - here[3]) / 5.0)), mini(H - 1, floori((here[1] + here[3]) / 5.0)) + 1):
			for i in range(maxi(0, ceili((here[0] - here[2]) / 5.0)), mini(W - 1, floori((here[0] + here[2]) / 5.0)) + 1):
				var p := clampi(i + roundi((from[0] - here[0]) / 5.0), 0, W - 1)
				var q := clampi(j + roundi((from[1] - here[1]) / 5.0), 0, H - 1)
				_now[j * W + i] = _model[q * W + p] if n < 1 or n > 5 or KINDS.has(lands[n].kind) else FLAT
	for road in roads: # x, y = the two places, z = where the long way round runs
		var a := int(road.x)
		var b := int(road.y)
		var e := ends(a, b)
		var line: Array[Vector2] = [Vector2(e.x, e.y), Vector2(e.x, e.z)]
		var high := 74
		if road.z > 0:
			line = [Vector2(road.z, NEAR[a][1]), Vector2(road.z, NEAR[b][1])]
			high = 42
		elif absf(NEAR[a][0] - NEAR[b][0]) > 180 and (a == 0 or b == 6):
			line = lane(a, b)
			high = 42
		var n := ceili(line[0].distance_to(line[1]) / 4)
		for k in n + 1:
			var p := line[0].lerp(line[1], k / float(n))
			for dy in range(-5, 6, 5):
				for dx in range(-15, 16, 5):
					var i := clampi(roundi((p.y + dy) / 5.0), 0, H - 1) * W + clampi(roundi((p.x + dx) / 5.0), 0, W - 1)
					_now[i] = maxf(_now[i], high)


## The lane from a castle to the land that does not lie before it: both ends
static func lane(a: int, b: int) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(142, 594), Vector2(246, 556)]
	if b == 6:
		out = [Vector2(194, 94), Vector2(298, 56)]
	return out if a < b else [out[1], out[0]] as Array[Vector2]


## Where a bridge between two places runs: x, and y at both ends
static func ends(a: int, b: int) -> Vector3:
	var p := NEAR[a]
	var q := NEAR[b]
	var dy := signf(q[1] - p[1])
	var x := maxf(maxf(p[0] - p[2], q[0] - q[2]) + 26, minf(minf(p[0] + p[2], q[0] + q[2]) - 26, (p[0] + q[0]) / 2.0))
	return Vector3(x, p[1] + dy * (p[3] - 6), q[1] - dy * (q[3] - 6))
