extends Node
## Turns a tap/click on the bottom half of the arena into a spawn command
## for the next sim tick. No rules here: the sim validates and may reject.
## Screen -> tile mapping is injected so input does not depend on the view.

signal command_queued(cmd: Dictionary)

var sim
var team := 0
var card_id := "swordsman"
var _screen_to_tile: Callable # Callable(Vector2) -> Vector2i, (-1,-1) outside


func setup(p_sim, screen_to_tile: Callable, p_team: int = 0, p_card_id: String = "swordsman") -> void:
	sim = p_sim
	_screen_to_tile = screen_to_tile
	team = p_team
	card_id = p_card_id


func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pressed = true
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
		pos = event.position
	if pressed and tap(pos):
		get_viewport().set_input_as_handled()


## Returns true when a command was queued.
func tap(screen_pos: Vector2) -> bool:
	var t: Vector2i = _screen_to_tile.call(screen_pos)
	if t.x < 0 or not sim.arena.is_deploy_tile(team, t.x, t.y):
		return false
	var cmd := {"tick": sim.tick, "team": team, "card_id": card_id,
			"tile_x": t.x, "tile_y": t.y}
	sim.queue_command(cmd)
	command_queued.emit(cmd)
	return true
