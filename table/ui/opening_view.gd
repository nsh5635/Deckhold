class_name OpeningView
extends Page
## The film before the game, if there is one. When it is over, or the screen is touched, the game goes on by itself.

const FILM := "res://art/scene/opening.ogv" ## Theora, the only kind that Godot plays
var _player := VideoStreamPlayer.new()


func _init() -> void:
	super()
	_player.expand = true
	_player.bus = "Music"
	_player.mouse_filter = MOUSE_FILTER_IGNORE
	_player.finished.connect(_on)
	clip_contents = true
	add_child(_player)


static func has_film() -> bool:
	return ResourceLoader.exists(FILM)


func open() -> void: # at once, not softly: it follows the dark of the start
	_player.stream = load(FILM)
	_player.play()
	_place()


## The film fills every screen; what is too much is cut at the sides
func _place() -> void:
	var t := _player.get_video_texture()
	var s := t.get_size() if t and t.get_width() > 1 else Vector2(1080, 1920)
	s *= maxf(size.x / s.x, size.y / s.y)
	lay(_player, Rect2((size - s) / 2, s))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_on()


func _on() -> void:
	if visible and _player.stream:
		_player.stop()
		_player.stream = null
		go.emit("lobby")
