extends "sprite_provider.gd"
## Placeholder unit frames painted from code at startup (48x48, cached).
## Unknown kinds fall back to the swordsman silhouette.

const Painter = preload("pixel_painter.gd")
const ViewColors = preload("../view_colors.gd")
const SwordsmanPainter = preload("swordsman_painter.gd")
const GoblinPainter = preload("goblin_painter.gd")

const SIZE := 48
# Walk: body bob and which leg is lifted (0 none, 1 left, 2 right).
const WALK_POSES := [{"dy": 0, "lift": 0}, {"dy": -1, "lift": 1},
		{"dy": 0, "lift": 0}, {"dy": -1, "lift": 2}]

var _cache: Dictionary = {}


func get_frames(unit_kind: String, team: int) -> Dictionary:
	var key := "%s/%d" % [unit_kind, team]
	if not _cache.has(key):
		_cache[key] = _build(unit_kind, team)
	return _cache[key]


func _build(unit_kind: String, team: int) -> Dictionary:
	var painter = GoblinPainter if unit_kind.begins_with("goblin") else SwordsmanPainter
	var main: Color = ViewColors.TEAM[team]
	var dark: Color = ViewColors.TEAM_DARK[team]
	var walk: Array[Texture2D] = []
	for pose in WALK_POSES:
		walk.append(_frame(painter, main, dark, pose["dy"], pose["lift"], -1))
	var attack: Array[Texture2D] = []
	for i in ATTACK_FRAMES:
		var dy := -1 if i == 1 else 0
		attack.append(_frame(painter, main, dark, dy, 0, i))
	return {"walk": walk, "attack": attack}


func _frame(painter, main: Color, dark: Color, dy: int, lift: int, weapon: int) -> Texture2D:
	var img := Painter.canvas(SIZE, SIZE)
	painter.paint(img, main, dark, dy, lift, weapon)
	Painter.outline(img)
	return Painter.tex(img)
