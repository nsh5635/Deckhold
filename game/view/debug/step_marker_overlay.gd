extends Node2D
## DEBUG: ground markers for the walk check. Every time a walking unit
## takes a step (the sim moved it on a step tick), a 3x3 pixel cross is
## left on the ground at its feet anchor; the last MAX_MARKS per unit stay.
## The sprite's feet must sit still between two marks. Reads the sim only.

const Layout = preload("../layout.gd")
const C = preload("../view_colors.gd")
const PixelFont = preload("../hud/pixel_font.gd")
const MAX_MARKS := 10

var sim
var caption := ""
var _marks: Dictionary = {} # unit id -> Array[Vector2]


func setup(p_sim) -> void:
	sim = p_sim
	z_index = 0 # drawn after the actors (overlay order), so marks show at the feet
	sim.tick_finished.connect(_on_tick)


func _on_tick(_tick: int, _events: Array) -> void:
	for u in sim.units():
		var n: int = u.def.get("walk_step", 1)
		if u.walk_elapsed > 0 and (u.walk_elapsed - 1) % n == 0:
			var list: Array = _marks.get(u.id, [])
			list.append(Layout.snap(Layout.fx_to_screen(u.pos)))
			_marks[u.id] = list.slice(-MAX_MARKS)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for id in _marks:
		for p in _marks[id]:
			draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), C.TEAM_LIGHT)
			draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), C.TEAM_LIGHT)
	if caption != "":
		draw_string(PixelFont.get_font(), Vector2(Layout.ARENA_X + 4, Layout.hand_y() - 8), caption,
				HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.SIZE, C.HUD_TEXT)
