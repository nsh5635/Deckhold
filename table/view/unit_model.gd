class_name UnitModel
extends RefCounted
## What a unit's folder says about its body: model, skins, moves and manners.

const LOOK := preload("res://shaders/unit.gdshader")

class Move:
	var length: float
	var hits: Array[float] = []
	var loop: bool

var card: String
var scene: PackedScene
var size: float
var color: Color
var weapon: String ## bone that holds the weapon
var tip: float ## from the hand to the end of the weapon
var way: Vector3 ## where the weapon points in the hand
var lunges: bool ## steps into a blow; archers do not
var pace: float ## how far one second of walking goes
var late: float ## seconds a blow lands after its tick
var thud: float ## when a falling body reaches the ground
var greet: String
var greet_speed: float
var step: String
var travel: String
var heavy: bool
var snout: float ## from the head bone to the mouth, in heights of its own
var lift: float ## how high it flies, in body heights of the table
var drinks: bool
var flare: String ## light that a blow lets loose: "crescent" or "soul"
var shot: String ## what flies from it, if not an arrow of its colour: "souls"
var butterflies: int ## how many live around it
var spirits: Array ## and groups of little lights, each with "count", "colors"
var moves: Dictionary[String, Move] = {}
var on_ground: Array[String] = [] ## moves that end on the ground
var _one: Array[String] = []
var _many: Array[String] = []
var _skins: Dictionary[String, ShaderMaterial] = {}


## null if the folder has no body (the models are not in the public repository)
static func open(id: String, d: Dictionary) -> UnitModel:
	var folder := "%s/%s/" % [UnitLibrary.FOLDER, id]
	if not ResourceLoader.exists(folder + "body.glb"):
		return null
	var m := UnitModel.new()
	m.card = id
	m.scene = load(folder + "body.glb")
	m.size = d.get("size", 1.0)
	m.color = Color(d.get("color", "ffd873"))
	m.weapon = d.get("weapon", "weapon")
	m.tip = d.get("tip", 0.0)
	var w: Array = d.get("way", [0, -1, 0])
	m.way = Vector3(w[0], w[1], w[2])
	m.pace = d.get("pace", 0.6)
	m.late = d.get("late", 0.0)
	m.thud = d.get("thud", 0.72)
	m.greet = d.get("greet", "")
	m.greet_speed = d.get("greet_speed", 1.12)
	m.step = d.get("step", "")
	m.travel = d.get("travel", "")
	m.heavy = d.get("heavy", false)
	m.lift = d.get("lift", 0.0)
	m.snout = d.get("snout", 0.1)
	m.drinks = d.get("drinks", false)
	m.flare = d.get("flare", "")
	m.shot = d.get("shot", "")
	m.butterflies = d.get("butterflies", 0)
	m.spirits = d.get("spirits", [])
	var blows: Dictionary = d.get("blows", {})
	m._one.assign(blows.get("one", ["atk1"]))
	m._many.assign(blows.get("many", m._one))
	m.on_ground.assign(blows.get("ground", []))
	m._read_moves(d["moves"])
	for part: String in ([""] + (d.get("parts", {}) as Dictionary).keys()):
		m._skins[part] = m._skin(folder + (part + "_" if part else ""), d, d.get("parts", {}).get(part, {}))
	return m


func _read_moves(all: Dictionary) -> void:
	var probe := scene.instantiate()
	var player: AnimationPlayer = probe.find_children("*", "AnimationPlayer", true, false)[0]
	for clip: String in all:
		var d: Dictionary = all[clip]
		if not player.has_animation(clip):
			push_error("%s: no move named %s in body.glb" % [card, clip])
			continue
		var move := Move.new()
		move.length = d["len"]
		move.loop = d.get("loop", false)
		move.hits.assign(d.get("hit", []))
		moves[clip] = move
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if move.loop else Animation.LOOP_NONE
	probe.free()


func _skin(start: String, d: Dictionary, part: Dictionary) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	var own := start.get_base_dir() + "/look.gdshader" # a unit may bring a skin of its own
	s.shader = load(own) if ResourceLoader.exists(own) else LOOK
	for kind: String in ["color", "orm", "normal"]:
		if ResourceLoader.exists(start + kind + ".webp"):
			s.set_shader_parameter(kind + "_map", load(start + kind + ".webp"))
	s.set_shader_parameter("mirror", d.get("mirror", 1.35))
	s.set_shader_parameter("tint", Color(d.get("tint", "ffffff")) if part.is_empty() else Color.WHITE)
	s.set_shader_parameter("cutout", part.get("cutout", 0.0))
	return s


## The skin of a mesh: that of the part its name begins with, else the common one
func skin_for(mesh_name: String) -> ShaderMaterial:
	for part in _skins:
		if part and mesh_name.begins_with(part):
			return _skins[part]
	return _skins[""]


func is_blow(clip: String) -> bool:
	return _one.has(clip) or _many.has(clip)


func blow_for(hits: int, n: int) -> String:
	var list := _many if hits > 1 else _one
	return list[n % list.size()]
