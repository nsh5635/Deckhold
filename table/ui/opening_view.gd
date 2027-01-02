class_name OpeningView
extends Page
## The film of the sword master: once, when the first lesson is over, and again from the lobby. When it is over, or the
## screen is touched, the lobby follows. The file stays out of the public repository; without it the lobby comes at once.

const FILM := "res://art/scene/opening.ogv" ## Theora, the only kind that Godot plays
const CALM := 1.2 ## seconds in which a touch does nothing: the finger comes from the button before
const MOST_CUT := 1.35 ## on a screen so much slimmer or wider than the film its edges are cut; beyond that it stands between dark bars
var _player := VideoStreamPlayer.new()
var _skip := Style.label("화면을 누르면 건너뜁니다", 14, Style.CREAM)
var _t: float


func _init() -> void:
	super()
	_player.expand = true
	_player.bus = "Music"
	_player.mouse_filter = MOUSE_FILTER_IGNORE
	_player.finished.connect(_on)
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip.add_theme_color_override("font_outline_color", Color(Style.COAL, 0.7))
	_skip.add_theme_constant_override("outline_size", 5)
	clip_contents = true
	add_child(_player)
	add_child(_skip)


static func has_film() -> bool:
	return ResourceLoader.exists(FILM)


func open() -> void: # at once, not softly: it follows the dark of the start
	_t = 0
	_skip.modulate.a = 0
	_player.stream = load(FILM)
	_player.play()
	_place()


func _process(dt: float) -> void:
	if visible:
		_t += dt
		_skip.modulate.a = smoothstep(CALM, CALM + 0.6, _t) * (1 - smoothstep(6.0, 7.0, _t)) * 0.85
		_place()


func _place() -> void:
	var t := _player.get_video_texture()
	var film := t.get_size() if t and t.get_width() > 1 else Vector2(720, 1280)
	lay(_player, Rect2(room(film, size)))
	lay(_skip, Rect2(0, size.y - 64, size.x, 24))


## Where a film of this size stands on such a screen
static func room(film: Vector2, screen: Vector2) -> Rect2:
	var a := screen.x / film.x
	var b := screen.y / film.y
	var s := film * (maxf(a, b) if maxf(a, b) / minf(a, b) <= MOST_CUT else minf(a, b))
	return Rect2((screen - s) / 2, s)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > CALM:
		_on()


func _on() -> void:
	if visible and _player.stream:
		_player.stop()
		_player.stream = null
		go.emit("lobby")
