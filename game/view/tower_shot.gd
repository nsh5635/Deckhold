extends Node2D
## Instant tower shot (placeholder until projectiles exist): a hard-edged
## pixel bolt from the tower's muzzle to the target that cools down through
## fx16 colours over a few display frames. No translucency.

const C = preload("view_colors.gd")

const STAGES := [[0, 2], [0, 2], [1, 1], [1, 1], [2, 1]] # [colour index, thickness]

var _a := Vector2i.ZERO
var _b := Vector2i.ZERO
var _age := 0


func setup(from: Vector2, to: Vector2) -> void:
	_a = Vector2i(from.round())
	_b = Vector2i(to.round())
	z_index = 9
	queue_redraw()


## Advance one display frame; returns false once finished.
func tick_frame() -> bool:
	_age += 1
	if _age >= STAGES.size():
		return false
	queue_redraw()
	return true


func _draw() -> void:
	if _age >= STAGES.size():
		return
	var stage: Array = STAGES[_age]
	var col: Color = C.SPARK[stage[0]]
	var thick: int = stage[1]
	var steps := maxi(absi(_b.x - _a.x), absi(_b.y - _a.y))
	for i in steps + 1:
		# Every other pixel while cooling (dotted trail), solid when fresh.
		if stage[0] == 2 and i % 2 == 1:
			continue
		var p := Vector2i(_a.x + (_b.x - _a.x) * i / maxi(1, steps), _a.y + (_b.y - _a.y) * i / maxi(1, steps))
		draw_rect(Rect2(p.x, p.y, thick, thick), col)
	if _age < 2: # muzzle flash
		draw_rect(Rect2(_a.x - 2, _a.y - 2, 5, 5), C.SPARK[1])
		draw_rect(Rect2(_a.x - 1, _a.y - 1, 3, 3), C.SPARK[0])
