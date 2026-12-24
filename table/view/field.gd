class_name Field
extends RefCounted
## From points of the rules to places on the table (in body heights), and how high the ground is there.

const FILE := "res://data/ground.json"
const W := 89
const H := 131
const S := Shapes.S
## Places as they are drawn, wider than the part people walk on: x, y, half width, half height
const NEAR: Array[Array] = [[95, 612, 52, 48], [110, 487, 102, 74], [330, 487, 102, 74], [220, 325, 102, 74], [110, 163, 102, 74], [330, 163, 102, 74], [345, 43, 52, 48]]
const KINDS: Array[String] = ["wheat", "forest", "canyon", "swamp", "ice"] ## as they lie in the model, places 1 to 5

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


## Any land may lie on any place: copy its ground there. `roads`: pairs of places joined by planks
func arrange(lands: Array[Land], roads: Array[Vector2i]) -> void:
	_now = PackedFloat32Array()
	_now.resize(_model.size())
	for n in 7:
		var here := NEAR[n]
		var from := here
		if n >= 1 and n <= 5:
			if not lands[n].kind:
				continue
			from = NEAR[KINDS.find(lands[n].kind) + 1]
		for j in range(maxi(0, ceili((here[1] - here[3]) / 5.0)), mini(H - 1, floori((here[1] + here[3]) / 5.0)) + 1):
			for i in range(maxi(0, ceili((here[0] - here[2]) / 5.0)), mini(W - 1, floori((here[0] + here[2]) / 5.0)) + 1):
				var p := clampi(i + roundi((from[0] - here[0]) / 5.0), 0, W - 1)
				var q := clampi(j + roundi((from[1] - here[1]) / 5.0), 0, H - 1)
				_now[j * W + i] = _model[q * W + p]
	for road in roads:
		var e := ends(road.x, road.y)
		for y in range(int(minf(e.y, e.z)), int(maxf(e.y, e.z)) + 1, 5):
			for d in range(-15, 16, 5):
				var i := roundi(y / 5.0) * W + roundi((e.x + d) / 5.0)
				_now[i] = maxf(_now[i], 66)


## Where a bridge between two places runs: x, and y at both ends
static func ends(a: int, b: int) -> Vector3:
	var p := NEAR[a]
	var q := NEAR[b]
	var dy := signf(q[1] - p[1])
	var x := maxf(maxf(p[0] - p[2], q[0] - q[2]) + 26, minf(minf(p[0] + p[2], q[0] + q[2]) - 26, (p[0] + q[0]) / 2.0))
	return Vector3(x, p[1] + dy * (p[3] - 6), q[1] - dy * (q[3] - 6))
