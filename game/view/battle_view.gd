extends Node2D
## Composes the battle screen world: arena, bridge flags, Y-sorted actors,
## effects layer and screen shake. Consumes sim events (tick_finished) and
## reads sim state; never mutates the sim.

const Layout = preload("layout.gd")
const ArenaView = preload("arena_view.gd")
const BridgeFlagsView = preload("bridge_flags_view.gd")
const UnitView = preload("unit_view.gd")
const TowerView = preload("tower_view.gd")
const HitSpark = preload("hit_spark.gd")
const FxArt = preload("art/fx_art.gd")
const ProceduralSpriteProvider = preload("art/procedural_sprite_provider.gd")
const ScreenShake = preload("screen_shake.gd")
const FLASH_SHADER = preload("flash.gdshader")

const SPARK_TOWARD_ATTACKER_PX := 6

var sim
var clock
var provider # SpriteProvider
var flags: Node2D
var _world := Node2D.new()
var _actors := Node2D.new()
var _fx := Node2D.new()
var _shake := ScreenShake.new()
var _units: Dictionary = {} # id -> UnitView (kept while blinking out)
var _towers: Dictionary = {} # id -> TowerView
var _sparks: Array = []
var _spark_frames: Array[Texture2D] = []
var _shadow_tex: Texture2D
var _flash_mat := ShaderMaterial.new()


func setup(p_sim, p_clock, p_provider = null) -> void:
	sim = p_sim
	clock = p_clock
	provider = p_provider if p_provider != null else ProceduralSpriteProvider.new()
	_flash_mat.shader = FLASH_SHADER
	_flash_mat.set_shader_parameter("flash", 1.0)
	_spark_frames = FxArt.spark_frames()
	_shadow_tex = FxArt.shadow(12, 5)
	add_child(_world)
	var arena := ArenaView.new()
	arena.setup(sim.arena)
	_world.add_child(arena)
	flags = BridgeFlagsView.new()
	flags.setup(sim)
	_world.add_child(flags)
	_actors.y_sort_enabled = true
	_world.add_child(_actors)
	_fx.z_index = 10
	_world.add_child(_fx)
	for t in sim.towers():
		var tv := TowerView.new()
		tv.setup(t, _flash_mat)
		_actors.add_child(tv)
		_towers[t.id] = tv
	sim.tick_finished.connect(_on_tick)


func unit_view_count() -> int:
	return _units.size()


func unit_view(id: int):
	return _units.get(id)


func spark_count() -> int:
	return _sparks.size()


func _on_tick(tick: int, events: Array) -> void:
	for e in sim.units():
		if not _units.has(e.id):
			_spawn_view(e)
		_units[e.id].on_tick()
	for ev in events:
		_on_event(tick, ev)


func _spawn_view(e) -> void:
	var uv := UnitView.new()
	uv.setup(e, provider.get_frames(e.card_id, e.team), provider.feet_offset(),
			_shadow_tex, _flash_mat)
	_actors.add_child(uv)
	_units[e.id] = uv


func _on_event(tick: int, ev: Dictionary) -> void:
	match ev["type"]:
		"attack_start":
			var target = _view_of(ev["target"])
			if _units.has(ev["id"]) and target != null:
				_units[ev["id"]].on_attack_start(tick, target.feet_screen())
		"attack_cancel":
			if _units.has(ev["id"]):
				_units[ev["id"]].on_attack_cancel()
		"hit":
			_on_hit(ev)
		"death":
			if _units.has(ev["id"]):
				_units[ev["id"]].on_death()
		"tower_destroyed":
			if _towers.has(ev["id"]):
				_towers[ev["id"]].on_destroyed()
			_shake.start(3, 12)
		"bridge_captured":
			flags.set_bridge_owner(ev["bridge"], ev["team"])


func _on_hit(ev: Dictionary) -> void:
	var attacker = _units.get(ev["attacker"])
	var target = _view_of(ev["target"])
	if target == null:
		return
	var from: Vector2 = attacker.feet_screen() if attacker != null else target.feet_screen()
	if attacker != null:
		attacker.on_hit_dealt()
	target.on_hit_taken(from, ev["hp_left"])
	var at: Vector2 = target.body_center()
	var toward: Vector2 = (from - target.feet_screen())
	if toward.length() > 0.5:
		at += (toward.normalized() * SPARK_TOWARD_ATTACKER_PX).round()
	var spark := HitSpark.new()
	spark.setup(_spark_frames, at.round())
	_fx.add_child(spark)
	_sparks.append(spark)
	if _towers.has(ev["target"]):
		_shake.start(1, 2)


func _view_of(id: int):
	if _units.has(id):
		return _units[id]
	return _towers.get(id)


func _process(_delta: float) -> void:
	frame_update()


## One display frame of visuals. Public so headless tests can drive it.
func frame_update() -> void:
	var lt: int = clock.last_tick()
	var a: float = clock.alpha
	for id in _units.keys():
		var uv = _units[id]
		if not uv.frame_update(lt, a):
			_units.erase(id)
			uv.queue_free()
	for tv in _towers.values():
		tv.frame_update()
	for s in _sparks.duplicate():
		if not s.tick_frame():
			_sparks.erase(s)
			s.queue_free()
	_world.position = _shake.next_offset()
