extends Node
## Tap-to-play: tap a card slot to select it (tap again to drop the
## selection), then tap a tile of your own half to deploy it on the next sim
## tick. The played card cycles through the DeckCycle. No rules here: the
## arena says which tiles are valid and the sim may still reject a command.
## Screen geometry is injected (screen_to_tile, slot_at) so input does not
## depend on the view.

signal selection_changed(slot: int)
signal card_played(slot: int, cmd: Dictionary)

var sim
var deck # DeckCycle
var team := 0
var selected := -1
var _screen_to_tile: Callable # Callable(Vector2) -> Vector2i, (-1,-1) outside
var _slot_at: Callable # Callable(Vector2) -> int, -1 when not on a card


func setup(p_sim, p_deck, screen_to_tile: Callable, slot_at: Callable, p_team: int = 0) -> void:
	sim = p_sim
	deck = p_deck
	_screen_to_tile = screen_to_tile
	_slot_at = slot_at
	team = p_team


func _unhandled_input(event: InputEvent) -> void:
	var pos = null
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	if pos != null and tap(pos):
		get_viewport().set_input_as_handled()


## Handles one tap. Returns true when it did something (select or play).
func tap(screen_pos: Vector2) -> bool:
	if sim.winner() != -1:
		return false
	var slot: int = _slot_at.call(screen_pos)
	if slot >= 0:
		selected = -1 if selected == slot else slot
		selection_changed.emit(selected)
		return true
	if selected < 0:
		return false
	var t: Vector2i = _screen_to_tile.call(screen_pos)
	if t.x < 0 or not sim.arena.is_deploy_tile(team, t.x, t.y):
		return false
	if not can_afford(deck.card_in(selected)):
		return false
	var slot_played := selected
	selected = -1
	_play(slot_played, t)
	return true


func _play(slot: int, t: Vector2i) -> void:
	var card: String = deck.card_in(slot)
	var cmd := {"tick": sim.tick, "team": team, "card_id": card, "tile_x": t.x, "tile_y": t.y}
	sim.queue_command(cmd)
	_take(slot, card)
	selection_changed.emit(selected)
	card_played.emit(slot, cmd)


## Takes the played card out of the hand (each hand rule does it its own way).
func _take(slot: int, _card: String) -> void:
	deck.play(slot)


func can_afford(card: String) -> bool:
	var def: Dictionary = sim.config["cards"].get(card, {})
	return sim.mana_of(team) >= def.get("cost", 0)
