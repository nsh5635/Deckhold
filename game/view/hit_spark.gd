extends Sprite2D
## One-shot hard-edged effect (impact spark, dust puff) centred on `at`.
## Each frame holds for HOLD display frames.

const HOLD := 2

var _frames: Array[Texture2D] = []
var _age := 0


func setup(frames: Array[Texture2D], at: Vector2) -> void:
	_frames = frames
	centered = false
	var half := Vector2i(frames[0].get_width() / 2, frames[0].get_height() / 2)
	position = at - Vector2(half)
	texture = _frames[0]


func is_done() -> bool:
	return _age >= _frames.size() * HOLD


## Advance one display frame; returns false once finished.
func tick_frame() -> bool:
	_age += 1
	if is_done():
		return false
	texture = _frames[_age / HOLD]
	return true
