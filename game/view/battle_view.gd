extends Node2D
## Composes the battle screen world: arena, deploy outline, bridge flags,
## Y-sorted actors (units + towers), effects layer and screen shake.
## Consumes sim events (tick_finished) and reads sim state; never mutates it.

const Layout = preload("layout.gd")
const ArenaView = preload("arena_view.gd")
const BridgeFlagsView = preload("bridge_flags_view.gd")
const DeployAreaView = preload("deploy_area_view.gd")
const UnitView = preload("unit_view.gd")
const TowerView = preload("tower_view.gd")
const HitSpark = preload("hit_spark.gd")
const TowerShot = preload("tower_shot.gd")
const FxArt = preload("art/fx_art.gd")
const ProceduralSpriteProvider = preload("art/procedural_sprite_provider.gd")
const ScreenShake = preload("screen_shake.gd")
const FLASH_SHADER = preload("flash.gdshader")

const SPARK_TOWARD_ATTACKER_PX := 6
const DUST_Y := -3 # dust sits just above the feet

var sim
var clock
var provider # SpriteProvider
var flags: Node2D
var deploy_area: Node2D
var _world := Node2D.new()
var _actors := Node2D.new()
var _fx := Node2D.new()
var _shake := ScreenShake.new()
var _units: Dictionary = {} # id -> UnitView (kept while blinking out)
var _towers: Dictionary = {} # id -> TowerView
var _effects: Array = [] # HitSpark / TowerShot, each has tick_frame()
var _spark_frames: Array[Texture2D] = []
var _big_spark_frames: Array[Texture2D] = []
var _dust_frames: Array[Texture2D] = []
var _shadows: Dictionary = {} # width px -> Texture2D
var _flash_mat := ShaderMaterial.new()
var _tower_shots := 0
var _dusts := 0


func setup(p_sim, p_clock, p_provider = null, local_team: int = 0) -> void:
	sim = p_sim
	clock = p_clock
	Layout.configure(sim.config)
	provider = p_provider if p_provider != null else ProceduralSpriteProvider.new()
	_flash_mat.shader = FLASH_SHADER
	_flash_mat.set_shader_parameter("flash", 1.0)
	_spark_frames = FxArt.spark_frames()
	_big_spark_frames = FxArt.big_spark_frames()
	_dust_frames = FxArt.dust_frames()
	add_child(_world)
	var arena := ArenaView.new()
	arena.setup(sim.arena)
	_world.add_child(arena)
	deploy_area = DeployAreaView.new()
	deploy_area.setup(sim.arena, local_team)
	_world.add_child(deploy_area)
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


## Adds a read-only overlay (e.g. debug/collision_overlay.gd) to the world
## layer so it shakes with the arena.
func add_overlay(node: Node2D) -> void:
	_world.add_child(node)


func unit_view_count() -> int:
	return _units.size()


func unit_view(id: int):
	return _units.get(id)


func tower_view(id: int):
	return _towers.get(id)


func spark_count() -> int:
	return _effects.size()


## Tower hits shown so far (screenshots wait for one).
func tower_shot_count() -> int:
	return _tower_shots


func _on_tick(tick: int, events: Array) -> void:
	for e in sim.units():
		if not _units.has(e.id):
			_spawn_view(e)
		_units[e.id].on_tick()
	for ev in events:
		_on_event(tick, ev)


func _spawn_view(e) -> void:
	var uv := UnitView.new()
	uv.setup(e, provider, _shadow_for(e.radius), _flash_mat)
	uv.on_landed = _dust
	_actors.add_child(uv)
	_units[e.id] = uv


func _shadow_for(radius_fx: int) -> Texture2D:
	var w := maxi(10, Layout.fx_len(radius_fx) * 2 + 2)
	if not _shadows.has(w):
		_shadows[w] = FxArt.shadow(w, maxi(5, w / 3))
	return _shadows[w]


## Hard-pixel dust puff at a unit's feet (fall / knockback landing).
func _dust(feet: Vector2) -> void:
	var d := HitSpark.new()
	d.setup(_dust_frames, Layout.snap(feet) + Vector2(0, DUST_Y))
	_add_effect(d)
	_dusts += 1


func dust_count() -> int:
	return _dusts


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
			_on_hit(ev, tick)
		"death":
			if _units.has(ev["id"]):
				_units[ev["id"]].on_death(tick)
		"tower_destroyed":
			if _towers.has(ev["id"]):
				_towers[ev["id"]].on_destroyed()
			_shake.start(4 if ev.get("kind", "") == "keep" else 3, 14)
		"bridge_captured":
			flags.set_bridge_owner(ev["bridge"], ev["team"])


func _on_hit(ev: Dictionary, tick: int) -> void:
	var target = _view_of(ev["target"])
	if target == null:
		return
	var shooter = _towers.get(ev["attacker"])
	if shooter != null:
		var shot := TowerShot.new()
		shot.setup(shooter.muzzle(), target.body_center())
		_add_effect(shot)
		_tower_shots += 1
	var attacker = _units.get(ev["attacker"])
	var from: Vector2 = target.feet_screen()
	if attacker != null:
		from = attacker.feet_screen()
		attacker.on_hit_dealt()
	elif shooter != null:
		from = shooter.feet_screen()
	if _units.has(ev["target"]):
		target.on_hit_taken(from, ev["hp_left"], tick)
	else:
		target.on_hit_taken(from, ev["hp_left"])
	var at: Vector2 = target.body_center()
	var toward: Vector2 = (from - target.feet_screen())
	if toward.length() > 0.5:
		at += (toward.normalized() * SPARK_TOWARD_ATTACKER_PX).round()
	var heavy: bool = ev.get("heavy", false)
	if attacker != null and ev.has("attack") and ev["index"] % 2 == 1 \
			and attacker.entity.def["attacks"][ev["attack"]]["area_radius"] > 0:
		return # area attacks hit every 2 ticks: spark every other hit only
	var spark := HitSpark.new()
	spark.setup(_big_spark_frames if heavy else _spark_frames, at.round())
	_add_effect(spark)
	if heavy:
		_shake.start(2, 6)
	elif _towers.has(ev["target"]):
		_shake.start(1, 2)


func _add_effect(fx: Node) -> void:
	_fx.add_child(fx)
	_effects.append(fx)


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
	for fx in _effects.duplicate():
		if not fx.tick_frame():
			_effects.erase(fx)
			fx.queue_free()
	_world.position = _shake.next_offset()
