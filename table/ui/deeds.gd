class_name Deeds
extends RefCounted
## What a player can achieve, and the medals for it. Only what was really gathered counts, not the cards that the trial
## version lends. Which there are: data/deeds.json

const FILE := "res://data/deeds.json"
const METAL: Array[Color] = [Color("c98350"), Color("c9d2dc"), Color("ffd257")]

static var list: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(FILE)) as Dictionary)["list"]


## How far it has come
static func value(me: Profile, what: String) -> int:
	match what:
		"kinds":
			return me.cards.size()
		"dragons":
			return me.cards.keys().filter(func(id: String) -> bool: return id.begins_with("dragon_")).size()
		"grown":
			return me.levels.size()
		"castles":
			return me.castles.size()
	return me.get(what)


static func done(me: Profile, key: String) -> bool:
	return value(me, list[key]["count"]) >= int(list[key]["need"])


static func taken(me: Profile, key: String) -> bool:
	return key in me.deeds


## The medal waits to be taken
static func ready(me: Profile, key: String) -> bool:
	return done(me, key) and not taken(me, key)


static func any_ready(me: Profile) -> bool:
	return list.keys().any(func(key: String) -> bool: return ready(me, key))


static func take(me: Profile, key: String) -> bool:
	if not ready(me, key):
		return false
	me.deeds.append(key)
	me.receive({"gems": list[key]["gems"]})
	return true


static func metal_light(grade: int, won: bool) -> Color:
	return METAL[grade - 1].lightened(0.55) if won else Color("5d636b")


## grade: 1 bronze, 2 silver, 3 gold; sign: the picture in its middle
static func paint(on: CanvasItem, c: Vector2, high: float, grade: int, sign: String, won: bool) -> void:
	var t := Goth.maybe("medal_%d" % grade)
	if t:
		on.draw_texture_rect(t, Rect2(c - Vector2.ONE * high / 2, Vector2.ONE * high), false, Color.WHITE if won else Color(0.36, 0.38, 0.42))
		var mid := c + Vector2(0, high * 0.18) # where the disc is bare
		for q: Array in [[Vector2.ONE * high * 0.012, metal_light(grade, won)], [Vector2.ZERO, METAL[grade - 1].darkened(0.72) if won else Color("0b0d10")]]:
			Style.icon(on, sign, mid + q[0], high * 0.33, q[1])
		return
	var metal := METAL[grade - 1] if won else Color("3a3f45")
	var r := high * 0.34
	var low := c + Vector2(0, high * 0.12)
	for side: float in [-1, 1]:
		on.draw_colored_polygon(PackedVector2Array([low + Vector2(side * r * 0.15, 0), low + Vector2(side * r * 0.95, 0), low + Vector2(side * r * 1.0, -r * 1.75), low + Vector2(side * r * 0.3, -r * 1.75)]),
			(Color("8e2a24") if side < 0 else Color("6f1f1b")) if won else Color("2a2d31"))
	for q: Array in [[1.0, metal.darkened(0.55)], [0.92, metal], [0.72, metal.darkened(0.35)], [0.66, metal.darkened(0.12)]]:
		on.draw_circle(low, r * q[0], q[1], true, -1, true)
	Goth._star(on, low, r * 0.48, metal.lightened(0.35) if won else Color("555b62"))


## A badge of the arena, "1" to "5"
static func badge(on: CanvasItem, c: Vector2, high: float, which: String, won: bool = true) -> void:
	var s := Arena.stage_of(which)
	paint(on, c, high, int(s["medal"]), s["sign"], won)
