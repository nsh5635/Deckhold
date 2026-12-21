extends Node2D
## DEBUG: draws every living unit's sim collision circle as a 1-px pixel
## ring (palette colour, no antialiasing), so screenshots can show that
## units do not overlap. Reads the sim only. Off unless added to the tree.

const Layout = preload("../layout.gd")
const C = preload("../view_colors.gd")

var sim


func setup(p_sim) -> void:
	sim = p_sim
	z_index = 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	for u in sim.units():
		var c: Vector2 = Layout.snap(Layout.fx_to_screen(u.pos))
		var r: float = u.radius * Layout.TILE_PX / float(Layout.TILE_FX)
		_ring(c, r, C.TEAM_LIGHT if u.team == 0 else C.WHITE)


## Midpoint-style ring: one pixel per step around the circle.
func _ring(c: Vector2, r: float, col: Color) -> void:
	var steps := maxi(16, int(r * 7.0))
	var last := Vector2(-9999, -9999)
	for i in steps:
		var a := TAU * i / steps
		var p := (c + Vector2(cos(a), sin(a)) * r).floor()
		if p != last:
			draw_rect(Rect2(p, Vector2.ONE), col)
			last = p
