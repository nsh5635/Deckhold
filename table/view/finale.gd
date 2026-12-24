class_name Finale
extends RefCounted
## What is seen once a match is decided: the last blow in slow motion, then the winners in the middle of the table
## before the castle that fell. The words over it are ui/finale_view.gd.

const TURN := 1.9 ## seconds until the picture changes to the winners
const SLOW := 1.2
const S := Shapes.S

var t: float
var _stage: FightView
var _lands: LandsView
var _winner: int
var _fell: bool ## a castle was broken; otherwise the clock decided
var _set: bool
var _next: float
var _smoke: float


func _init(stage: FightView, lands: LandsView) -> void:
	_stage = stage
	_lands = lands
	_winner = stage.game.winner
	_fell = stage.game.why == "deck" and _winner != MatchSim.DRAW
	if _fell:
		var p := lands.deck_top(1 - _winner)
		stage.camera.stage(Vector3(p.x * 0.8, 0.5, p.z * 0.9), 1.02, 0.12 if _winner else -0.12, 5.4, 0.7)
		for i in 6:
			stage.after(i * 0.13, _blast.bind(p))
	else:
		stage.camera.stage(Vector3(0, 0, 0.3), 0.95, 0.0, 9.0, 1.2)
	for f in stage.fighters:
		if not f.u:
			continue
		if f.team == _winner:
			f.cheer()
		elif not _fell and _winner != MatchSim.DRAW:
			stage.after(randf_range(0.3, 1.1), func() -> void:
				if f.u and not _set:
					f.fall(Vector3.ZERO))


func _blast(top: Vector3) -> void:
	var fx := _stage.fx
	var p := (top + Vector3(randf_range(-0.35, 0.35), randf_range(-0.6, 0.1), randf_range(-0.2, 0.35))) / S
	fx.flair.flash(p, Color("ff9a3c"), 1.5, 0.25)
	fx.blow(p, Color("ffb43c"), true)
	fx.burst(p, 18, 2.8, Fx.PUFF, [Color("ff7a2a"), Color("ffc04a"), Color("6b5560")], 0.2, 0.9, 0.5, 1.6)
	fx.burst(p, 9, 3.4, Fx.STAR, [Color("cbb288"), Color("8a6e50")], 0.12, 1.1, 0, 0.4, 7)
	fx.jolt(0.06)


## How much slower the world goes just now
func pace() -> float:
	return 0.45 if t < SLOW else 1.0


func run(dt: float) -> void:
	t += dt
	if _fell:
		_lands.ruin(1 - _winner, clampf((t - 0.45) / 1.3, 0, 1))
		_burn(dt, 0.5 if _set else 1.0)
	if t < TURN:
		return
	if not _set:
		_set = true
		_gather()
	_next -= dt
	if _next < 0:
		_next = _celebrate() if _winner == 0 else _mourn()


## Smoke and fire over the ruin
func _burn(dt: float, k: float) -> void:
	_smoke -= dt
	if _smoke > 0:
		return
	_smoke = 0.05 / k
	var p := (LandsView.DECK_AT[1 - _winner] + Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.3, 0.3))) / S
	_stage.fx.spark(p, Fx.PUFF, [Color("4a3a44"), Color("6b5560"), Color("3a2c38")].pick_random(), 0.3, 2.0, Vector3(0.12, randf_range(0.8, 1.3), 0), 0.5, 0.2, 0, 0, 0.7)
	_stage.fx.spark(p, Fx.PUFF, [Color("ff7a2a"), Color("ffc04a")].pick_random(), 0.16, 0.6, Vector3(0, randf_range(0.8, 1.6), 0), -0.3)


# ---- the winners

## Seen from our side when we won, from the other side when they did: the loser's castle lies behind
func _gather() -> void:
	var back := _winner == 1
	_stage.empty()
	var g := _stage.game
	if not g.lands[3].kind:
		g.lands[3] = Land.new(3, g.table["start"], -1)
	g.lands[3].owner = _winner if _winner < 2 else -1
	_lands.arrange(g.lands, true)
	_lands.clear(g.rules.near(1 if back else 0), 1 if back else 0) # nothing stands before the camera
	var way := PI if back else 0.0
	var teams: Array[int] = [_winner, _winner, _winner]
	if _winner == MatchSim.DRAW:
		teams = [0, 1]
	var crowd: Array[Fighter] = []
	for i in teams.size():
		var card := _hero(teams[i], crowd)
		if card:
			crowd.append(_stage.actor(card, teams[i]))
	crowd.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.size > b.size)
	var spots: Array[Vector2] = [Vector2(0, -26), Vector2(-40, 14), Vector2(40, 18)]
	if crowd.size() == 2:
		spots = [Vector2(-32, 0), Vector2(32, 0)]
	for i in crowd.size():
		_place(crowd[i], spots[i], way)
		crowd[i].perform([["ready", "idle"], ["idle", "ready", "atk1"], ["ready", "atk1", "idle"]][i] if _winner < 2 else ["idle"], false)
	if back:
		var lost: Array[Fighter] = []
		var card := _hero(0, lost)
		if card:
			var f := _stage.actor(card, 0)
			_place(f, Vector2(4, 62), way)
			f.want = way + PI * 0.75
			f.perform(["hit", "fall"], true)
	_stage.camera.stage(Vector3(0, 0.52, 0), 1.24, way - 0.02, 6.4, 0)
	_stage.camera.stage(Vector3(0, 0.50, 0), 1.30, way - 0.24, 5.0, 5.0)
	if _winner == 0:
		_stage.fx.flair.pillar(Vector3.ZERO, Color("ffe08a"), 1.5, 5, 2.4)
		_stage.fx.flair.circle(Vector3(0, 0.12, 0), Color("ffd873"), 3.2, 4, 0.8)
		_stage.fx.ring(Vector3(0, 0.12, 0), 0.6, 5, 0.7, Color("fff3c4"))


func _place(f: Fighter, at: Vector2, way: float) -> void:
	var p := at.rotated(-way)
	f.u.x = 220 + p.x
	f.u.y = 325 + p.y
	f.spot = _stage.field.on(f.u.x, f.u.y)
	f.want = way


## Who still stands comes first, then the others of the deck; only those with a body, and nobody twice
func _hero(team: int, there: Array[Fighter]) -> String:
	var list: Array[String] = []
	for u in _stage.game.units:
		if u.team == team:
			list.append(u.card)
	for h: HandCard in _stage.game.hands[team]:
		list.append(h.card)
	for card in list:
		if _stage.has_body(card) and not there.any(func(f: Fighter) -> bool: return f.card == card):
			return card
	return ""


const PARTY: Array[Color] = [Color("ffd24a"), Color("5fe0b0"), Color("ff7aa0"), Color("7ab8ff"), Color("fff3c4")]

## Fireworks and coloured paper. Returns the seconds until the next
func _celebrate() -> float:
	var fx := _stage.fx
	for i in 5:
		fx.spark(Vector3(randf_range(-1.3, 1.3), 2.9, randf_range(-1, 1.6)), Fx.LEAF, PARTY.pick_random(), randf_range(0.07, 0.12), 3.2, Vector3(randf_range(-0.3, 0.3), randf_range(-0.9, -0.6), 0), 0, 0, 0, randf_range(3, 7))
	if randf() < 0.3:
		var p := Vector3(randf_range(-1.5, 1.5), randf_range(2.0, 3.0), randf_range(-2.6, -1.4))
		var c: Color = PARTY.pick_random()
		fx.flair.flash(p, c, 2.6, 0.4)
		fx.burst(p, 34, 2.7, Fx.STAR, [c, c.lightened(0.5)], 0.16, 1.2, 0, 1.6, 1.6)
	return 0.14


## Ash that sinks, glowing here and there
func _mourn() -> float:
	var z := 1.0 if _winner == 1 else -1.0
	for i in 2:
		_stage.fx.spark(Vector3(randf_range(-1.4, 1.4), 2.6, z * randf_range(-2, 1.5)), Fx.PUFF, [Color("8c8494"), Color("b0a8b8"), Color("ff8a4a")].pick_random(), randf_range(0.03, 0.06), 4.5,
			Vector3(randf_range(0.05, 0.3), -0.5, 0), 0, 0, 0, 0, 0.9)
	return 0.08
