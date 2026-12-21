extends "sprite_provider.gd"
## Placeholder unit frames painted from code at startup (48x48, cached).
## Unknown kinds fall back to the swordsman silhouette. Also serves as the
## fallback clip source when real art is missing (FileSpriteProvider).

const Painter = preload("pixel_painter.gd")
const ViewColors = preload("../view_colors.gd")
const SwordsmanPainter = preload("swordsman_painter.gd")
const GoblinPainter = preload("goblin_painter.gd")
const UnitClip = preload("unit_clip.gd")

const SIZE := 48
const ANCHOR := Vector2i(24, 45)
const PORTRAIT_SRC := Rect2(8, 8, 32, 40)
const WALK_TICKS := 3 # per placeholder walk frame
# Walk: body bob and which leg is lifted (0 none, 1 left, 2 right).
const WALK_POSES := [{"dy": 0, "lift": 0}, {"dy": -1, "lift": 1},
		{"dy": 0, "lift": 0}, {"dy": -1, "lift": 2}]

var _cache: Dictionary = {}
var _clips: Dictionary = {}


func get_frames(unit_kind: String, team: int) -> Dictionary:
	var key := "%s/%d" % [unit_kind, team]
	if not _cache.has(key):
		_cache[key] = _build(unit_kind, team)
	return _cache[key]


func portrait(kind: String, team: int) -> Dictionary:
	return {"tex": get_frames(kind, team)["walk"][0], "src": PORTRAIT_SRC}


## Placeholder clip: walk cycles 4 poses; attacks show the contact frame on
## every hit tick of `spec`; everything else is the standing pose.
func clip(kind: String, team: int, facing: String, name: String, flip: bool = false,
		spec: Dictionary = {}):
	flip = flip != (facing == "sw") # painted facing right; "sw" looks left
	var key := "%s/%d/%s/%s/%s" % [kind, team, name, flip, spec.get("hit_ticks", [])]
	if _clips.has(key):
		return _clips[key]
	var f: Dictionary = get_frames(kind, team)
	var c
	if spec.has("hit_ticks"):
		c = UnitClip.from_table(name, _flipped(f["attack"], flip), attack_table(spec), false,
				_anchor(flip), [HIT_FRAME])
	elif name == "walk":
		var d: Array[int] = [WALK_TICKS, WALK_TICKS, WALK_TICKS, WALK_TICKS]
		c = UnitClip.make(name, _flipped(f["walk"], flip), d, true, _anchor(flip))
	else:
		var one: Array[Texture2D] = [f["walk"][0]]
		var d1: Array[int] = [1]
		c = UnitClip.make(name, _flipped(one, flip), d1, true, _anchor(flip))
	c.source = "procedural"
	_clips[key] = c
	return c


## Tick -> frame for a placeholder attack: windup frames 0-1 before the
## first hit, contact frame on every hit tick, follow-through 3-5 after.
static func attack_table(spec: Dictionary) -> Array[int]:
	var hits: Array = spec["hit_ticks"]
	var total: int = maxi(spec.get("total_ticks", 1), 1)
	var table: Array[int] = []
	var first: int = maxi(1, hits[0]) if not hits.is_empty() else total
	var last_hit := -1
	for t in total:
		if t in hits:
			table.append(HIT_FRAME)
			last_hit = t
		elif last_hit < 0:
			table.append(mini(1, t * 2 / first))
		else:
			table.append(mini(ATTACK_FRAMES - 1, 3 + (t - last_hit - 1) / 2))
	return table


func _anchor(flip: bool) -> Vector2i:
	return Vector2i(SIZE - 1 - ANCHOR.x, ANCHOR.y) if flip else ANCHOR


static func _flipped(src: Array, flip: bool) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for t in src:
		if not flip:
			out.append(t)
			continue
		var img: Image = t.get_image()
		img.flip_x()
		out.append(ImageTexture.create_from_image(img))
	return out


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
