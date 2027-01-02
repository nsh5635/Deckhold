class_name OpeningView
extends Page
## The film of the sword master: once, when the first lesson is over, and again from the lobby. When it is over the
## lobby follows; only who has come from the lobby may leave it, with a second touch: one alone may be by mistake. In a browser
## the browser plays it (WebFilm), sharper, and the sound comes from here. The file stays out of the public repository; without it the lobby comes at once.

const FILM := "res://art/scene/opening.ogv" ## Theora, the only kind that Godot plays
const SOUND := "res://art/scene/opening.ogg" ## the same sound alone, for the browser's film
const PATIENCE := 25.0 ## seconds that the browser may take to fetch it, then the one in Theora is shown
const WORD := 3.0 ## seconds in which the second touch counts
const CALM := 1.2 ## seconds in which a touch does nothing: the finger comes from the button before
const STUCK := 6.0 ## seconds without a new picture after which it is given up: nobody is held by a film that does not run
const MOST_CUT := 1.35 ## on a screen so much slimmer or wider than the film its edges are cut; beyond that it stands between dark bars
var _player := VideoStreamPlayer.new()
var _skip := Style.label("한 번 더 누르면 건너뜁니다", 14, Style.CREAM)
var _sound := AudioStreamPlayer.new()
var _asked := -99.0 ## when the first touch came
var _web := false ## the browser plays it
var _runs := false
var _wait := Style.label("영상을 불러오는 중입니다", 14, Style.CREAM)
var again := false ## it was asked for in the lobby
var _t: float
var _still: float ## seconds since the film last moved on
var _at: float


func _init() -> void:
	super()
	_player.expand = true
	_player.bus = "Music"
	_player.mouse_filter = MOUSE_FILTER_IGNORE
	_player.finished.connect(_on)
	for l: Label in [_skip, _wait]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(Style.COAL, 0.7))
		l.add_theme_constant_override("outline_size", 5)
	clip_contents = true
	_sound.bus = "Music"
	_sound.playback_type = AudioServer.PLAYBACK_TYPE_STREAM # a browser's own player does not say where it is
	add_child(_sound)
	add_child(_player)
	add_child(_skip)
	add_child(_wait)


static func has_film() -> bool:
	return ResourceLoader.exists(FILM)


func open() -> void: # at once, not softly: it follows the dark of the start
	_t = 0
	_still = 0
	_at = -1
	_asked = -99
	_runs = false
	_skip.modulate.a = 0
	_wait.modulate.a = 0
	_web = ResourceLoader.exists(SOUND) and WebFilm.state() != "broken"
	if _web:
		WebFilm.fetch()
	else:
		_play()
	_place()


func _play() -> void:
	_web = false
	_runs = true
	_player.stream = load(FILM)
	_player.paused = false
	_player.play()


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_skip.modulate.a = (1 - smoothstep(WORD - 0.5, WORD, _t - _asked)) * 0.9 if again else 0.0
	_wait.modulate.a = 0
	_place()
	if _web and not _watch():
		return
	var at := WebFilm.at() if _web else _player.stream_position
	_still = _still + minf(dt, 0.25) if is_equal_approx(at, _at) else 0.0
	_at = at
	if _still > STUCK:
		_on()


## The browser's film: whether it runs
func _watch() -> bool:
	WebFilm.say(_skip.text, _skip.modulate.a)
	match WebFilm.state():
		"ready":
			if not _runs:
				_runs = true
				_t = 0
				WebFilm.show(MOST_CUT)
			elif _t > STUCK: # it will not begin
				WebFilm.hide()
				_play()
		"playing":
			var at := WebFilm.at() + AudioServer.get_output_latency()
			if not _sound.playing and at > 0.05:
				_sound.stream = load(SOUND)
				_sound.play(at)
			elif _sound.playing and at < _sound.stream.get_length() - 1:
				var late := _sound.get_playback_position() + AudioServer.get_time_since_last_mix() - at
				WebFilm.heard(late)
				if absf(late) > WebFilm.MOST_LATE:
					_sound.seek(at)
			return true
		"over":
			_on()
		"broken":
			_sound.stop()
			_play()
		_:
			_wait.modulate.a = smoothstep(0.4, 1.0, _t) * 0.9
			if _t > PATIENCE:
				_play()
	return false


func _place() -> void:
	var t := _player.get_video_texture()
	var film := t.get_size() if t and t.get_width() > 1 else Vector2(720, 1280)
	lay(_player, Rect2(room(film, size)))
	lay(_skip, Rect2(0, size.y - 64, size.x, 24))
	lay(_wait, Rect2(0, size.y * 0.5 - 12, size.x, 24))


## Where a film of this size stands on such a screen
static func room(film: Vector2, screen: Vector2) -> Rect2:
	var a := screen.x / film.x
	var b := screen.y / film.y
	var s := film * (maxf(a, b) if maxf(a, b) / minf(a, b) <= MOST_CUT else minf(a, b))
	return Rect2((screen - s) / 2, s)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and again and _t > CALM:
		if _t - _asked < WORD:
			_on()
		_asked = _t


func _on() -> void:
	if visible and (_web or _player.stream):
		_player.stop()
		_player.stream = null
		_sound.stop()
		go.emit("lobby")
		if _web:
			WebFilm.hide()
