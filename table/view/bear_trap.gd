class_name BearTrap
extends Node3D
## A bear trap on the ground: it lies open until somebody steps on it, then the jaws close.

const WIDE := 0.3
static var _jaw: ArrayMesh
static var _plate: ArrayMesh
var _iron := StandardMaterial3D.new()
var _jaws: Array[MeshInstance3D] = []
var _age: float
var _shut := -1.0 ## seconds since it closed


func _init(team: int) -> void:
	if not _jaw:
		_forge()
	_iron.albedo_color = Color("8d8578")
	_iron.metallic = 0.6
	_iron.roughness = 0.4
	_iron.emission_enabled = true
	_iron.emission = Color("2a2118")
	for side in 2:
		var j := Shapes.node(_jaw, _iron, self)
		j.rotation.y = side * PI
		_jaws.append(j)
	var mid := StandardMaterial3D.new()
	mid.albedo_color = Shapes.TEAM[team].darkened(0.1)
	mid.roughness = 0.6
	Shapes.node(_plate, mid, self)


## Half a ring with teeth, hinged along the x axis
static func _forge() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar := BoxMesh.new()
	bar.size = Vector3(WIDE * 0.42, 0.045, 0.04)
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0
	tooth.bottom_radius = 0.028
	tooth.height = 0.12
	tooth.radial_segments = 4
	tooth.rings = 0
	for i in 8:
		var a := PI * (i + 0.5) / 8
		var at := Vector3(cos(a), 0, sin(a)) * WIDE
		st.append_from(bar, 0, Transform3D(Basis(Vector3.UP, PI / 2 - a), at))
		st.append_from(tooth, 0, Transform3D(Basis.IDENTITY, at * 0.97 + Vector3(0, 0.07, 0)))
	_jaw = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.1
	disc.bottom_radius = 0.12
	disc.height = 0.04
	disc.radial_segments = 14
	st.append_from(disc, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(WIDE * 2.5, 0.025, 0.06)
	st.append_from(arm, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0)))
	_plate = st.commit()


func lies() -> bool:
	return _shut < 0


func snap() -> void:
	_shut = 0


## false when it is gone
func run(dt: float) -> bool:
	_age += dt
	var up := Fighter.ease_(clampf(_age / 0.25, 0, 1))
	var open := deg_to_rad(8)
	if _shut >= 0:
		_shut += dt
		open = lerpf(open, deg_to_rad(74), clampf(_shut / 0.07, 0, 1)) + sin(_shut * 60) * 0.12 * exp(-_shut * 9)
		up *= 1 - Fighter.ease_(clampf((_shut - 1.8) / 0.3, 0, 1))
	for j in _jaws:
		j.basis = Basis(Vector3.UP, j.get_index() * PI) * Basis(Vector3.RIGHT, -open)
	scale = Vector3.ONE * maxf(0.01, up)
	return _shut < 2.1
