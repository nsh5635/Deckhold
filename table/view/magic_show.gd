class_name MagicShow
extends Node3D
## What magic does to the table: fire falls on every foe, ice grows round them in a snowstorm, lightning strikes them one by
## one, the ground breaks open under them, a whirlwind stands on every land. An enchantment lights up all own units.

const S := Shapes.S
const WIDE := 2.1 ## half of the table, in body heights
const LONG := 2.9
const MOST := 7 ## so many get the full effect; the others a small one
const PEOPLE: Dictionary[String, Color] = {"human": Color("ffd070"), "elf": Color("8dff9a"), "goblin": Color("ff7a48"), "dark": Color("c47cff"), "": Color("ffd873")}


class Thing: ## ice or rock that grows out of the table, stays and goes
	var node: MeshInstance3D
	var from: float
	var till: float
	var full: Vector3
	var at: Vector3
	var sinks: bool


class Whirl:
	var skins: Array[MeshInstance3D] = []
	var from: float
	var place: Vector3
	var large: float


var _fight: FightView
var _fx: Fx
var _things: Array[Thing] = []
var _whirls: Array[Whirl] = []
var _snow_till := -1.0
var _ice := StandardMaterial3D.new()
var _rock := StandardMaterial3D.new()
var _spike := CylinderMesh.new()
var _slab := CylinderMesh.new()
var _funnel := CylinderMesh.new()
var _skin := preload("res://shaders/whirl.gdshader")
var _grain: Texture2D
var _frost := GradientTexture2D.new()


func _init(fight: FightView) -> void:
	_fight = fight
	_fx = fight.fx
	_spike.top_radius = 0
	_spike.bottom_radius = 0.5
	_spike.height = 1
	_spike.radial_segments = 5
	_spike.rings = 1
	_ice.albedo_color = Color(0.62, 0.86, 1.0, 0.86)
	_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ice.roughness = 0.12
	_ice.metallic_specular = 0.9
	_ice.emission_enabled = true
	_ice.emission = Color(0.12, 0.30, 0.46)
	_ice.rim_enabled = true
	_ice.rim = 0.8
	_frost.fill = GradientTexture2D.FILL_RADIAL
	_frost.fill_from = Vector2(0.5, 0.5)
	_frost.fill_to = Vector2(1.0, 0.5)
	_frost.width = 128
	_frost.height = 128
	_frost.gradient = Gradient.new()
	_frost.gradient.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	_frost.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	_slab.top_radius = 0.2
	_slab.bottom_radius = 0.5
	_slab.height = 1
	_slab.radial_segments = 5
	_slab.rings = 1
	_rock.albedo_color = Color(0.66, 0.49, 0.34)
	_rock.emission_enabled = true # else the side away from the candles is black
	_rock.emission = Color(0.10, 0.07, 0.045)
	_rock.roughness = 1
	_funnel.top_radius = 0.74
	_funnel.bottom_radius = 0.10
	_funnel.height = 2.4
	_funnel.radial_segments = 28
	_funnel.rings = 10
	_funnel.cap_top = false
	_funnel.cap_bottom = false


func play(c: CardDef, hit: Array) -> void:
	var at: Array[Vector3] = []
	for f in _fight.fighters:
		if f.u and f.u.id in hit:
			at.append(f.spot)
	at.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	if c.aura:
		_bless(at, PEOPLE[c.tribe])
		return
	match c.element:
		"ice": _freeze(at, c.slow / float(Rules.TPS))
		"lightning": _strike(at)
		"earth": _break(at)
		"wind": _whirl(at)
		_: _burn(at)


func clear() -> void:
	for t in _things:
		t.node.queue_free()
	_things.clear()
	for w in _whirls:
		for s in w.skins:
			s.queue_free()
	_whirls.clear()
	_snow_till = -1


func _later(i: int, step: float, what: Callable) -> void:
	_fight.after(0.001 + i * step, what)


func _bless(at: Array[Vector3], color: Color) -> void:
	_fight.sound("bless")
	for i in at.size():
		_later(i, 0.05, func() -> void: _fight.show_blessing(at[i], color, i < MOST))


func _burn(at: Array[Vector3]) -> void:
	var grounds := _lands() # every land burns, whoever stands there
	for i in grounds.size():
		for k in 2:
			var q := _edge(grounds[i])
			_later(i + k * 3, 0.08, func() -> void: _fight.show_fire(q, 0.5, true))
	for i in at.size():
		_later(i, 0.09, func() -> void:
			if i < MOST:
				_fight.show_fire(at[i], 0.62, at.size() > 3)
			else:
				_fx.flair.flash(at[i], Color("ff9a3c"), 2.0, 0.3)
				_fx.burst(at[i], 12, 2.4, Fx.PUFF, [Color("ffb43c"), Color("ff7a2a")], 0.14, 0.6, 0, 1, 4))
	_fx.jolt(0.05)


func _strike(at: Array[Vector3]) -> void:
	var grounds := _lands() # no land is spared
	for i in grounds.size():
		var q := _edge(grounds[i])
		_later(i, 0.13, func() -> void: _fight.show_bolt(q))
	for i in at.size():
		_later(i, 0.10, func() -> void: _fight.show_bolt(at[i]))
	for i in mini(3, at.size()): # the storm rolls on
		_later(i, 0.22, func() -> void: _fight.after(at.size() * 0.1 + 0.25, func() -> void: _fight.show_bolt(at[-1 - i] + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.3, 0.3)))))


## The middle of every land on the table
func _lands() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n in range(1, 6):
		if _fight.rules.lies(n):
			var place := _fight.rules.places[n]
			out.append(_fight.field.on(place.x, place.y))
	return out


## Anywhere on a land, but not in its very middle, where the units stand
func _edge(middle: Vector3) -> Vector3:
	var a := randf() * TAU
	return middle + Vector3(cos(a) * randf_range(0.5, 0.85), 0, sin(a) * randf_range(0.34, 0.6))


func _freeze(at: Array[Vector3], long: float) -> void:
	_fight.sound("raise")
	_snow_till = _fx.now + 2.6
	for p in _lands(): # the ground freezes over and crystals shoot up all about
		_fx.mark(p + Vector3(0, 0.03, 0), _frost, 3.0, 0.3, 3.2, Color(0.72, 0.90, 1.0, 0.85))
		for i in 7:
			var q := _edge(p)
			var out := (q - p).normalized()
			var high := randf_range(0.5, 1.15)
			_later(i, 0.05, func() -> void:
				_grow(_ice, q, Vector3(0.20 + high * 0.1, high, 0.20 + high * 0.1), out * randf_range(0.2, 0.5), 1.9, false)
				_grow(_ice, q + out.cross(Vector3.UP) * 0.13, Vector3(0.15, high * 0.55, 0.15), out.rotated(Vector3.UP, 1.1) * 0.6, 1.8, false)
				_fx.burst(q, 5, 1.4, Fx.STAR, [Color.WHITE, Color("9fdcff")], 0.08, 0.7, 0, 1.2, 3))
	for i in at.size():
		_later(i, 0.06, func() -> void:
			var p := at[i]
			_fx.flair.flash(p + Vector3(0, 0.4, 0), Color("bfe8ff"), 2.4, 0.3)
			_fx.ring(p, 0.3, 3.0, 0.5, Color("cfefff"))
			_fx.burst(p + Vector3(0, 0.3, 0), 14, 1.8, Fx.STAR, [Color.WHITE, Color("9fdcff")], 0.1, 0.8, 0, 1.5, 3)
			if i >= MOST * 2:
				return
			for j in 5:
				var a := j * TAU / 5 + randf_range(-0.4, 0.4)
				var out := Vector3(cos(a), 0, sin(a))
				_grow(_ice, p + out * randf_range(0.20, 0.36), Vector3(0.15, randf_range(0.34, 0.72), 0.15), out * randf_range(0.15, 0.4), minf(long * 0.45, 3.2), false))


func _break(at: Array[Vector3]) -> void:
	_fight.sound("boom")
	_fx.jolt(0.11)
	var middle := _fight.field.at(220, 325)
	for p in _lands(): # every land breaks open and slabs of it are thrust up
		_fx.crack(p, 3.0, 0.3, 3.6)
		for i in 6:
			var q := _edge(p)
			var out := (q - p).normalized()
			_fight.after(0.05 + i * 0.05, func() -> void:
				_grow(_rock, q, Vector3(randf_range(0.34, 0.52), randf_range(0.45, 0.95), randf_range(0.24, 0.36)), out * randf_range(0.35, 0.9), 2.0, true)
				_fx.dust(q, 7, 1.5)
				_fx.burst(q, 7, 3.0, Fx.PUFF, [Color("8a6a48"), Color("5d4630"), Color("b08a5c")], 0.11, 0.9, 0, 0.9, 7))
	for i in at.size():
		var p := at[i]
		for k in 4: # a crack runs from the middle to everyone
			var q := middle.lerp(p, (k + 1) / 5.0) + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))
			_fight.after(0.001 + k * 0.04, func() -> void:
				if i < MOST:
					_fx.crack(Vector3(q.x, p.y, q.z), 0.9, 0.2, 2.6)
					_fx.dust(q, 3, 0.9))
		_fight.after(0.17 + i * 0.03, func() -> void:
			_fight.sound("slam")
			_fx.crack(p, 1.9, 0.3, 3.4)
			_fx.dust(p, 10, 1.5)
			_fx.flair.flash(p, Color("ffa64a", 0.7), 1.6, 0.25)
			_fx.burst(p, 14, 2.8, Fx.PUFF, [Color("8a6a48"), Color("5d4630"), Color("b08a5c")], 0.1, 0.9, 0, 0.6, 7)
			if i >= MOST * 2:
				return
			for j in 5:
				var a := j * TAU / 5 + randf_range(-0.4, 0.4)
				var out := Vector3(cos(a), 0, sin(a))
				_grow(_rock, p + out * randf_range(0.26, 0.42), Vector3(randf_range(0.2, 0.3), randf_range(0.3, 0.55), randf_range(0.18, 0.26)), out * randf_range(0.2, 0.5), 2.2, true))
	for i in 2:
		_fight.after(0.3 + i * 0.25, func() -> void: _fx.jolt(0.06))


func _grow(look: Material, at: Vector3, full: Vector3, lean: Vector3, long: float, sinks: bool) -> void:
	var t := Thing.new()
	t.node = MeshInstance3D.new()
	t.node.mesh = _slab if sinks else _spike
	t.node.material_override = look
	t.node.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + lean).normalized())) * Basis(Vector3.UP, randf() * TAU)
	t.node.scale = Vector3.ONE * 0.001
	t.at = at
	t.full = full * S
	t.from = _fx.now
	t.till = _fx.now + long + randf_range(0, 0.3)
	t.sinks = sinks
	add_child(t.node)
	_things.append(t)


func _whirl(at: Array[Vector3]) -> void:
	_fight.sound("swing")
	if not _grain:
		_grain = SpentView.noise()
	for n in range(1, 6):
		if not _fight.rules.lies(n):
			continue
		var place := _fight.rules.places[n]
		var w := Whirl.new()
		w.place = _fight.field.on(place.x, place.y)
		w.from = _fx.now + randf_range(0, 0.15)
		w.large = randf_range(0.85, 1.05)
		for k in 2:
			var m := MeshInstance3D.new()
			m.mesh = _funnel
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var look := ShaderMaterial.new()
			look.shader = _skin
			look.set_shader_parameter("grain", _grain)
			look.set_shader_parameter("turns", 1.2 if k else 1.9)
			look.set_shader_parameter("tint", Color(0.72, 0.90, 0.86, 0.8) if k else Color(0.62, 0.66, 0.60, 0.9))
			m.material_override = look
			add_child(m)
			w.skins.append(m)
		_whirls.append(w)
	for p in at:
		_fx.dust(p, 8, 1.3)
		for i in 10:
			_fx.circle(p, 0.3, Fx.LEAF if i % 3 else Fx.PUFF, Color("a8c8a0") if i % 3 else Color("c8d8d0"), 0.1, 1.4, randf_range(1.2, 2), randf_range(0.6, 1.5), 0.25)


const STANDS := 2.3 ## seconds of a whirlwind


func run(dt: float) -> void:
	var now := _fx.now
	for t in _things:
		var k := clampf((now - t.from) / 0.2, 0, 1)
		var up := 1 - pow(1 - k, 3) + 0.18 * sin(k * PI)
		var go := clampf((now - t.till) / 0.45, 0, 1)
		var high := up * (1 - go)
		t.node.scale = Vector3(t.full.x * (0.6 + 0.4 * up), maxf(t.full.y * high, 0.001), t.full.z * (0.6 + 0.4 * up)) * (1.0 if t.sinks else 1 - 0.4 * go)
		t.node.position = t.at * S + t.node.basis.orthonormalized().y * t.full.y * high * 0.42
	for t in _things.filter(func(q: Thing) -> bool: return now > q.till + 0.45):
		t.node.queue_free()
		_things.erase(t)
	for w in _whirls:
		var a := now - w.from
		var grown := smoothstep(0, 0.5, a) * (1 - smoothstep(STANDS - 0.5, STANDS, a))
		for i in w.skins.size():
			var m := w.skins[i]
			m.scale = Vector3.ONE * S * w.large * (1.0 if i else 0.66)
			m.position = w.place * S + Vector3(0, m.scale.y * 1.2, 0)
			var look: ShaderMaterial = m.material_override
			look.set_shader_parameter("clock", now)
			look.set_shader_parameter("grown", grown * 1.35)
			look.set_shader_parameter("seen", grown)
		if grown > 0.2 and randf() < dt * 40:
			_fx.circle(w.place, 0.16, Fx.LEAF if randf() < 0.5 else Fx.PUFF, [Color("8fae7c"), Color("b9a27a"), Color("d6e6df")].pick_random(), 0.09, 1.1, randf_range(1.6, 2.6), randf_range(0.9, 1.7), 0.42)
	for w in _whirls.filter(func(q: Whirl) -> bool: return now > q.from + STANDS):
		for s in w.skins:
			s.queue_free()
		_whirls.erase(w)
	if now < _snow_till: # wind-driven snow over the whole table
		for i in mini(22, ceili(dt * 480)):
			var p := Vector3(randf_range(-WIDE - 1.2, WIDE), randf_range(0.5, 2.2), randf_range(-LONG, LONG))
			_fx.spark(p, Fx.PUFF, Color(0.92, 0.97, 1.0), randf_range(0.04, 0.12), randf_range(0.6, 1.1), Vector3(randf_range(2.2, 4.4), randf_range(-1.6, -0.5), randf_range(-0.3, 0.6)), 0, 0.1)
