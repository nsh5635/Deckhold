extends "sprite_provider.gd"
## Real unit art: game/art/units/<kind>/unit.json + PNG strips
## (<clip>_<facing>_<team>.png, fx overlays <clip>_<facing>_fx.png).
## Team 0 = "blue", team 1 = "red". Frames are cut from the strips, cached,
## and mirrored copies are made with Image.flip_x (pixel-exact).
##
## Missing art, in order:
##  1. A facing is "usable" only if it has idle, walk and every attack clip
##     the sim may ask for (`required`); otherwise the whole unit/facing is
##     drawn by the procedural placeholder, so one unit never mixes styles.
##  2. In a usable facing a missing state clip takes an alias from the same
##     art (ALIASES, e.g. knockback -> hit -> idle).
##  3. Anything else falls back to the procedural placeholder.
## Every fallback is logged once. Call rescan() to pick up new files.

const UnitClip = preload("unit_clip.gd")
const Procedural = preload("procedural_sprite_provider.gd")
const ART_DIR := "res://game/art/units/"
const TEAMS := ["blue", "red"]
const ALIASES := {"walk": ["idle"], "hit": ["idle"], "knockback": ["hit", "idle"],
		"fall": ["knockback", "idle"], "getup": ["idle"], "death": ["knockback", "idle"]}

var fallback = Procedural.new()
var required: Dictionary = {} # kind -> [clip names a usable facing must have]
var logged: Dictionary = {} # message -> true (log once)
var _meta: Dictionary = {} # kind -> unit.json ({} when missing)
var _clips: Dictionary = {}


## `p_required`: kind -> clip names (walk + attack clips) for rule 1.
func _init(p_required: Dictionary = {}) -> void:
	required = p_required


func rescan() -> void:
	_meta.clear()
	_clips.clear()


func meta(kind: String) -> Dictionary:
	if not _meta.has(kind):
		var path := ART_DIR + kind + "/unit.json"
		var v = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_meta[kind] = v if typeof(v) == TYPE_DICTIONARY else {}
	return _meta[kind]


## True when `kind` has usable real art for this team/facing.
func has_art(kind: String, team: int, facing: String) -> bool:
	return missing(kind, team, facing).is_empty()


## Required clips (idle, walk, attacks) this team/facing lacks.
func missing(kind: String, team: int, facing: String) -> Array:
	var out: Array = []
	for name in ["idle"] + required.get(kind, []):
		if _entry(kind, name, facing).is_empty() or not _strip_exists(kind, name, facing, team):
			out.append(name)
	return out


func get_frames(kind: String, team: int) -> Dictionary:
	return fallback.get_frames(kind, team)


func clip(kind: String, team: int, facing: String, name: String, flip: bool = false,
		spec: Dictionary = {}):
	var key := "%s/%d/%s/%s/%s" % [kind, team, facing, name, flip]
	if _clips.has(key):
		return _clips[key]
	var c = null
	if has_art(kind, team, facing):
		for n in [name] + ALIASES.get(name, []):
			c = _load(kind, team, facing, n, flip)
			if c != null:
				if n != name:
					c.source = "alias:" + n
					_log("%s %s %s: no '%s' clip, showing '%s'" % [kind, TEAMS[team], facing, name, n])
				break
	if c == null:
		var lack := missing(kind, team, facing)
		_log("%s %s %s: %s, procedural placeholder" % [kind, TEAMS[team], facing,
				("facing lacks %s" % [lack]) if not lack.is_empty() else "no '%s' clip" % name])
		c = fallback.clip(kind, team, facing, name, flip, spec)
	_clips[key] = c
	return c


## Idle frame 0 cropped head-to-knees (32x40). Prefers the front ("sw")
## idle in the team's colours (a face reads better on a card than the
## "ne" back view), else the team's facing, else the placeholder.
func portrait(kind: String, team: int) -> Dictionary:
	var c = _load(kind, team, "sw", "idle", false)
	if c == null:
		c = clip(kind, team, TEAM_FACING[team], "idle")
	if c.source == "procedural":
		return fallback.portrait(kind, team)
	var feet: Vector2 = -c.offset
	return {"tex": c.frames[0], "src": Rect2(feet.x - 16, feet.y - 47, 32, 40)}


func _entry(kind: String, name: String, facing: String) -> Dictionary:
	var e = meta(kind).get("clips", {}).get(name, {}).get(facing)
	return e if typeof(e) == TYPE_DICTIONARY else {}


func _strip_exists(kind: String, name: String, facing: String, team: int) -> bool:
	var f = _entry(kind, name, facing).get("file", {})
	return typeof(f) == TYPE_DICTIONARY and FileAccess.file_exists(ART_DIR + kind + "/" + str(f.get(TEAMS[team], "")))


func _load(kind: String, team: int, facing: String, name: String, flip: bool):
	var e := _entry(kind, name, facing)
	if e.is_empty() or not _strip_exists(kind, name, facing, team):
		return null
	var size: Array = meta(kind).get("frame_size", [96, 96])
	var w := int(size[0])
	var hgt := int(size[1])
	var frames := _cut(ART_DIR + kind + "/" + str(e["file"][TEAMS[team]]), int(e["frames"]), w, hgt, flip)
	if frames.is_empty():
		return null
	var durs: Array[int] = []
	for d in e["durations_ticks"]:
		durs.append(int(d))
	var hits: Array[int] = []
	for f in e.get("hit_frames", []):
		hits.append(int(f))
	var ax := int(e["feet_anchor"][0])
	var anchor := Vector2i(w - 1 - ax if flip else ax, int(e["feet_anchor"][1]))
	var c = UnitClip.make(name, frames, durs, bool(e.get("loop", false)), anchor, hits)
	c.source = "art"
	if e.get("fx") != null and FileAccess.file_exists(ART_DIR + kind + "/" + str(e["fx"])):
		c.fx = _cut(ART_DIR + kind + "/" + str(e["fx"]), int(e["frames"]), w, hgt, flip)
	return c


## Strip PNG -> `n` frame textures (read as raw PNG bytes, no import needed).
static func _cut(path: String, n: int, w: int, hgt: int, flip: bool) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return out
	img.convert(Image.FORMAT_RGBA8)
	for i in n:
		if (i + 1) * w > img.get_width():
			break
		var fr := img.get_region(Rect2i(i * w, 0, w, hgt))
		if flip:
			fr.flip_x()
		out.append(ImageTexture.create_from_image(fr))
	return out


func _log(msg: String) -> void:
	if not logged.has(msg):
		logged[msg] = true
		print("[art] " + msg)
