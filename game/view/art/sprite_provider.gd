extends RefCounted
## Interface: where unit animation frames come from. UnitView only talks
## to this. Implementations: FileSpriteProvider (real art strips from
## game/art/units/<id>/), ProceduralSpriteProvider (code-drawn placeholder,
## also the fallback for missing art).
##
## clip(kind, team, facing, name, flip, spec) -> UnitClip (art/unit_clip.gd)
##   facing "ne" / "sw"; flip = mirrored copy (pixel-exact, pre-flipped).
##   spec = the sim attack def ({total_ticks, hit_ticks}) so a fallback can
##   put its contact frame on the sim's hit ticks; {} for non-attacks.
## portrait(kind, team) -> {"tex": Texture2D, "src": Rect2} for the hand.
## get_frames() (legacy, procedural only) returns {"walk": [4], "attack": [6]}.

const HIT_FRAME := 2
const WALK_FRAMES := 4
const ATTACK_FRAMES := 6
const TEAM_FACING := ["ne", "sw"] # bottom player looks up-right, top player down-left


func get_frames(_unit_kind: String, _team: int) -> Dictionary:
	push_error("SpriteProvider.get_frames not implemented")
	return {}


func clip(_kind: String, _team: int, _facing: String, _name: String, _flip: bool = false,
		_spec: Dictionary = {}):
	push_error("SpriteProvider.clip not implemented")
	return null


func portrait(_kind: String, _team: int) -> Dictionary:
	push_error("SpriteProvider.portrait not implemented")
	return {}


## Offset from the node origin (feet) to the frame's top-left corner (legacy).
func feet_offset() -> Vector2:
	return Vector2(-24, -45)
