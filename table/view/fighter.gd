class_name Fighter
extends Node3D
## Somebody of the rules as he is seen on the table. Actor has a body of his own, Token is a small card.
## The node lies below the world, which is measured in body heights.

const RED := Color("ff2a1c")
const THROW := 30.5 ## speed that carries one body height away before he comes back, see settle
const BEND := 26.0

var stage: FightView ## what a fighter may ask about: heights, the others, effects
var u: Body ## null once he has fallen
var id: int
var card: String
var team: int
var tint: Color ## of his blows
var size := 1.0
var spot: Vector3 ## on the ground, also for who flies
var lift: float ## how high over it he flies
var off: Vector3 ## pushed aside for a moment
var push: Vector3 ## how fast
var lean: Vector2 ## which way he bends, in radians; he swings back
var _sway: Vector2 ## how fast
var want: float ## the way he should look
var age: float
var dead: float
var hold: float ## the short stop at a hit
var met: bool ## has greeted his first foe
var shown_hp: float
var seen_hp: float ## after the last step of the rules
var shine: float ## white for a moment after a hit
var stain: Color ## then the colour of the blow, linear; its alpha says how much is left
var _calm: float ## seconds until the next full flash
var gone: bool
var told: Dictionary[String, float] = {} ## what works on him, see Boons, and when it was last said
var flight: Flight ## while it is still on its way through the sky
var leap: float ## he jumps for joy
var swallowed: float ## 0 to 1: how far he is on his way into the toad
var pulled: float ## 0 to 1: how far a net has pulled him out of the air
var _snare: Snare
var _sigh: float
var _sparkle: float
var _most: float
var _bubble: MeshInstance3D
var _badge: MeshInstance3D ## the picture of an enchantment, over the head
var _badge_of: String


func begin(body: Body, where: Vector3) -> void:
	u = body
	id = body.id
	team = body.team
	spot = where
	off = Vector3.ZERO
	push = Vector3.ZERO
	lean = Vector2.ZERO
	_sway = Vector2.ZERO
	stain = Color(0, 0, 0, 0)
	_calm = 0
	want = 0.0 if team == 1 else PI
	age = 0
	dead = 0
	hold = 0
	met = false
	leap = 0
	swallowed = 0
	pulled = 0
	_sigh = 0
	told.clear()
	shine = 0
	gone = false
	shown_hp = body.hp / body.max_hp
	seen_hp = body.hp
	_most = body.max_hp
	_warded(null)
	_alight()
	visible = true


func end() -> void:
	_alight()
	visible = false
	_warded(null)
	if _snare:
		_snare.visible = false
	u = null
	gone = true


## Taken off the table for good, with all that lies beside him
func leave() -> void:
	_drop_wards()
	if _snare:
		_snare.queue_free()
	queue_free()


func mid(up: float = 0.62) -> Vector3:
	return spot + Vector3(0, up * size + lift, 0)


## Where his arrow leaves
func muzzle() -> Vector3:
	return mid(0.7)


## Where his breath leaves
func mouth() -> Vector3:
	return mid(0.8) + Vector3(sin(want), 0, cos(want)) * size * 0.3


## Stands before his first foe and shows who he is; the rules say how long
func greet(_foe: Fighter) -> void:
	met = true


## A land is taken: he leaps and shouts, wherever he goes
func shout() -> void:
	leap = 1
	var c := Shapes.TEAM[team].lightened(0.35)
	stage.fx.ring(mid(1.0), 0.15, 2.6, 0.45, c, true)
	stage.fx.burst(mid(1.05), 6, 1.4, Fx.STAR, [c, Color("fff3c4")], 0.1, 0.7, 0, 1.6, 2)


## How high he is above the ground
func up_in_air() -> float:
	return absf(sin((1 - leap) * TAU)) * 0.2 * size if leap > 0 else 0.0


func cheer() -> void:
	pass


## A blow lands. how: a kind of data/blows.json; from: where it came from, INF: nowhere
func wound(share: float, by: Fighter, how: String, from: Vector3 = Vector3.INF) -> void:
	var kind := Blows.kind(how)
	var weight := Blows.weight(share)
	var near := by != null and how not in ["arrow", "magic", "breath"]
	if by:
		from = by.spot
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() if from == Vector3.INF else ((spot - from) * Vector3(1, 0, 1)).normalized()
	var heavy := weight == Blows.HEAVY
	_light_up(weight, Color(kind["tint"]) if kind.has("tint") else RED)
	var hurt := roundi(share * _most / 10)
	if hurt > 0 and share > (0.012 if stage.fx.flair.calm > 0.9 else 0.03):
		stage.fx.flair.hurt(id + 1, mid(1.05), hurt, Color("ffe27a") if heavy else Color("fff6e4"), (1.35 if heavy else 0.9) * (0.75 if stage.camera.fight else 1.0))
	if kind["sound"]:
		stage.sound("heavy" if heavy and how == "blade" else kind["sound"])
	if how == "wear": # sickness and hot ground only colour him
		return
	if heavy and how != "blade":
		stage.sound("weight")
	if weight != Blows.SMALL:
		_mark_tribe(dir, heavy)
		stage.fx.dust(spot, 6 if heavy else 3)
	stage.fx.blow(mid(randf_range(0.55, 0.8)) - dir * 0.22, by.tint if by else Color(kind.get("tint", "ffd873")), heavy and near)
	throw(dir, Blows.by_weight("push", weight) * float(kind["push"]), Blows.by_weight("lean", weight))
	hold = Blows.by_weight("stop", weight)
	if near:
		by.hold = maxf(by.hold, hold * 0.8)
		by.recoil(dir, weight)
	if heavy:
		stage.fx.jolt(0.03)
	if by:
		by.enjoy(self)


## White at once, then the colour of the blow. Blows that follow fast do not flicker
func _light_up(weight: int, color: Color) -> void:
	shine = maxf(shine, Blows.by_weight("white", weight) * (1.0 if _calm <= 0 else 0.3))
	if _calm <= 0:
		_calm = Blows.feel("rest")
	stain = Color(color.srgb_to_linear(), maxf(stain.a, Blows.by_weight("red", weight)))


## Thrown back for a moment: far in body heights, lean in radians. The place that the rules give stays
func throw(dir: Vector3, far: float, bend: float) -> void:
	var k := 0.55 if size > 1.4 else 1.0
	push = (push + dir * far * k * THROW).limit_length(Blows.feel("most") * THROW)
	_sway += Vector2(dir.x, dir.z) * bend * k * BEND


## His own weapon throws him back a little when it lands
func recoil(dir: Vector3, weight: int) -> void:
	throw(-dir, Blows.feel("recoil") * (0.4 + 0.6 * weight), 0.05 * weight)


## He has just hurt somebody
func enjoy(_victim: Fighter) -> void:
	pass


func fall(dir: Vector3) -> void:
	dead = 0.001
	u = null
	hold = 0.1
	stage.sound("fall")
	push = dir * 9
	_warded(null)
	if _snare:
		_snare.visible = false
	_let_go()


func act(_dt: float, _f: float) -> void:
	pass


## The round through the sky is over, or cut short
func _alight() -> void:
	if flight:
		flight.clear()
	flight = null


## Follows the place the rules give; f = how far between two steps of the rules. Returns how fast he goes
func follow(dt: float, f: float) -> Vector3:
	var goal := stage.field.at(lerpf(stage.was_x.get(id, u.x), u.x, f), lerpf(stage.was_y.get(id, u.y), u.y, f))
	var k := 1 - exp(-13 * dt)
	var step := Vector3((goal.x - spot.x) * k, 0, (goal.z - spot.z) * k)
	spot += step
	return step / maxf(dt, 0.001)


## The rules let him stand before his first foe
func meet() -> void:
	if u.greeted and not met:
		greet(stage.fighter_of(u.whom))


func settle(dt: float) -> void:
	_calm -= dt
	leap = maxf(0, leap - dt * 1.1)
	shine *= exp(-22 * dt)
	if hold > 0: # he stands still, all white, before he is thrown
		dt *= 0.12
	stain.a *= exp(-5 * dt)
	while dt > 0: # the same on slow phones
		var step := minf(dt, 1 / 60.0)
		dt -= step
		push *= exp(-16 * step)
		off += push * step
		if not dead:
			off *= exp(-7 * step)
		_sway += (lean * -260 - _sway * 12) * step
		lean = (lean + _sway * step).limit_length(0.7)


## What flies out of somebody who is hit, after his own people
func _mark_tribe(dir: Vector3, heavy: bool) -> void:
	var p := mid(0.6)
	var n := 9 if heavy else 5
	match stage.rules.cards[card].tribe:
		"human": # steel
			stage.fx.burst(p, n, 2.6, Fx.STAR, [Color("fff6d0"), Color("ffc858")], 0.08, 0.45, 0, 1, 6)
		"elf":
			stage.fx.burst(p, n, 1.7, Fx.LEAF, [Color("a9dd6b"), Color("e3f7b5"), Color("ffd6e4")], 0.12, 0.9, 0, 1.2, 1.4)
		"goblin":
			stage.fx.burst(p, n, 2.0, Fx.PUFF, [Color("a6d23c"), Color("6f9a24")], 0.09, 0.5, 0, 1, 5)
		"dark":
			stage.fx.burst(p, n, 1.3, Fx.PUFF, [Color("7c3fd0"), Color("c0305a"), Color("2a1638")], 0.2, 0.7, 0.3, 2.4, -0.8, 0.8)
	stage.fx.spark(p + dir * 0.2, Fx.RING, tint.lightened(0.4), 0.1, 0.26, Vector3.ZERO, 3)


## His light rises when he falls
func _let_go() -> void:
	var c: Color = Shapes.TRIBE_LIGHT[stage.rules.cards[card].tribe]
	stage.fx.flair.flash(mid(), c, 2.2 * size, 0.35)
	stage.fx.flair.circle(spot, Shapes.TEAM[team], 1.5 * size, 0.9, 3)
	for i in 14:
		stage.fx.circle(spot + Vector3(0, 0.1 + i * 0.03, 0), 0.12 + 0.02 * i, Fx.STAR if i % 2 else Fx.PUFF, c if i % 3 else Color("ffffff"), 0.11, 1.1 + i * 0.03, 4, 1.1, 0.15)


const SHIELDS := {"ward": Color("ffd873"), "nullify": Color("8fb4ff"), "steady": Color("bcd4f0"), "thorns": Color("b46cff"), "breath": Color("ff8fa0"), "undying": Color("8dffb0")}

func _drop_wards() -> void:
	for n: Node3D in [_bubble, _badge]:
		if n:
			n.queue_free()
	_bubble = null
	_badge = null


## A shield round him and the sign of his enchantment, for as long as it lasts
func _warded(b: Body) -> void:
	var name_ := ""
	if b:
		for a: String in b.auras:
			if b.auras[a] > stage.game.tick:
				name_ = a
	if not name_:
		if _badge:
			_badge.visible = false
			_bubble.visible = false
		_badge_of = ""
		return
	if not _badge:
		var ball := SphereMesh.new()
		ball.radius = 0.52
		ball.height = 1.24
		ball.radial_segments = 24
		ball.rings = 12
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://shaders/bubble.gdshader")
		glass.render_priority = 3
		_bubble = Shapes.node(ball, glass, stage.world, false)
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/badge.gdshader")
		look.render_priority = 10
		_badge = Shapes.node(QuadMesh.new(), look, stage.world, false)
	if name_ != _badge_of:
		_badge_of = name_
		(_badge.material_override as ShaderMaterial).set_shader_parameter("picture", CardFaces.picture(name_))
	var tall := size * (1.0 + 0.05 * sin(stage.now * 5))
	_bubble.visible = SHIELDS.has(name_)
	if _bubble.visible:
		(_bubble.material_override as ShaderMaterial).set_shader_parameter("tint", SHIELDS[name_])
		_bubble.position = mid(0.52) + off
		_bubble.scale = Vector3.ONE * tall
	_badge.visible = age > 1
	_badge.position = mid(1.32 if stage.camera.fight else 1.45) + off
	_badge.basis = stage.camera.basis.scaled(Vector3.ONE * (0.36 + 0.02 * sin(stage.now * 4)) * (0.45 if stage.camera.fight else 1.0))


const AURA := {"human": [Color("ffe39a"), Color("fff6d8")], "elf": [Color("a9dd6b"), Color("e3f7b5")],
	"goblin": [Color("ff8a3c"), Color("ffd07a")], "dark": [Color("c0426a"), Color("8c4fc0")]}

## What the heroes did to him: a net, a web, sleep, a sickness, a sharper blade
func _plight(dt: float) -> void:
	var tick := stage.game.tick
	var net := u.netted > tick
	var web := not net and u.webbed > tick and u.rooted > tick
	pulled = move_toward(pulled, 1.0 if net else 0.0, dt * (5 if net else 1.6))
	if (net or web) and not _snare:
		_snare = Snare.new()
		stage.world.add_child(_snare)
	if _snare:
		_snare.run(dt, (net or web) and swallowed <= 0, web, spot + off + Vector3(0, lift, 0), size)
	_sigh -= dt
	if _sigh > 0:
		return
	_sigh = 0.16
	if u.asleep > tick:
		_sigh = 0.5
		stage.fx.flair.number(mid(1.15), "Z" if randf() < 0.5 else "z", Color("c9b8ff"), 0.8)
		stage.fx.circle(mid(0.9), 0.25 * size, Fx.STAR, Color("b9a6ff"), 0.1, 1.2, 0.8, 0.15, 0)
	if u.blighted > tick:
		stage.fx.spark(mid(randf_range(0.2, 0.9)) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) * size, Fx.PUFF,
			([Color("8fae2e"), Color("5b6f22"), Color("b7d24a")] as Array[Color]).pick_random(), randf_range(0.12, 0.22), 0.7, Vector3(0, 0.45, 0), 0.25, 1, 0, 2, 0.6)
	if u.edge > 0 and randf() < 0.35 + u.edge * 0.003:
		stage.fx.spark(muzzle() + Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.2), randf_range(-0.12, 0.12)) * size, Fx.STAR,
			Color("ff5a3c") if u.c.fury else Color("ffb84d"), 0.1, 0.4, Vector3(0, 0.6, 0), 0, 1, 0, 4)
	if u.copy:
		stain = Color(Color("9a5cff").srgb_to_linear(), maxf(stain.a, 0.3))
		if randf() < 0.5:
			stage.fx.spark(mid(randf_range(0.1, 1.0)) + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25)) * size, Fx.STAR, Color("d9c8ff"), 0.08, 0.6, Vector3(0, 0.3, 0), 0, 1, 0, 3)


## On his way into the mouth of the toad, or out of it
func _go_in(dt: float) -> void:
	swallowed = move_toward(swallowed, 1.0 if u and u.inside else 0.0, dt * (4.5 if u and u.inside else 6.0))


## An enchantment shows as sparks of its tribe
func shimmer(dt: float) -> void:
	_warded(u)
	_plight(dt)
	_sparkle -= dt
	if _sparkle > 0:
		return
	_sparkle = 0.09
	for name_: String in u.auras:
		if u.auras[name_] > stage.game.tick:
			var w := randf() * TAU
			if name_ in ["flame", "rage", "bomb"]: # he burns
				for i in 2:
					stage.fx.spark(mid(randf_range(0.2, 1.0)) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) * size, Fx.PUFF,
						([Color("ff7a2a"), Color("ffc04a"), Color("e8431e")] as Array[Color]).pick_random(), randf_range(0.1, 0.2), 0.45, Vector3(0, randf_range(0.8, 1.6), 0), -0.25)
			stage.fx.spark(spot + Vector3(cos(w), 0, sin(w)) * 0.34 * size + Vector3(0, 0.05, 0), [Fx.PUFF, Fx.STAR].pick_random(),
				(AURA[stage.rules.cards[name_].tribe] as Array).pick_random(), randf_range(0.07, 0.15), 0.9, Vector3(0, randf_range(0.6, 1.1), 0), 0, 0.4, 0, 3)
			return


func vanish(n: int, wide: float) -> void:
	for i in n:
		stage.fx.spark(spot + Vector3(randf_range(-wide, wide), 0.1, randf_range(-wide, wide)), Fx.STAR,
			([Color("fff0b8"), Color("ffd873"), Shapes.TEAM[team]] as Array[Color]).pick_random(), randf_range(0.06, 0.13), randf_range(0.6, 1.1),
			Vector3(0, randf_range(0.4, 1.2), 0), 0, 0.6, 0, 4)
	end()


static func ease_(t: float) -> float:
	return smoothstep(0, 1, t)
