extends RefCounted
## View-only screen shake: a fixed integer offset pattern, decaying.

const PATTERN := [Vector2(1, 0), Vector2(-1, 1), Vector2(0, -1), Vector2(1, 1),
		Vector2(-1, 0), Vector2(0, 1), Vector2(1, -1), Vector2(-1, -1)]

var _amp := 0
var _left := 0
var _total := 1


func start(amplitude_px: int, frames: int) -> void:
	if amplitude_px * frames < _amp * _left:
		return # a stronger shake is already running
	_amp = amplitude_px
	_left = frames
	_total = maxi(1, frames)


func next_offset() -> Vector2:
	if _left <= 0:
		return Vector2.ZERO
	_left -= 1
	var amp := maxi(1, ceili(float(_amp) * _left / _total))
	return PATTERN[_left % PATTERN.size()] * amp
