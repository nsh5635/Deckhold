extends RefCounted
## Interface: where unit animation frames come from.
## UnitView only talks to this. Swap ProceduralSpriteProvider for a
## sheet-backed provider when real art exists; UnitView does not change.
##
## get_frames() returns {"walk": Array[Texture2D] (4), "attack": Array[Texture2D] (6)}.
## All frames share one canvas; the feet sit at `feet_offset()` inside it.
## attack[HIT_FRAME] is the contact frame, shown on the sim's hit tick.

const HIT_FRAME := 2
const WALK_FRAMES := 4
const ATTACK_FRAMES := 6


func get_frames(_unit_kind: String, _team: int) -> Dictionary:
	push_error("SpriteProvider.get_frames not implemented")
	return {}


## Offset from the node origin (feet) to the frame's top-left corner.
func feet_offset() -> Vector2:
	return Vector2(-24, -45)
