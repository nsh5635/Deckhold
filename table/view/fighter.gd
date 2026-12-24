class_name Fighter
extends Node3D
## Somebody of the rules as he is seen on the table. Actor has a body of his own, Token is a small card.
## The node lies below the world, which is measured in body heights.

var stage: FightView ## what a fighter may ask about: heights, the others, effects
var u: Body ## null once he has fallen
var id: int
var card: String
var team: int
var tint: Color ## of his blows
var size := 1.0
var spot: Vector3
var off: Vector3 ## pushed aside for a moment
var push: Vector3
var want: float ## the way he should look
var age: float
var dead: float
var hold: float ## the short stop at a hit
var met: bool ## has greeted his first foe
var shown_hp: float
var shine: float ## white for a moment after a hit
var gone: bool
var _sparkle: float


func begin(body: Body, where: Vector3) -> void:
	u = body
	id = body.id
	team = body.team
	spot = where
	off = Vector3.ZERO
	push = Vector3.ZERO
	want = 0.0 if team == 1 else PI
	age = 0
	dead = 0
	hold = 0
	met = false
	shine = 0
	gone = false
	shown_hp = body.hp / body.max_hp
	visible = true


func end() -> void:
	visible = false
	u = null
	gone = true


## Taken off the table for good, with all that lies beside him
func leave() -> void:
	queue_free()


func mid(up: float = 0.62) -> Vector3:
	return spot + Vector3(0, up * size, 0)


## Where his arrow leaves
func muzzle() -> Vector3:
	return mid(0.7)


func greet(_foe: Fighter) -> void:
	met = true


func cheer() -> void:
	pass


func wound(share: float, by: Fighter, arrow: bool) -> void:
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if by:
		dir = ((spot - by.spot) * Vector3(1, 0, 1)).normalized()
	var heavy := share > 0.16
	shine = 0.17
	stage.fx.blow(mid(randf_range(0.55, 0.8)) - dir * 0.22, by.tint if by else Color("ffd873"), heavy and not arrow)
	push += dir * (0.5 if arrow else 1.9 if heavy else 1.1) * (0.5 if size > 1.4 else 1.0)
	hold = 0.06 if by and not arrow else 0.0
	if by and not arrow:
		by.hold = 0.09 if heavy else 0.05
	if heavy:
		stage.fx.jolt(0.02)
	stage.fx.dust(spot, 3)
	if by:
		by.enjoy(self)


## He has just hurt somebody
func enjoy(_victim: Fighter) -> void:
	pass


func fall(dir: Vector3) -> void:
	dead = 0.001
	u = null
	hold = 0.1
	push += dir * 1.3


func act(_dt: float, _f: float) -> void:
	pass


## Follows the place the rules give; f = how far between two steps of the rules. Returns how fast he goes
func follow(dt: float, f: float) -> Vector3:
	var goal := stage.field.at(lerpf(stage.was_x.get(id, u.x), u.x, f), lerpf(stage.was_y.get(id, u.y), u.y, f))
	var k := 1 - exp(-13 * dt)
	var step := Vector3((goal.x - spot.x) * k, 0, (goal.z - spot.z) * k)
	spot += step
	return step / maxf(dt, 0.001)


## Two who meet for the first time do not strike at once: each shows who he is
func meet() -> void:
	var goal := u.target
	if met or not goal or goal.is_deck or u.spawn > 0 or u.atk:
		return
	var foe := stage.fighter_of(goal)
	if not foe or MatchSim.dist(u, goal) >= (150 if u.c.ranged else 100):
		return
	greet(foe)
	if not foe.met and not foe.u.atk and foe.u.spawn <= 0:
		foe.greet(self)


func settle(dt: float) -> void:
	push *= exp(-7 * dt)
	off = (off + push * dt) * exp(-3.5 * dt)
	shine *= exp(-14 * dt)


const AURA := {"human": [Color("ffe39a"), Color("fff6d8")], "elf": [Color("a9dd6b"), Color("e3f7b5")],
	"goblin": [Color("ff8a3c"), Color("ffd07a")], "dark": [Color("c0426a"), Color("8c4fc0")]}

## An enchantment shows as sparks of its tribe
func shimmer(dt: float) -> void:
	_sparkle -= dt
	if _sparkle > 0:
		return
	_sparkle = 0.09
	for name_: String in u.auras:
		if u.auras[name_] > stage.game.tick:
			var w := randf() * TAU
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
