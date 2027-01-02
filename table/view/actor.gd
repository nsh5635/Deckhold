class_name Actor
extends Fighter
## A character with a body and moves of its own, from units/<card>/ (see UnitModel).

const BATS := preload("res://shaders/bats.gdshader")
const FLOCK := 13

var model: UnitModel
var bats: bool ## crosses the table as a cloud of bats
var _root: Node3D
var _player: AnimationPlayer
var _bones: Skeleton3D
var _weapon: int
var _head: int
var _shield: int
var _meshes: Array[MeshInstance3D] = []
var _disc: MeshInstance3D
var _disc_look := ShaderMaterial.new()
var _flock: MultiMeshInstance3D
var _butterflies: Butterflies
var _sweep: Sweep
var _moon: Crescent
var _clip: String
var _t: float ## seconds since the move began
var _done: float
var _hits: Array[float] = []
var _face: float
var _speed: float
var _atk: AttackDef
var _tick: int
var _swings: int
var _due_clip: String ## a blow that is about to start
var _due_in: float
var _due_speed: float
var _cue: int
var _roar: float
var _far: float
var _dust: float
var _side: float
var _tongue: Tongue
var _casket: Casket ## in which his soul waits, if he is one who comes back


func _init(view: FightView, m: UnitModel) -> void:
	stage = view
	model = m
	card = m.card
	size = m.size
	tint = m.color
	_root = m.scene.instantiate()
	add_child(_root)
	_player = _root.find_children("*", "AnimationPlayer", true, false)[0]
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_bones = _root.find_children("*", "Skeleton3D", true, false)[0]
	_weapon = _bones.find_bone(m.weapon)
	_head = _bones.find_bone("head")
	_shield = _bones.find_bone("shield")
	for n: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m.skin_for(n.name)
		n.extra_cull_margin = 2
		_meshes.append(n)
		n.lod_bias = 0.3 # seen from afar: the look stays, and there may be thirty of them
	_disc_look.shader = Fx.MARK
	_disc_look.set_shader_parameter("picture", preload("res://art/shade.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_disc = Shapes.node(plane, _disc_look, stage.world, false)
	_sweep = Sweep.new(tint)
	stage.fx.add_child(_sweep)
	if m.flare == "crescent":
		_moon = Crescent.new()
		stage.fx.add_child(_moon)
	if m.travel == "bats":
		_make_flock()
	if m.butterflies > 0 or m.spirits:
		_butterflies = Butterflies.new(m.butterflies, m.spirits)
		_butterflies.scale = Vector3.ONE * size
		stage.world.add_child(_butterflies)
		_butterflies.hold(m.spirits, _root, "weapon")


func _make_flock() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _bat_shape()
	many.instance_count = FLOCK
	for i in FLOCK:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(randf() * TAU, randf_range(0.1, 0.48), randf_range(0.25, 1.15), randf_range(4, 8)))
	_flock = MultiMeshInstance3D.new()
	_flock.multimesh = many
	var look := ShaderMaterial.new()
	look.shader = BATS
	_flock.material_override = look
	_flock.extra_cull_margin = 2
	_flock.visible = false
	stage.world.add_child(_flock)


static func _bat_shape() -> ArrayMesh:
	var p := [Vector3(0, 0, 0.05), Vector3(0, 0, -0.06), Vector3(0.07, 0.01, 0.06), Vector3(0.06, 0, -0.025), Vector3(0.115, 0, -0.07),
		Vector3(0.14, 0.01, 0.045), Vector3(0.13, 0, -0.015), Vector3(0.2, 0, -0.04)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [1, -1]:
		for i: int in [0, 2, 1, 1, 2, 3, 3, 2, 4, 2, 5, 4, 4, 5, 6, 5, 7, 6]:
			st.add_vertex(p[i] * Vector3(side, 1, 1))
	for i: int in [0, 1, 2, 0, 2, 3]: # the body
		st.add_vertex([Vector3(-0.024, 0.01, 0.045), Vector3(0.024, 0.01, 0.045), Vector3(0.018, 0.01, -0.045), Vector3(-0.018, 0.01, -0.045)][i])
	return st.commit()


func begin(body: Body, where: Vector3) -> void:
	size = model.size * (0.5 if body.young else 1.0)
	super(body, where)
	lift = model.lift
	_face = want
	_disc_look.set_shader_parameter("tint", Color(Shapes.TEAM[team], 0.55))
	_disc.visible = true
	_set_bats(false, true)
	if _butterflies:
		_butterflies.begin(where)
	_clip = ""
	_atk = null
	_due_clip = ""
	_swings = 0
	_far = 0
	_speed = 0
	_side = randf() * 6
	_player.stop()
	play("idle", 0)


func end() -> void:
	super()
	_disc.visible = false
	_sweep.clear()
	if _moon:
		_moon.visible = false
	if _flock:
		_flock.visible = false
	if _butterflies:
		_butterflies.visible = false
	if _casket:
		_casket.visible = false
	if _tongue:
		_tongue.visible = false


func leave() -> void:
	_disc.queue_free()
	_sweep.queue_free()
	if _moon:
		_moon.queue_free()
	if _flock:
		_flock.queue_free()
	if _butterflies:
		_butterflies.queue_free()
	if _casket:
		_casket.queue_free()
	if _tongue:
		_tongue.queue_free()
	super()


# ---- moves

func play(clip: String, fade: float = 0.1, speed: float = 1.0) -> void:
	var move: UnitModel.Move = model.moves[clip]
	_player.speed_scale = speed
	if _clip == clip:
		if move.loop:
			return
		_player.stop(true)
	_player.play(clip, fade)
	_clip = clip
	_t = 0
	_done = INF if move.loop else move.length / speed
	_hits.clear()
	for h in move.hits:
		_hits.append(h / speed)


func busy() -> bool:
	return _done != INF and _t < _done


func striking() -> bool:
	return busy() and model.is_blow(_clip)


func bone(i: int) -> Vector3:
	return (_bones.global_transform * _bones.get_bone_global_pose(i).origin) / Shapes.S if i >= 0 else mid()


func mouth() -> Vector3:
	return bone(_head) + Vector3(sin(_face), -0.1, cos(_face)) * size * model.snout if _head >= 0 else super()


func _tip(k: float) -> Vector3:
	if _weapon < 0: # bare hands: just before him
		return spot + Vector3(sin(_face), 0.5, cos(_face)) * size * 0.5
	return _bones.global_transform * (_bones.get_bone_global_pose(_weapon) * (model.way * model.tip * k)) / Shapes.S


func muzzle() -> Vector3:
	return bone(_weapon) if _weapon >= 0 else super()


func greet(foe: Fighter) -> void:
	super(foe)
	_set_bats(false)
	_cue = 0
	_roar = 0
	var time := maxf(0.3, (u.greets - stage.game.tick) / float(Rules.TPS))
	play("ready", 0.12, maxf(model.greet_speed, model.moves["ready"].length / time))
	if foe:
		want = atan2(foe.spot.x - spot.x, foe.spot.z - spot.z)


func shout() -> void:
	super()
	if not u or u.atk or bats or busy():
		return
	_cue = 0
	_roar = 0
	play("ready", 0.1, maxf(1, model.moves["ready"].length / 1.1))


func cheer() -> void:
	if bats:
		return
	_due_clip = ""
	_cue = 0
	want = 0
	play("ready", 0.15)


func _set_bats(on: bool, quiet: bool = false) -> void:
	if bats == on and not quiet:
		return
	bats = on
	_root.visible = not on
	if _flock:
		_flock.visible = on
	if quiet:
		return
	stage.fx.burst(mid(), 12, 1.3, Fx.PUFF, [Color("3a2336"), Color("5a2b44"), Color("7c2f45")], 0.3, 0.5, 0.6, 3, 0, 0.75)
	stage.fx.spark(mid(), Fx.RING, Color("d8405a"), 0.2, 0.3, Vector3.ZERO, 3)


## A blow of the rules begins: choose a move and start it so that it lands on the same tick
func _swing() -> void:
	if not u.c.ranged and Blows.weapon(card) != "breath":
		stage.sound("swing")
	var due := maxf(0.05, (u.atk.hits[0].tick - u.t) / float(Rules.TPS)) + model.late
	var clip := model.blow_for(u.atk.hits.size(), _swings)
	_swings += 1
	var hit: float = model.moves[clip].hits[0]
	_due_speed = clampf(hit / due, 1, 2.4)
	_due_in = maxf(0, due - hit / _due_speed)
	_due_clip = clip


func wound(share: float, by: Fighter, how: String, from: Vector3 = Vector3.INF) -> void:
	_set_bats(false)
	super(share, by, how, from)
	if how == "wear" or dead or waits() or striking() or _due_clip and _due_in < 0.3:
		return
	if share <= 0.16 and model.moves.has("block") and randf() < 0.3:
		play("block", 0.05, 1.1)
	elif _clip != "hit" or _t > 0.2:
		play("hit", 0.05, 1.15)


func enjoy(victim: Fighter) -> void:
	if not model.drinks:
		return
	for i in 7:
		var q := victim.mid() + Vector3(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15), randf_range(-0.15, 0.15))
		stage.fx.spark(q, Fx.PUFF, Color("e0334d"), randf_range(0.06, 0.12), 0.5, (mid() - q) * 1.9, 0, 0)


func fall(dir: Vector3) -> void:
	_set_bats(false)
	var broken := waits()
	super(dir)
	_due_clip = ""
	if broken: # only his casket is left to break
		_break_casket()
		return
	play("fall", 0.06)


# ---- a lich waits in his casket

func waits() -> bool:
	return _casket != null and _casket.visible


func _wait(dt: float) -> void:
	if not _casket:
		_casket = Casket.new()
		stage.world.add_child(_casket)
	if not _casket.visible: # he has just fallen
		if _clip != "fall":
			_due_clip = ""
			play("fall", 0.06, 1.5)
		if _t < 0.8:
			return
		_casket.open()
		stage.fx.flair.pillar(spot, Casket.LIGHT, 0.4, 2.2, 0.7)
		stage.fx.burst(mid(0.4), 14, 1.2, Fx.PUFF, [Casket.LIGHT, Color("1f6f66"), Color("2b2236")], 0.22, 0.8, 0.3, 2)
	_root.visible = false
	_casket.run(dt, spot, size, _face, stage.fx, (u.egg - stage.game.tick) / float(Rules.TPS))


## Up again: the light throws the lid off and he stands there
func rise() -> void:
	if _casket:
		_casket.visible = false
	_root.visible = true
	age = 0.55 # he grows out of the light
	play("ready", 0)


func _break_casket() -> void:
	_casket.visible = false
	stage.sound("boom")
	var p := spot + Vector3(0, 0.25, 0) * size
	stage.fx.flair.flash(p, Casket.LIGHT, 2.6, 0.35)
	stage.fx.burst(p, 16, 2.4, Fx.PUFF, [Color("3a2b3f"), Color("d9a441"), Color("5a4660")], 0.1, 0.8, 0, 0.6, 6)
	stage.fx.burst(p, 14, 1.4, Fx.STAR, [Casket.LIGHT, Color("d8fff4")], 0.12, 1.0, 0, 1.2, -1)
	end()


# ---- blows with a light of their own

## Straight to the next foe after a kill: the blow is already half way
func dart() -> void:
	var clip := model.blow_for(1, _swings)
	_swings += 1
	_due_clip = ""
	play(clip, 0.03, 1.5)
	_t = maxf(0, _hits[0] - 0.12)
	_player.seek(_t * 1.5, true)


## The toad catches somebody who stands there
func lash(at: Vector3) -> void:
	if not _tongue:
		_tongue = Tongue.new()
		stage.world.add_child(_tongue)
	_tongue.lash(at)
	if not busy() or not striking():
		play("atk1", 0.05, 1.6)


func _flare() -> void:
	var fx := stage.fx
	var p := mid(0.62) + Vector3(sin(_face), 0, cos(_face)) * size * 0.55
	match model.flare:
		"crescent": # the sword leaves its moon in the air
			var back := _swings % 2 == 0
			_moon.draw(mid(0.55), _face, 1.0 * size, 0.42 if back else -0.36, back, tint)
			fx.flair.flash(p, tint, 0.8, 0.12)
			for i in 9:
				var a := _face + deg_to_rad(lerpf(-85, 85, i / 8.0))
				var way := Vector3(sin(a), randf_range(0.0, 0.5), cos(a))
				fx.spark(mid(0.55) + way * 0.75 * size, Fx.STAR, Color("fff6d8") if i % 2 else tint, 0.1, 0.45, way * 1.5, 0, 1.6, 1.5, 5)
		"moon": # two thin moons, one after the other
			fx.flair.cut(p, Color("dfeaff"), 1.5 * size, randf() * TAU, 0.22)
			fx.flair.cut(p, tint, 1.1 * size, randf() * TAU, 0.3)
			for i in 6:
				fx.spark(p, Fx.STAR, Color("e8f0ff") if i % 2 else tint, 0.09, 0.4, Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * 1.4, 0, 1.6, 1, 5)
		"embers": # the glowing hammer
			fx.flair.flash(p, Color("ffb040"), 1.1, 0.18)
			fx.burst(p, 14, 2.3, Fx.STAR, [Color("ffd98a"), Color("ff8a2a"), Color("ffb84d")], 0.09, 0.6, 0, 1.2, 5)
		"horn": # light runs along the horn
			var q := mouth() + Vector3(sin(_face), 0.25, cos(_face)) * 0.3 * size
			fx.flair.flash(q, Color("fff3d0"), 1.5, 0.25)
			fx.flair.cut(q, Color("ffffff"), 1.2 * size, _face, 0.2)
			fx.burst(q, 10, 1.7, Fx.STAR, [Color("ffffff"), Color("d8ffd0"), Color("ffe9a8")], 0.1, 0.6, 0, 1.4, 1)
		"soul": # the lantern flares up
			var q := bone(_weapon) if _weapon >= 0 else p
			fx.flair.flash(q, tint.lightened(0.3), 1.7, 0.3)
			fx.flair.circle(spot, tint, 1.5 * size, 0.7, 2.2)
			for i in 8:
				fx.circle(q - Vector3(0, 0.2, 0), 0.1 + 0.03 * i, Fx.PUFF if i % 2 else Fx.STAR, tint if i % 3 else Color("e2fff6"), 0.12, 0.7, 3.5, 0.7, 0.2)


# ---- one picture

func act(dt: float, f: float) -> void:
	if flight:
		if visible:
			_fly(dt)
		return
	age += dt
	var step := dt * 0.08 if hold > 0 else dt
	hold -= dt
	if u and u.asleep > stage.game.tick:
		step *= 0.15
	if u:
		_live(dt, f)
	else:
		dead += dt
		if dead > 1.9:
			vanish(10, 0.4)
			return
	settle(dt)
	_go_in(dt)
	if _tongue:
		_tongue.run(dt, mouth())
	var before := _t
	_t += step
	_cues(before)
	_place(dt)
	_player.advance(step)
	if _butterflies and age > 0.7:
		var sent := striking() and _hits.any(func(h: float) -> bool: return _t > h - 0.1 and _t < h + 0.3)
		_butterflies.follow(dt, position, _face, sent, dead > 0 or waits())
	if _moon:
		_moon.run(dt)
	elif not bats:
		var on := striking() and model.tip > 0 and _hits.any(func(h: float) -> bool: return _t > h - 0.13 and _t < h + 0.1)
		_sweep.add(_tip(0.35) if on else Vector3.ZERO, _tip(1) if on else Vector3.ZERO, on, dt)


func _fly(dt: float) -> void:
	play("walk", 0.1, 1.15)
	flight.run(dt)
	position = flight.place
	basis = flight.stand.scaled_local(Vector3.ONE * flight.size())
	_root.visible = true
	_player.advance(dt)
	_disc_look.set_shader_parameter("tint", Color(0, 0, 0, 0.6)) # its shadow runs along the table
	_disc.position = Vector3(position.x, stage.field.height(position.x, position.z) + 0.012, position.z)
	_disc.scale = Vector3.ONE * size * lerpf(1.5, 0.78, flight.fall)
	if flight.over():
		_face = flight.heading
		age = 2 # it has grown long ago
		_disc_look.set_shader_parameter("tint", Color(Shapes.TEAM[team], 0.55))
		_alight()
		_cue = 0
		_roar = 0
		play("ready", 0.15)


func _live(dt: float, f: float) -> void:
	if u.egg > stage.game.tick:
		_wait(dt)
		return
	if u.inside: # there he only goes along
		follow(dt, f)
		_due_clip = ""
		if _snare:
			_snare.visible = false
		return
	var speed := follow(dt, f)
	_speed = lerpf(_speed, speed.length(), 1 - exp(-10 * dt))
	var goal := u.target
	var away := INF
	if goal:
		var at := stage.field.at(goal.x, goal.y)
		want = atan2(at.x - spot.x, at.z - spot.z)
		away = MatchSim.dist(u, goal)
	elif _speed > 0.08:
		want = atan2(speed.x, speed.z)
	meet()
	if model.travel == "bats":
		_far = _far + dt if _speed > 0.2 and away > 85 and u.spawn <= 0 and not busy() else 0.0
		if _far > 0.25:
			_set_bats(true)
		elif bats and (away < 70 or _speed < 0.1 or u.atk):
			_set_bats(false)
			play("idle", 0.02)
	if u.atk and (_atk != u.atk or u.t < _tick):
		_swing()
	_atk = u.atk
	_tick = u.t
	if not u.atk and u.stun > 0:
		_due_clip = ""
	if _due_clip:
		_due_in -= dt
		if _due_in <= 0:
			play(_due_clip, 0.09, _due_speed)
			_due_clip = ""
	if not busy() and not bats:
		if _speed > 0.1:
			play("walk", 0.15, clampf(_speed / model.pace, 0.5, 1.8))
		else:
			play("guard" if model.moves.has("guard") and met and goal else "idle", 0.2)
	if _speed > 0.15 and not bats and not lift:
		_footsteps(dt)
	shimmer(dt)


func _footsteps(dt: float) -> void:
	if model.heavy:
		_dust -= dt
		if _dust < 0:
			_dust = 0.5
			stage.fx.dust(spot, 4)
	elif model.step == "leaves":
		if randf() < dt * 7:
			stage.fx.spark(spot + Vector3(0, 0.05, 0), Fx.LEAF, ([Color("8fbf58"), Color("c8e08a")] as Array[Color]).pick_random(), 0.1, 0.9,
				Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.7), randf_range(-0.4, 0.4)), 0, 1, 0, 6)
	elif randf() < dt * 4:
		stage.fx.dust(spot, 1, 0.7)


## What happens at certain moments of a move
func _cues(before: float) -> void:
	if _clip == "ready" and busy():
		_greeting(before)
	elif _clip == "fall" and before < model.thud and _t >= model.thud:
		stage.fx.dust(spot, 12, 1.3)
		stage.sound("thud")
		if model.heavy:
			stage.fx.jolt(0.03)
	elif model.on_ground.has(_clip):
		for h in _hits:
			if before < h and _t >= h:
				_hit_ground()
	if model.flare and striking():
		for h in _hits:
			if before < h - 0.03 and _t >= h - 0.03:
				_flare()


## The club meets the ground; what a hit does to somebody is shown by the one who is hit
func _hit_ground() -> void:
	var g := _tip(1)
	g.y = stage.field.height(g.x, g.z)
	stage.fx.crack(g, 1.5, 0.25, 2.4)
	stage.fx.ring(g, 0.5, 5, 0.4, Color("f3dfb2"))
	stage.fx.dust(g, 16, 1.6)
	stage.fx.burst(g + Vector3(0, 0.05, 0), 10, 2.6, Fx.PUFF, [Color("a88a63"), Color("8a6e50"), Color("cbb288")], 0.09, 0.8, 0, 0.4, 6, 1, g.y)
	stage.fx.jolt(0.035)
	stage.sound("slam")


func _greeting(before: float) -> void:
	var fx := stage.fx
	match model.greet:
		"shield":
			for h in _hits:
				if before < h and _t >= h:
					var p := bone(_shield)
					fx.spark(p, Fx.STAR, Color("fff3c4"), 0.5, 0.14, Vector3.ZERO, 1)
					fx.spark(p, Fx.RING, Color("ffe3a0"), 0.12, 0.3, Vector3.ZERO, 3)
					stage.sound("block")
					fx.burst(p, 8, 2, Fx.STAR, [Color("fff3c4"), Color("ffb84d")], 0.07, 0.4, 0, 1, 5)
		"roar":
			_roar -= _t - before
			if _t > _hits[0] and _t < _hits[0] + 0.6 and _roar <= 0:
				_roar = 0.13
				fx.ring(bone(_head) + Vector3(0, 0.08, 0), 0.15, 3.4, 0.36, Color("fff0c8"), true)
				fx.jolt(0.012)
				fx.dust(spot, 3, 1.1)
		"leaves":
			if _cue == 0 or _cue == 1 and _t > 0.45:
				for i in 14 - _cue * 4:
					fx.circle(spot + Vector3(0, randf_range(0.05, 0.3), 0), randf_range(0.25, 0.45), Fx.LEAF,
						([Color("8fbf58"), Color("c8e08a"), Color("e3c65c")] as Array[Color]).pick_random(), randf_range(0.08, 0.14), randf_range(0.8, 1.3),
						randf_range(5, 8), randf_range(0.4, 0.9), randf_range(0, 0.12))
				_cue += 1
		"mist":
			if _cue == 0 and _t > (_hits[0] if _hits else 0.1):
				_cue = 1
				fx.burst(mid(), 10, 1.6, Fx.PUFF, [Color("7c2f45"), Color("3a2336")], 0.2, 0.5, 0.5, 3, 0, 0.7)
				fx.ring(spot, 0.4, 3, 0.4, Color("d8405a"))


func _place(dt: float) -> void:
	var lunge := 0.0
	if striking() and model.lunges:
		lunge = sin(PI * clampf(_t / (_hits[0] * 2), 0, 1)) * 0.13
	var around := sin(stage.now * 0.9 + _side) * 0.09 if u and u.target else 0.0
	_face += angle_difference(_face, want) * (1 - exp(-10 * dt))
	var s := sin(_face)
	var c := cos(_face)
	var x := spot.x + off.x + s * lunge + c * around
	var z := spot.z + off.z + c * lunge - s * around
	spot.y = lerpf(spot.y, stage.field.height(x, z), 1 - exp(-12 * dt))
	var grow := 1.0
	if u and age < 1.05:
		var rise := clampf((age - 0.55) / 0.45, 0, 1)
		grow = maxf(0.001, 1 + sin(rise * PI) * 0.16 - (1 - ease_(rise)))
	grow = maxf(0.001, grow * (1 - ease_(swallowed)))
	var sink := maxf(0, dead - 1.4) * 0.25
	if lift: # he falls out of the sky, and hangs on the wind while he lives
		lift = model.lift * (1 - minf(1, dead / maxf(0.1, model.thud)) ** 2) + (0.0 if dead else sin(stage.now * 1.3 + _side) * 0.06)
		lift *= 1 - 0.92 * pulled
	position = Vector3(x, spot.y + lift - sink + up_in_air(), z)
	var stand := Basis(Vector3.UP, _face)
	if lean.length_squared() > 0.00001 and not dead:
		stand = Basis(Vector3(lean.y, 0, -lean.x).normalized(), lean.length()) * stand
	basis = stand.scaled_local(size * Vector3(0.35 + 0.65 * grow, grow, 0.35 + 0.65 * grow))
	if not bats and not waits():
		_root.visible = grow > 0.01
	var wide := 0.78 * size * minf(1, grow) * clampf(1 - dead, 0, 1)
	_disc.visible = wide > 0.01
	_disc.position = spot + Vector3(off.x, 0.012, off.z)
	_disc.scale = Vector3.ONE * maxf(wide, 0.01)
	if bats:
		_flock.position = spot
		_flock.rotation.y = want
	for m in _meshes:
		m.set_instance_shader_parameter("flash", shine)
		m.set_instance_shader_parameter("hurt", stain)
