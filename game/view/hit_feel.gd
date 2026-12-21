extends RefCounted
## Per-sprite hit-feel state, counted in display frames (view only):
## hit-stop freeze, white flash, and a knock offset that recovers.

const STOP_FRAMES := 3
const FLASH_FRAMES := 2
const KNOCK_PX := 2
const KNOCK_RECOVER_FRAMES := 4

var stop_left := 0
var flash_left := 0
var knock_dir := Vector2.ZERO
var knock_left := -1 # -1 idle; counts down after the stop ends
var refresh_pending := false # draw the contact pose once before freezing


func hit_stop() -> void:
	stop_left = STOP_FRAMES
	refresh_pending = true


func got_hit(from_dir: Vector2) -> void:
	hit_stop()
	flash_left = FLASH_FRAMES
	knock_dir = from_dir.normalized() if from_dir != Vector2.ZERO else Vector2.DOWN
	knock_left = KNOCK_RECOVER_FRAMES


func frozen() -> bool:
	return stop_left > 0


## Call once per display frame, after drawing.
func advance() -> void:
	if flash_left > 0:
		flash_left -= 1
	if stop_left > 0:
		stop_left -= 1
	elif knock_left > 0:
		knock_left -= 1


func flashing() -> bool:
	return flash_left > 0


## Integer pixel knock offset: full while frozen, then 2,2,1,1 -> 0.
func knock_offset() -> Vector2:
	if knock_left <= 0:
		return Vector2.ZERO
	var amount := ceili(float(KNOCK_PX) * knock_left / KNOCK_RECOVER_FRAMES)
	return Vector2(roundf(knock_dir.x * amount), roundf(knock_dir.y * amount))
