class_name Finale
extends RefCounted
## What the table shows once a match is decided: the last blow in slow motion and the castle that falls.
## After TURN the pictures of ui/last_scene.gd take over.

const TURN := 1.9 ## seconds until the picture changes
const SLOW := 1.2
const S := Shapes.S

var t: float
var _stage: FightView
var _lands: LandsView
var _winner: int
var _fell: bool ## a castle was broken; otherwise the clock decided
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
				if f.u:
					f.fall(Vector3.ZERO))


func _blast(top: Vector3) -> void:
	var fx := _stage.fx
	var p := (top + Vector3(randf_range(-0.35, 0.35), randf_range(-0.6, 0.1), randf_range(-0.2, 0.35))) / S
	fx.flair.flash(p, Color("ff9a3c"), 1.5, 0.25)
	fx.blow(p, Color("ffb43c"), true)
	fx.burst(p, 18, 2.8, Fx.PUFF, [Color("ff7a2a"), Color("ffc04a"), Color("6b5560")], 0.2, 0.9, 0.5, 1.6)
	fx.burst(p, 9, 3.4, Fx.STAR, [Color("cbb288"), Color("8a6e50")], 0.12, 1.1, 0, 0.4, 7)
	fx.jolt(0.06)
	_stage.sound("boom")


## How much slower the world goes just now
func pace() -> float:
	return 0.45 if t < SLOW else 1.0


func run(dt: float) -> void:
	t += dt
	if _fell:
		_lands.ruin(1 - _winner, clampf((t - 0.45) / 1.3, 0, 1))
		_burn(dt)


## Smoke and fire over the ruin
func _burn(dt: float) -> void:
	_smoke -= dt
	if _smoke > 0:
		return
	_smoke = 0.05
	var p := (LandsView.DECK_AT[1 - _winner] + Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.3, 0.3))) / S
	_stage.fx.spark(p, Fx.PUFF, [Color("4a3a44"), Color("6b5560"), Color("3a2c38")].pick_random(), 0.3, 2.0, Vector3(0.12, randf_range(0.8, 1.3), 0), 0.5, 0.2, 0, 0, 0.7)
	_stage.fx.spark(p, Fx.PUFF, [Color("ff7a2a"), Color("ffc04a")].pick_random(), 0.16, 0.6, Vector3(0, randf_range(0.8, 1.6), 0), -0.3)
