extends Node3D
## Puts the game together: light, table, camera, and the words on the screen.

const LONGEST := 0.2 ## seconds that one picture may stand for: down to five pictures a second the match keeps the time of the clock
var fight: FightView
var hud: Hud
var net: SignIn
var _sharp := 1.0
var _slow: float
var _count: int
var _hidden: bool
var _warm := 3.0 ## the table is drawn so long behind the first page, so that the first match does not stutter


func _ready() -> void:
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
	add_child(fight)
	rig.make_current()
	_add_hud()
	hud.begin_day()
	_note("pages")
	$Wait.queue_free()


func _add_hud() -> void:
	hud = Hud.new(fight)
	hud.spoken.connect(speak, CONNECT_DEFERRED)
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
	var lamp := DirectionalLight3D.new() # its colour is LAMP in light.gdshaderinc
	lamp.look_at_from_position(Vector3(-4.4, 7, 1.6), Vector3.ZERO)
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 22
	lamp.shadow_blur = 1.2
	lamp.shadow_bias = 0.03
	lamp.shadow_normal_bias = 1.0
	add_child(lamp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("43294a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("43294a")
	env.fog_depth_begin = 15
	env.fog_depth_end = 30
	env.fog_depth_curve = 1
	env.fog_sky_affect = 0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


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
		get_viewport().disable_3d = true
		OS.low_processor_usage_mode = true # draws only what changes
		_hidden = true
		return
	if _hidden: # only once: the last scene has its own say later
		get_viewport().disable_3d = false
		OS.low_processor_usage_mode = false
		_hidden = false
	fight.run(minf(dt, LONGEST))
	if dt < 0.2:
		_slow += dt
		_count += 1
		if _count == 90:
			if _slow / 90 > 0.024 and _sharp > 0.55:
				_sharp -= 0.15
				_set_sharpness()
			_slow = 0
			_count = 0
