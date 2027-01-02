extends Node3D
## Puts the game together: light, table, camera, and the words on the screen.

const LONGEST := 0.2 ## seconds that one picture may stand for: down to five pictures a second the match keeps the time of the clock
enum {POOR, FAIR, FINE} ## POOR: no fine grain and no shine of the candles; FAIR: no soft corners, no blur; FINE: all of it
var fight: FightView
var hud: Hud
var net: SignIn
var _sharp := 1.0
var _env: Environment
var _care := FINE ## how much trouble is taken with the picture
var _slow: float
var _count: int
var _hidden: bool
var _warm := 3.0 ## the table is drawn so long behind the first page, so that the first match does not stutter


func _ready() -> void:
	FrameCount.steps = 5 # of _spare
	process_mode = PROCESS_MODE_ALWAYS
	Words.begin()
	add_child(Sound.new()) # before the buttons, which it listens to
	Engine.max_fps = 60 # a phone with a faster screen would only grow warm
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	var rules := Rules.open(UnitLibrary.read_blows())
	var faces := CardFaces.new(rules)
	add_child(faces)
	_note("rules")
	await faces.bake()
	_note("cards")
	_light()
	var rig := CameraRig.new()
	fight = FightView.new(rules, faces, rig)
	fight.process_mode = PROCESS_MODE_PAUSABLE
	_note("table")
	add_child(rig)
	add_child(Focus.new(rig))
	add_child(fight)
	rig.make_current()
	_add_hud()
	hud.begin_day()
	_note("pages")
	$Wait.queue_free()


func _add_hud() -> void:
	hud = Hud.new(fight)
	hud.spoken.connect(speak, CONNECT_DEFERRED)
	hud.emptied.connect(empty, CONNECT_DEFERRED)
	add_child(hud)
	if not net:
		net = SignIn.new()
		if Trial.on: # nothing of the trial version mixes with real records
			net.cloud.room = "saves_test"
		net.calm = func() -> bool: return hud.idle()
		net.renewed.connect(renew, CONNECT_DEFERRED)
		add_child(net)
	net.follow(hud.me)


## The whole game in another language: every page is made anew, and the list of languages is opened again
func speak(tongue: String) -> void:
	Words.use(tongue)
	var home: String = hud.language_home()
	_make_anew()
	hud._go("tongue")
	hud.language_home(home)


## The record came from another phone: every page reads it anew
func renew() -> void:
	_make_anew()
	hud.menu()
	hud.enter()


## As on the first day. A record in the net stays there: this phone only no longer follows it
func empty() -> void:
	if net.cloud.who:
		net.leave()
	Keeper.drop(Profile.FILE)
	Keeper.drop(Choice.FILE)
	_make_anew()
	hud.me.trial_cards = false # else nothing would be closed, and the purse without end
	hud.me.changed.emit()
	hud.me.keep()
	hud.begin_day()


func _make_anew() -> void:
	fight.faces.forget()
	remove_child(hud)
	hud.queue_free()
	_add_hud()


## How far the opening has come, for the log of a virtual phone (--verbose)
static func _note(what: String) -> void:
	print_verbose("deckhold: %s ready at %d ms" % [what, Time.get_ticks_msec()])


## Every screen is filled, whatever its shape: ui/screen_fit.gd
func _fit_window() -> void:
	ScreenFit.fit(get_window(), hud.me.bigness if hud and hud.me else 1)
	_set_sharpness()


func _light() -> void:
	var lamp := DirectionalLight3D.new() # its colour is LAMP in real.gdshaderinc: a dim window; the candles do the rest
	lamp.look_at_from_position(Vector3(-5.5, 6.4, -1.0), Vector3.ZERO)
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 22
	lamp.shadow_blur = 2.2
	lamp.shadow_bias = 0.03
	lamp.shadow_normal_bias = 1.0
	add_child(lamp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b0807")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.6
	env.glow_intensity = 0.25
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 0.9
	_env = env
	_set_care(FINE)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


## The phone cannot keep up: first a little less sharp, then without the extras, then less sharp again, at last without the fine grain
func _spare() -> void:
	if _sharp > 0.9:
		_sharp = 0.85
	elif _care == FINE:
		_set_care(FAIR)
	elif _sharp > 0.7:
		_sharp = 0.7
	elif _care == FAIR:
		_set_care(POOR)
	elif _sharp > 0.55:
		_sharp = 0.55
	else:
		return
	FrameCount.lowered += 1
	_set_sharpness()


func _set_care(care: int) -> void:
	_care = care
	_env.ssao_enabled = care == FINE
	_env.glow_enabled = care == FINE
	Focus.on = care == FINE
	RenderingServer.global_shader_parameter_set("rich", 0.0 if care == POOR else 1.0)


## The table is drawn with at most two dots a point, and with fewer when the phone cannot keep up; words stay sharp
func _set_sharpness() -> void:
	var dots := ScreenFit.dots(get_window())
	get_viewport().scaling_3d_scale = clampf(2.0 / maxf(dots, 0.1), 0.25, 1) * _sharp


func _process(dt: float) -> void:
	if not fight or get_tree().paused:
		return
	if _warm > 0:
		_warm -= dt
	var hidden := _warm <= 0 and hud and hud.covered()
	if hidden: # a page lies over everything: the phone may rest
		fight.camera.resting = true
		OS.low_processor_usage_mode = true # draws only what changes
		_hidden = true
		return
	if _hidden: # only once: the last scene has its own say later
		fight.camera.resting = false
		OS.low_processor_usage_mode = false
		_hidden = false
	fight.run(minf(dt, LONGEST))
	if dt < 0.2:
		_slow += dt
		_count += 1
		if _count == 90:
			if _slow / 90 > 0.024:
				_spare()
			_slow = 0
			_count = 0
