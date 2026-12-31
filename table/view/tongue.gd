class_name Tongue
extends MeshInstance3D
## The long tongue of the toad: out, and back with whom it has caught.

const OUT := 0.1
const BACK := 0.26
var _to: Vector3
var _t := 9.0


func _init() -> void:
	var rope := CylinderMesh.new()
	rope.top_radius = 0.075
	rope.bottom_radius = 0.05
	rope.height = 1
	rope.radial_segments = 8
	rope.rings = 0
	mesh = rope
	var look := StandardMaterial3D.new()
	look.albedo_color = Color("e0607a")
	look.roughness = 0.25
	look.emission_enabled = true
	look.emission = Color("6a1c30")
	material_override = look
	visible = false


func lash(to: Vector3) -> void:
	_to = to
	_t = 0


func run(dt: float, from: Vector3) -> void:
	_t += dt
	var far := _t / OUT if _t < OUT else 1 - (_t - OUT) / BACK
	visible = far > 0.02 and _t < OUT + BACK
	if not visible:
		return
	var tip := from.lerp(_to, minf(1, far))
	var way := tip - from
	if way.length() < 0.02:
		visible = false
		return
	position = from + way / 2
	quaternion = Quaternion(Vector3.UP, way.normalized())
	scale = Vector3(1, way.length(), 1)
