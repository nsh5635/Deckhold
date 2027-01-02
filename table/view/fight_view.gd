class_name FightView
extends Node3D
## Runs a match and shows it: the rules go twenty steps a second, everything here only draws what they say.

signal told(event: Dictionary) ## what the words on the screen may want to mention
signal finished ## the match is decided and the last scene begins

const SEARCH := 0.15 ## seconds between two searches for the hottest place
const S := Shapes.S
const STEP := 1.0 / Rules.TPS
const BARS := 64
const LEVEL_AFTER := 0.45 ## seconds from the coming of an opponent to the sign of its level

class Slip: ## a card on its way from the hand to the table
	var node: MeshInstance3D
	var look: ShaderMaterial
	var t: float = 9
	var team: int
	var to: Vector3
	var done: bool
	var from: Vector3
	var card: String
	var home: bool ## from the middle land to the hand

class Before: ## a unit just before a step of the rules
	var u: Body
	var hp: float
	var tick: int
	var due: Body ## whom its blow is about to reach
	var due_hp: float
	var ranged: bool

const FIRST_CARD: Array[float] = [0.0, 0.5, 0.7, 1.0] ## seconds that the large card of each grade has for itself (ui/entrance.gd)
var rules: Rules
var field := Field.new()
var faces: CardFaces
var camera: CameraRig
var fx := Fx.new()
var _magic: MagicShow
var _wide_until: float ## magic works on the whole table: until then nothing is seen from nearby
var world := Node3D.new() ## measured in body heights
var game: MatchSim
var playing := false ## a person holds the jade cards; otherwise two computer players
var pace := 1.0
var now: float
var was_x: Dictionary[int, float] = {}
var was_y: Dictionary[int, float] = {}
var fighters: Array[Fighter] = []
var finale: Finale ## from the moment a match with a person is decided
var heard := false ## no page lies over the table, so its sounds may be heard
var held_card: String ## a card in the person's hand that is being placed
var held_at := Vector2.INF ## points of the rules
var held_ok: bool
var still := false ## a finger is on the table or on a card: the eye must not move by itself
var tempo := 1.0 ## everything in a match goes so fast, the clock too
var zooms := true ## great skills are looked at from nearby
var teaches := false: ## one of the first matches: our castle cannot fall, and the eye stands still
	set(on):
		teaches = on
		camera.fixed = on
var foe_stands := false ## and theirs waits for the last step
var foe_waits := false ## and the other side waits until its lesson begins

var _lands: LandsView
var _props := TableProps.new()
var _reveals_until := -99.0
var _held_until := -99.0 ## a dragon is in the sky: the rules wait for both sides
var _bodies: Dictionary[String, Dictionary] = {} ## what the unit folders say
var _models: Dictionary[String, UnitModel] = {} ## of this match only, a phone cannot hold them all
var _spare: Dictionary[String, Array] = {}
var _by_id: Dictionary[int, Fighter] = {}
var _brains: Array[Bot] = []
var why := Why.new() ## what could have been done better
var _close: Close ## only in the arena
var _evener: Evener ## none when two computers play
var _acc: float
var _over: float
var _later: Array = [] ## [seconds, what to do]
var _slips: Array[Slip] = []
var _bars := MultiMesh.new()
var _deck_hp: Array[float] = [1.0, 1.0]
var _deck_was: Array[float] = [0.0, 0.0]
var _aim: MeshInstance3D
var _home: MeshInstance3D
var _air: float
var _word_at: float ## when the effects on the units are looked at again
var _words: Array[Array] = [] ## the last words over units: when, where and which
var _traps: Dictionary[int, BearTrap] = {}
var _levels_told: Dictionary[String, float] = {} ## when the level of a card of the opponent was last shown
var _hot: Fighter
var _search: float ## seconds until the hottest place is looked for again
var _looked := -99.0 ## when the eye went near last
var _joined: Array[Dictionary] = [{}, {}] ## how strongly each people is bound together, for either side


func _init(with: Rules, card_faces: CardFaces, rig: CameraRig) -> void:
	rules = with
	faces = card_faces
	camera = rig


func _ready() -> void:
	add_child(_props)
	_lands = LandsView.new(field, rules)
	add_child(_lands)
	world.scale = Vector3.ONE * S
	add_child(world)
	add_child(fx)
	_magic = MagicShow.new(self)
	add_child(_magic)
	_bodies = UnitLibrary.read_all()
	_make_slips()
	_make_bars()
	_aim = _make_ring(Color("a8ffd8"))
	_home = _make_ring(Color("d8ffef"))
	_home.scale = Vector3.ONE * 1.36


func eye() -> Vector3:
	return camera.position


## A sound of the table
func sound(what: String) -> void:
	if heard:
		Sound.play(what)


# ---- a match

## deck, levels: the player's cards; castle: whose castle is ours, and how far it has grown
func start(foe: Foe, deck: Array, castle: String = "", levels: Dictionary = {}, seed_: int = randi(), castle_level: int = 1) -> void:
	_clear()
	playing = true
	_cast([deck, foe.deck])
	_spread(foe.map)
	game = MatchSim.new(rules, foe.table, seed_, [deck, foe.deck])
	if foe.ours:
		game.lands[1] = Land.new(1, foe.ours, 0)
	if foe.laid:
		game.lands[5] = Land.new(5, foe.laid, 1)
	game.levels = [levels, foe.levels]
	game.fortify(0, Castles.strong(castle_level))
	game.fortify(1, Castles.strong(foe.castle_level))
	_evener = Evener.new(game, foe.skill) if not foe.close else null
	why = Why.new()
	_close = Close.new(game, foe.skill, foe.close, foe.close["until"]) if foe.close else null
	_brains = [Bot.new(game, 1, foe.skill)]
	auto = auto # goes on from match to match
	_lands.build([castle, foe.tribe])
	_lands.arrange(game.lands, true)


## The lands of the next match, and the eye as near as they allow
func _spread(map: String) -> void:
	rules.spread(map)
	_lands.spread()
	_home.position = _lands.castle_at(0) + Vector3(0, 0.5, -0.05)
	camera.measure(rules.map)


## Where the middle of a castle is
func castle_at(team: int) -> Vector3:
	return _lands.castle_at(team)


## The computer plays the person's cards too, until it is switched off
var auto := false:
	set(on):
		auto = on
		if not playing:
			return
		if _brains.size() > 1:
			_brains.pop_back()
		if on:
			_brains.append(Bot.new(game, 0, {"pause": 45, "guard": true, "front": true, "rush": true}))


## Two computer players on five lands, to look at
func demo(seed_: int = randi()) -> void:
	_clear()
	playing = false
	var mine: Array = ["mace_knight", "elf_archer", "mace_knight", "elf_archer", "firestorm", "ward", "banner", "renew"]
	var theirs: Array = ["bone_ogre", "vampire", "vampire", "bone_ogre", "firestorm", "rage", "leech", "undying"]
	_cast([mine, theirs])
	_spread(Rules.USUAL)
	game = MatchSim.new(rules, rules.tables[0], seed_, [mine, theirs])
	for n in range(1, 6):
		game.lands[n] = Land.new(n, Field.KINDS[n - 1], 0 if n < 3 else 1 if n > 3 else -1)
	game.linked_at = 1
	_lands.build(["", "dark"])
	game.mana = [8.0, 8.0]
	for team in 2:
		_brains.append(Bot.new(game, team, {"pause": 50, "guard": true, "front": true, "rush": true}))
	_lands.arrange(game.lands, true)


func _clear() -> void:
	for f in fighters:
		_rest(f)
	fighters.clear()
	_by_id.clear()
	_brains.clear()
	_evener = null
	_close = null
	_later.clear()
	_words.clear()
	_levels_told.clear()
	for id: int in _traps:
		_traps[id].queue_free()
	_traps.clear()
	fx.clear()
	_magic.clear()
	for s in _slips:
		s.t = 9
		s.node.visible = false
	if game:
		game.close()
	_acc = 0
	_over = 0
	finale = null
	camera.staged = false
	_deck_hp = [1.0, 1.0]
	_deck_was = [0.0, 0.0]
	was_x.clear()
	was_y.clear()
	held_card = ""
	teaches = false
	foe_stands = false
	foe_waits = false
	_looked = -99
	_joined = [{}, {}]
	_reveals_until = -99
	_held_until = -99
	_props.hush()
	camera.stop_dash()


func _rest(f: Fighter) -> void:
	if not f.gone:
		f.end()
	_spare.get_or_add(f.card, []).append(f)


## Loads the characters of both decks and lets go of those that are not in this match
func _cast(decks: Array) -> void:
	var wanted := {}
	for deck: Array in decks:
		for card: String in deck:
			if _bodies.has(card):
				wanted[card] = true
			var c := rules.cards[card]
			var others := ["zombie" if card == "land_graveyard" else c.heir, c.calls] # who comes without being in the deck
			for a in c.attacks:
				others.append(a.raises)
			for other: String in others:
				if _bodies.has(other):
					wanted[other] = true
	for card: String in _spare.keys():
		if not wanted.has(card):
			for f: Fighter in _spare[card]:
				f.leave()
			_spare.erase(card)
	for card: String in _models.keys():
		if not wanted.has(card):
			_models.erase(card)
	for card: String in wanted:
		if not _models.has(card):
			var m := UnitModel.open(card, _bodies[card])
			if m:
				m.lunges = not rules.cards[card].ranged
				_models[card] = m


func fighter_of(u: Body) -> Fighter:
	if not u or u.is_deck:
		return null
	var f: Fighter = _by_id.get(u.id)
	return f if f and f.u else null


func _enter(u: Body) -> void:
	var spare: Array = _spare.get(u.card, [])
	var f: Fighter = spare.pop_back() if spare else null
	if not f:
		f = Actor.new(self, _models[u.card]) if _models.has(u.card) else Token.new(self, u.card)
		world.add_child(f)
	f.begin(u, field.on(u.x, u.y))
	fighters.append(f)
	_by_id[u.id] = f
	if u.team == 1 and playing:
		_tell_level(f)


## How far the opponent's card has grown, over the first of those who come together
func _tell_level(f: Fighter) -> void:
	var level := int(game.levels[1].get(f.card, 1))
	if level < 2 or now - _levels_told.get(f.card, -9.0) < 1:
		return
	_levels_told[f.card] = now
	after(LEVEL_AFTER, func() -> void:
		if f.u and not camera.staged:
			fx.flair.number(f.mid(1.5), "Lv %d" % level, Color("ffd97a"), 0.95))


func after(t: float, what: Callable) -> void:
	_later.append([t, what])


func step() -> void:
	var was: Array[Before] = []
	was_x.clear()
	was_y.clear()
	for u in game.units:
		was_x[u.id] = u.x
		was_y[u.id] = u.y
		var b := Before.new()
		b.u = u
		var f: Fighter = _by_id.get(u.id)
		b.hp = f.seen_hp if f else u.hp # a spell of the person comes between two steps
		b.tick = game.tick
		b.ranged = u.c.ranged
		if u.atk and u.stun <= 0 and u.atk.hits.any(func(h: AttackDef.Hit) -> bool: return h.tick == u.t or h.tick == u.t + 1):
			b.due = u.target
			b.due_hp = u.target.hp if u.target else 0.0
		was.append(b)
	var may := not _close or _close.before()
	for i in _brains.size():
		if not (i == 0 and (foe_waits or not may)):
			_brains[i].think()
	if _evener:
		_evener.run()
	game.step()
	if _close:
		_close.after()
	why.look(game)
	for team in 2:
		if [teaches, foe_stands][team]:
			game.decks[team].hp = maxf(game.decks[team].hp, game.decks[team].max_hp * [0.35, 0.8][team])
	_bind()
	for u in game.units:
		if not _by_id.has(u.id):
			_enter(u)
	for b in was:
		_feel(b)
	for b in was: # who strikes a castle feels it too
		if b.due and b.due.is_deck and b.due.hp < b.due_hp and not b.ranged and fighter_of(b.u):
			fighter_of(b.u).recoil(Vector3(0, 0, -1 if b.u.team == 0 else 1), Blows.PLAIN)
	for e in game.events:
		_show(e)
	game.events.clear()


## A people whose fighters have just come together: light on each of them, and a word for the screen
func _bind() -> void:
	for team in 2:
		for tribe: String in rules.tribes:
			var level := game.level(team, tribe)
			if level > _joined[team].get(tribe, 0) and playing:
				told.emit({"type": "bond", "team": team, "tribe": tribe, "level": level})
				if team == 0:
					sound("bond")
				for f in fighters:
					if f.u and f.team == team and f.u.c.tribe == tribe:
						fx.flair.circle(f.spot, Shapes.TRIBE_LIGHT[tribe], 1.9, 1.5, 2.2)
						fx.flair.pillar(f.spot, Shapes.TRIBE_LIGHT[tribe], 0.42, 3.2, 1.1)
						fx.burst(f.mid(0.4), 10, 1.3, Fx.STAR, [Shapes.TRIBE_LIGHT[tribe], Color.WHITE], 0.11, 0.9, 0, 2)
			_joined[team][tribe] = level


## The next great skill is looked at from nearby, however short ago the last one was
func look_again() -> void:
	_looked = -99


## Now and then a great skill is seen from nearby, for a moment and a little slower
func _look_near(card: String, x: float, y: float) -> void:
	if not playing or not zooms or still or held_card or finale or now < _wide_until or now - _looked < 11 or Packs.grade_of(card) < 2:
		return
	_looked = now
	camera.dash(field.on(x, y) * S + Vector3(0, 0.35, 0))
	sound("focus")


## What a step did to one unit: a hit, or the end
func _feel(b: Before) -> void:
	var f := fighter_of(b.u)
	var lost := b.hp - b.u.hp
	if not f:
		return
	f.seen_hp = b.u.hp
	var struck := b.u.hit_tick >= b.tick
	var who := _by_id.get(b.u.hit_by) as Fighter if struck else null
	var how := _how(b.u, who) if struck else ""
	var late: float = {"arrow": 0.16, "magic": 0.16, "blast": 0.36, "breath": 0.2}.get(how, 0.0)
	var from := Vector3.INF
	if how == "arrow" and not who: # from the castle
		late = 0.24
		from = _lands.deck_top(1 - b.u.team) / S
	elif how == "blast":
		from = _burst_near(f.spot)
	if struck and lost > b.u.max_hp * 0.004:
		var share := lost / b.u.max_hp
		if late:
			after(late, func() -> void:
				if not f.gone:
					f.wound(share, who if who and not who.gone else null, how, from))
		else:
			f.wound(share, who, how, from)
	if b.u.hp <= 0:
		_by_id.erase(b.u.id)
		if who:
			from = who.spot
		var dir := ((f.spot - from) * Vector3(1, 0, 1)).normalized() if from != Vector3.INF else Vector3.ZERO
		if late:
			f.u = null
			f.dead = 0.001
			after(late + 0.01, func() -> void:
				if not f.gone:
					f.fall(dir))
		else:
			f.fall(dir)


## With what somebody was hurt, as a kind of data/blows.json
func _how(u: Body, who: Fighter) -> String:
	match u.hit_kind:
		"":
			var kind := Blows.weapon(who.card) if who else "blast"
			return "blade" if kind in ["arrow", "magic"] else kind # an archer whose blow goes on to the next one
		"arrow":
			return Blows.weapon(who.card) if who else "arrow"
		"spell":
			var bolt := game.events.any(func(e: Dictionary) -> bool: return e["type"] == "bolt" and e["x"] == u.x and e["y"] == u.y)
			return "bolt" if bolt else "blast"
	return u.hit_kind


## The middle of the fire that has just broken out closest by
func _burst_near(p: Vector3) -> Vector3:
	var best := Vector3.INF
	for e in game.events:
		if e["type"] == "fire":
			var q := field.on(e["x"], e["y"])
			if best == Vector3.INF or q.distance_to(p) < best.distance_to(p):
				best = q
	return best


# ---- what the rules tell

func _show(e: Dictionary) -> void:
	match e["type"]:
		"lay":
			_show_laid(e["n"], e["team"])
		"guard":
			_show_risen(field.on(e["x"], e["y"]))
		"mend":
			sound("heal")
			for i in 8:
				fx.spark(field.on(e["x"], e["y"]) + Vector3(randf_range(-0.25, 0.25), randf_range(0.1, 0.7), randf_range(-0.25, 0.25)), Fx.STAR,
					Color("9dffb0") if i % 2 else Color("e8ffd8"), 0.1, 0.8, Vector3(0, randf_range(0.6, 1.2), 0), 0, 0.6, 0, 2)
		"block":
			sound("block")
			fx.spark(field.on(e["x"], e["y"]) + Vector3(0, 0.5, 0), Fx.RING, Color("e6d6ff"), 0.3, 0.35, Vector3.ZERO, 2)
			_show_wall(e)
		"summon":
			_deal(e["card"], e["team"], e["x"], e["y"], _reveal(e))
		"arrow":
			_show_arrow(e)
		"area":
			var p := field.on(e["x"], e["y"])
			_look_near(e["card"], e["x"], e["y"])
			fx.flair.flash(p + Vector3(0, 0.3, 0), Color("ffcf7a"), 1.5, 0.12)
			fx.crack(p, 2.0, 0.2, 1.6)
			sound("slam")
			fx.ring(p, 0.4, 4.4, 0.4, Color("ffe3a0"))
			fx.dust(p, 10, 1.2)
		"fire":
			if teaches and e.get("team", 1) == 0: # who learns it always sees it from nearby
				camera.dash(field.on(e["x"], e["y"]) * S + Vector3(0, 0.35, 0))
				sound("focus")
			show_fire(field.on(e["x"], e["y"]), e["r"] / 100 / S)
		"breath":
			_show_breath(e)
		"burn":
			fx.breath.blaze(field.on(e["x"], e["y"]), e["r"] / 100 / S, "goblin", e["time"])
		"bolt":
			show_bolt(field.on(e["x"], e["y"]))
		"leap":
			_show_leap(field.on(e["x"], e["y"]) + Vector3(0, 0.45, 0), field.on(e["tx"], e["ty"]) + Vector3(0, 0.45, 0))
		"spring":
			_show_spring(e)
		"casket":
			sound("raise")
			fx.flair.circle(field.on(e["x"], e["y"]), Casket.LIGHT, 1.8, 1.6, -1.4)
			fx.ring(field.on(e["x"], e["y"]), 2.2, -2.6, 0.6, Color("bafbe8"))
		"risen":
			_show_returned(e)
		"sleep", "net", "forge", "star", "gulp", "spit", "trap", "snap", "mirror", "fury":
			_show_gift(e)
		"raise":
			_show_risen(field.on(e["x"], e["y"]))
		"regrow":
			_show_regrown(field.on(e["x"], e["y"]))
		"nest":
			_show_nest(rules.places[e["n"]])
		"capture":
			_show_captured(e["n"], e["team"])
		"draw":
			_draw_card(e["card"], e["team"])
		"aura":
			if not e.has("id"): # those of magic come with it
				show_blessing(field.on(e["x"], e["y"]), Color("ffd873"))
				sound("bless")
		"cast":
			_wide_until = now + rules.cast / float(Rules.TPS) + 1.8
			camera.stop_dash()
		"magic":
			_magic.play(rules.cards[e["card"]], e["hit"])
		"rush", "overtime":
			_props.blow(e["type"] == "overtime")
	if playing:
		told.emit(e)


func _show_laid(n: int, team: int) -> void:
	_lands.arrange(game.lands)
	var p := rules.places[n]
	after(0.32, func() -> void:
		sound("lay")
		fx.ring(field.on(p.x, p.y), 1, 4.4, 0.6, Color("fff3c4") if team < 0 else Shapes.TEAM[team])
		for i in 18:
			fx.dust(field.on(p.x + randf_range(-100, 100), p.y + (72 if i % 2 else -72)), 1)
		fx.jolt(0.02))


func _show_arrow(e: Dictionary) -> void:
	var to := field.on(e["tx"], e["ty"]) + Vector3(0, 0.65, 0)
	var by := int(e["by"])
	var shooter: Fighter = _by_id.get(by)
	if by >= 0:
		sound("chain" if by == 0 else "magic" if shooter and Blows.weapon(shooter.card) == "magic" else "bow")
	if shooter:
		shooter.recoil((to - shooter.spot).normalized() * Vector3(1, 0, 1), Blows.SMALL)
	if by < 0:
		_show_castle_shot(e["team"], to)
	elif by == 0: # the hook
		fx.shoot(field.on(e["x"], e["y"]) + Vector3(0, 0.4, 0), to, 0.2, [Color("d8d8e0"), Color.WHITE], 0.02)
	else:
		var f: Fighter = _by_id.get(by)
		if f is Actor and (f as Actor).model.shot == "souls":
			_show_souls(f, to)
		elif f is Actor and SHOTS.has((f as Actor).model.shot):
			_show_shot(f, to, SHOTS[(f as Actor).model.shot])
		elif f is Actor:
			fx.flair.flash(f.muzzle(), f.tint.lightened(0.4), 0.9, 0.16)
			fx.shoot(f.muzzle(), to, 0.17, [f.tint.lightened(0.5), f.tint.lightened(0.2)], 0.03, (f as Actor).model.step == "leaves")
			fx.spark(f.muzzle(), Fx.RING, f.tint.lightened(0.6), 0.1, 0.2, Vector3.ZERO, 2.4)
		elif f:
			fx.shoot(f.muzzle(), to, 0.2, [f.tint, Color("fff3c4")], 0.06)


## Every people shoots from its castle in its own way; it strikes after a quarter of a second in each case
func _show_castle_shot(team: int, to: Vector3) -> void:
	var tribe := _lands.castle_of(team)
	var top := _lands.deck_top(team) / S + Vector3(0, 0.4, 0)
	var late := 0.24
	sound("shot_" + tribe)
	match tribe:
		"human": # one great bolt
			fx.dust(top, 5, 0.8)
			fx.shoot(top, to, late, [Color("fff1cf"), Color("c9a25c")], 0.1, false, 2.6)
			after(late, func() -> void:
				fx.crack(to * Vector3(1, 0, 1), 0.9, 0.12, 1.0)
				fx.dust(to, 7, 1)
				fx.burst(to, 8, 2.4, Fx.STAR, [Color("fff1cf"), Color("c9a25c")], 0.08, 0.45, 0, 1.5, 4))
		"elf": # a sheaf of light
			fx.flair.flash(top, Color("a8ffd0"), 1.6, 0.25)
			for side: float in [-0.35, 0.0, 0.35]:
				fx.shoot(top + Vector3(side, 0, 0), to + Vector3(side * 0.4, 0, 0), late, [Color("f0fff0"), Color("7cf0b4")], 0.22 + absf(side) * 0.2, true, 1.2)
			after(late, func() -> void:
				fx.flair.flash(to, Color("a8ffd0"), 1.8, 0.3)
				fx.burst(to, 12, 1.8, Fx.LEAF, [Color("b8f078"), Color("e8ffd0")], 0.1, 0.7, 0, 1, 3))
		"goblin": # a ball of fire
			fx.flair.flash(top, Color("ff8a3c"), 2.2, 0.25)
			fx.flair.star(top, to, late, 0.5)
			after(late, func() -> void:
				fx.flair.flash(to, Color("ff9a3c"), 2.4, 0.3)
				fx.ring(to * Vector3(1, 0, 1), 0.3, 2.0, 0.3, Color("ffb45a"))
				fx.burst(to, 16, 2.6, Fx.PUFF, [Color("ffb43c"), Color("ff6a2a"), Color("ffe08a")], 0.15, 0.55, 0, 1, 5))
		_: # violet magic that winds
			fx.flair.flash(top, Color("b070ff"), 2.2, 0.3)
			for side: float in [-1.0, 1.0]:
				fx.shoot(top, to, late, [Color("e0c0ff"), Color("8a3cff")], 0.16 * side, false, 1.6)
			after(late, func() -> void:
				fx.flair.flash(to, Color("b070ff"), 2.2, 0.35)
				fx.flair.circle(to * Vector3(1, 0, 1), Color("a060ff"), 1.2, 0.7, -3)
				fx.burst(to, 14, 1.8, Fx.STAR, [Color("e0c0ff"), Color("9a5cff")], 0.11, 0.7, 0, 1.5, 1))


## Out of the mouth, wider and wider, over everybody whom the rules count
func _show_breath(e: Dictionary) -> void:
	var f: Fighter = _by_id.get(e["by"])
	if not f:
		return
	var tribe := rules.cards[f.card].tribe
	var long: float = e["long"]
	if e["bombs"]: # one after the other, along the way
		for i in 4:
			var at := field.on(e["x"] + e["nx"] * long * (i + 0.7) / 4, e["y"] + e["ny"] * long * (i + 0.7) / 4)
			fx.shoot(f.mouth(), at, 0.16 + 0.07 * i, [Color("2b2622"), Color("6a5a48")], 0.05)
			after(0.16 + 0.07 * i, func() -> void:
				fx.flair.flash(at + Vector3(0, 0.25, 0), Color("ff9a3c"), 1.8, 0.22)
				fx.ring(at, 0.2, 1.6, 0.3, Color("ffcf8a"))
				fx.burst(at, 12, 2.4, Fx.PUFF, [Color("ffb43c"), Color("ff7a2a"), Color("ffe08a")], 0.14, 0.55, 0, 1, 5)
				fx.dust(at, 6, 1.1)
				sound("slam"))
		return
	var wide: float = tan(deg_to_rad(e["wide"])) if e["fan"] else e["wide"] * 1.6 / long
	var to := field.on(e["x"] + e["nx"] * long * 0.85, e["y"] + e["ny"] * long * 0.85)
	sound("fire")
	fx.flair.flash(f.mouth(), Breath.FIRE[tribe], 1.6, 0.3)
	fx.breath.blow(func() -> Vector3: return f.mouth(), to, tribe, wide, 0.8)
	fx.jolt(0.02)
	_look_near(f.card, e["x"] + e["nx"] * long * 0.4, e["y"] + e["ny"] * long * 0.4)


## Lightning from the clouds over the hill
func show_bolt(p: Vector3) -> void:
	sound("thunder")
	var to := p + Vector3(0, 0.4, 0)
	var from := to + Vector3(randf_range(-0.8, 0.8), 5, -1.0)
	for branch in 2:
		var last := from
		for i in range(1, 9):
			var k := i / 8.0
			var q := from.lerp(to, k) + Vector3(randf_range(-0.28, 0.28), 0, randf_range(-0.1, 0.1)) * (1 if i < 8 else 0) + Vector3(0.5, 0, 0) * k * branch
			fx.shoot(last, q, 0.05, [Color("ffffff"), Color("9fc4ff")], 0)
			for j in 5:
				fx.spark(last.lerp(q, j / 5.0), Fx.PUFF, Color("cfe2ff") if j % 2 else Color.WHITE, 0.16 if branch == 0 else 0.08, 0.28, Vector3.ZERO, -0.3)
			last = q
	fx.flair.flash(to, Color("b8d4ff"), 4.0, 0.3)
	fx.flair.pillar(p, Color("a8c8ff"), 0.3, 5, 0.25)
	fx.crack(p, 1.4, 0.2, 1.6)
	fx.ring(p, 0.3, 3.2, 0.35, Color("dfeaff"))
	fx.burst(to, 16, 2.6, Fx.STAR, [Color.WHITE, Color("9fc4ff")], 0.1, 0.5, 0, 1.5, 4)
	fx.jolt(0.03)


## Lightning from one foe to the next
func _show_leap(from: Vector3, to: Vector3) -> void:
	sound("chain")
	var last := from
	for i in range(1, 6):
		var q := from.lerp(to, i / 5.0) + (Vector3(randf_range(-0.14, 0.14), randf_range(-0.05, 0.2), randf_range(-0.14, 0.14)) if i < 5 else Vector3.ZERO)
		fx.shoot(last, q, 0.06, [Color.WHITE, Color("8fc0ff")], 0)
		for j in 3:
			fx.spark(last.lerp(q, j / 3.0), Fx.PUFF, Color("cfe2ff") if j % 2 else Color.WHITE, 0.1, 0.24, Vector3.ZERO, -0.2)
		last = q
	fx.flair.flash(to, Color("b8d4ff"), 1.6, 0.2)
	fx.burst(to, 6, 1.6, Fx.STAR, [Color.WHITE, Color("9fc4ff")], 0.08, 0.35, 0, 1.5, 3)


## It was the gate golem who kept the arrow off
func _show_wall(e: Dictionary) -> void:
	var p := field.on(e["x"], e["y"])
	for f in fighters:
		if f.u and f.u.c.wall and f.team == e["team"] and f.spot.distance_to(p) < 1.8 and f.u.x != e["x"]:
			var q := f.mid(0.6)
			fx.flair.flash(q, Color("8fc8ff"), 1.6, 0.2)
			fx.ring(q, 0.5, 2.6, 0.35, Color("a8d4ff"), true)
			fx.burst(q, 8, 1.8, Fx.STAR, [Color("dff0ff"), Color("7cb4ff")], 0.1, 0.5, 0, 1, 4)
			return


## What flies: the colours, how high it goes, which spark, how big, and the cloud where it lands
const SHOTS := {
	"stars": [[Color("f4f8ff"), Color("8fb8ff")], 0.1, Fx.STAR, 1.3, 0.3],
	"dreams": [[Color("ffe0f4"), Color("c08cff")], 0.16, Fx.STAR, 1.1, 0.35],
	"plague": [[Color("c8e05a"), Color("6f8f1e")], 0.3, Fx.PUFF, 1.6, 0.9],
	"shards": [[Color("ffffff"), Color("b48cff")], 0.02, Fx.STAR, 1.2, 0.2],
	"net": [[Color("f0d8a8"), Color("a88452")], 0.2, Fx.PUFF, 1.4, 0.3]}

func _show_shot(f: Fighter, to: Vector3, how: Array) -> void:
	var from := f.muzzle()
	var colors: Array[Color] = []
	colors.assign(how[0])
	fx.flair.flash(from, colors[1], 1.0, 0.18)
	fx.shoot(from, to, 0.2, colors, how[1], false, how[3])
	if how[2] == Fx.STAR:
		for i in 5:
			fx.circle(from - Vector3(0, 0.15, 0), 0.12 + 0.03 * i, Fx.STAR, colors[i % 2], 0.1, 0.5, 3, 0.7, 0.2)
	after(0.2, func() -> void:
		fx.flair.flash(to, colors[1], 1.4, 0.22)
		fx.ring(to, 0.2, 1.8, 0.28, colors[0], true)
		fx.burst(to, 10, 1.4, how[2], colors, 0.12 + how[4] * 0.14, 0.4 + how[4] * 0.6, how[4] * 0.5, 2, 0, 0.8))


## What the heroes of 12-31 do beside their blows
func _show_gift(e: Dictionary) -> void:
	var p := field.on(e["x"], e["y"])
	var by := _by_id.get(e.get("by", -1)) as Actor
	match e["type"]:
		"sleep":
			sound("bless")
			fx.flair.circle(p, Color("a78cff"), 1.2, 1.2, 1.0)
			for i in 12:
				fx.circle(p + Vector3(0, 0.5, 0), 0.2 + 0.02 * i, Fx.STAR if i % 2 else Fx.PUFF, Color("cbb8ff") if i % 3 else Color("ffd8f0"), 0.12, 1.2, 1.5, 0.4, 0.05)
		"net":
			sound("chain")
			fx.dust(p, 8, 1.1)
			fx.ring(p, 0.3, 2.4, 0.35, Color("f0d8a8"))
		"forge":
			sound("block")
			fx.flair.flash(p + Vector3(0, 0.6, 0), Color("ffae3c"), 1.5, 0.25)
			fx.flair.circle(p, Color("ffb040"), 1.2, 0.9, 1.6)
			fx.burst(p + Vector3(0, 0.6, 0), 18, 2.2, Fx.STAR, [Color("fff0c0"), Color("ffb84d"), Color("ff7a2a")], 0.1, 0.7, 0, 1, 5)
			fx.flair.number(p + Vector3(0, 1.5, 0), "+3", Color("ffc45a"), 1.0)
		"star": # it was on its way before anybody saw it
			_show_star(p, e["r"] / 100 / S)
		"gulp":
			sound("swing")
			var to := field.on(e["tx"], e["ty"])
			if by:
				by.want = atan2(p.x - to.x, p.z - to.z)
				by.lash(p + Vector3(0, 0.4, 0))
			fx.burst(p + Vector3(0, 0.4, 0), 8, 1.4, Fx.PUFF, [Color("e0607a"), Color("a6d23c")], 0.1, 0.5, 0, 1, 4)
		"spit":
			sound("thud")
			fx.burst(p + Vector3(0, 0.4, 0), 16, 2.0, Fx.PUFF, [Color("a6d23c"), Color("6f9a24"), Color("d8f07a")], 0.14, 0.7, 0, 1, 5)
			fx.dust(p, 6, 1)
		"trap":
			sound("lay")
			fx.dust(p, 5, 0.8)
		"snap":
			sound("block")
			fx.flair.flash(p + Vector3(0, 0.2, 0), Color("ffe6b8"), 1.3, 0.15)
			fx.burst(p + Vector3(0, 0.2, 0), 12, 2.2, Fx.STAR, [Color("fff6d0"), Color("ffb84d")], 0.09, 0.4, 0, 1, 5)
			fx.dust(p, 7, 1)
			fx.jolt(0.02)
		"mirror":
			sound("raise")
			fx.flair.pillar(p, Color("a070ff"), 0.45, 2.8, 0.9)
			fx.flair.circle(p, Color("b48cff"), 1.7, 1.3, -2)
			fx.flair.flash(p + Vector3(0, 0.6, 0), Color("e6dcff"), 2.4, 0.35)
			fx.burst(p + Vector3(0, 0.7, 0), 22, 2.4, Fx.STAR, [Color("ffffff"), Color("cdb8ff"), Color("8a5cff")], 0.13, 0.8, 0, 1.2, 3)
		"fury":
			sound("focus")
			fx.ring(p + Vector3(0, 0.9, 0), 0.2, 3.0, 0.4, Color("ff6a3c"), true)
			fx.flair.flash(p + Vector3(0, 0.6, 0), Color("ff4a2a"), 1.8, 0.3)
			fx.burst(p + Vector3(0, 0.4, 0), 14, 1.6, Fx.PUFF, [Color("ff5a2a"), Color("ffb03c"), Color("c8301e")], 0.16, 0.6, 0, 1.4, -1.5)
			fx.flair.number(p + Vector3(0, 1.6, 0), "+4", Color("ff8a5a"), 1.0)


## A star falls on the place where most of them stand
func _show_star(p: Vector3, wide: float) -> void:
	sound("magic")
	var from := p + Vector3(1.6, 5.5, -2.0)
	fx.flair.circle(p, Color("8fb8ff"), wide * 2.2, 1.0, 2)
	fx.flair.star(from, p, 0.16, 0.8)
	for i in 16:
		var q := from.lerp(p, i / 15.0)
		fx.spark(q, Fx.STAR if i % 2 else Fx.PUFF, Color("e8f0ff") if i % 3 else Color("7ca4ff"), 0.3 - i * 0.008, 0.5 + i * 0.02, Vector3.ZERO, -0.3)
	after(0.16, func() -> void:
		sound("boom")
		fx.flair.flash(p + Vector3(0, 0.3, 0), Color("cfe0ff"), 3.2, 0.35)
		fx.flair.pillar(p, Color("9cc0ff"), 0.5, 3.4, 0.5)
		fx.crack(p, wide * 1.6, 0.2, 2.0)
		fx.ring(p, 0.4, wide * 6, 0.4, Color("dfeaff"))
		fx.burst(p + Vector3(0, 0.2, 0), 26, 3.0, Fx.STAR, [Color("ffffff"), Color("9cc0ff"), Color("ffe9a8")], 0.13, 0.8, 0, 1.2, 4)
		fx.dust(p, 12, 1.4)
		fx.jolt(0.04))


## The bear traps that the rules know of lie on the table
func _run_traps(dt: float) -> void:
	var here := {}
	for q: Dictionary in game.traps:
		here[q["id"]] = true
		if not _traps.has(q["id"]):
			var t := BearTrap.new(q["team"])
			world.add_child(t)
			t.position = field.on(q["x"], q["y"])
			t.rotation.y = q["id"] * 1.3
			_traps[q["id"]] = t
	for id: int in _traps.keys():
		var t := _traps[id]
		if not here.has(id) and t.lies():
			t.snap()
		if not t.run(dt):
			t.queue_free()
			_traps.erase(id)


## Two souls wind round each other on their way
func _show_souls(f: Fighter, to: Vector3) -> void:
	var from := f.muzzle()
	fx.flair.flash(from, f.tint, 1.2, 0.2)
	for side: float in [-0.3, 0.3]:
		fx.shoot(from, to, 0.17, [f.tint.lightened(0.55), f.tint], side, false, 1.5)
	after(0.17, func() -> void:
		fx.flair.flash(to, f.tint, 1.7, 0.28)
		fx.ring(to, 0.2, 2.2, 0.32, f.tint.lightened(0.4), true)
		for i in 9:
			fx.circle(to - Vector3(0, 0.3, 0), 0.15 + 0.02 * i, Fx.PUFF if i % 2 else Fx.STAR, f.tint if i % 3 else Color("e2fff6"), 0.13, 0.7 + 0.03 * i, 3, 1.0, 0.1))


## So fast that only a streak of light is seen
func _show_spring(e: Dictionary) -> void:
	var from := field.on(e["x"], e["y"])
	var to := field.on(e["tx"], e["ty"])
	var f := _by_id.get(e["by"]) as Actor
	var c := f.tint if f else Color("ffd873")
	sound("swing")
	fx.dust(from, 5, 0.9)
	for i in 12:
		var p := from.lerp(to, i / 11.0) + Vector3(0, 0.55, 0)
		fx.spark(p, Fx.PUFF, c.lightened(0.3), 0.3 - i * 0.01, 0.2 + i * 0.022, Vector3.ZERO, -0.5, 1, 0, 0, 0.75)
		fx.spark(p + Vector3(0, randf_range(-0.35, 0.3), 0), Fx.STAR, Color("fff6dc") if i % 2 else c, 0.09, 0.35 + i * 0.02, (to - from) * 0.4, 0, 2)
	if f and not f.dead:
		f.dart()


## A lich is back: his casket bursts open in a column of green light
func _show_returned(e: Dictionary) -> void:
	var p := field.on(e["x"], e["y"])
	sound("raise")
	fx.flair.circle(p, Casket.LIGHT, 2.3, 1.6, 2.2)
	fx.flair.pillar(p, Casket.LIGHT, 0.55, 3.4, 1.1)
	fx.flair.flash(p + Vector3(0, 0.6, 0), Color("c8fff0"), 3.0, 0.4)
	fx.ring(p, 0.4, 4.4, 0.45, Color("bafbe8"))
	for i in 26:
		var a := i * 0.75
		fx.spark(p + Vector3(cos(a) * 0.4, i * 0.03, sin(a) * 0.4), Fx.PUFF if i % 3 else Fx.STAR, Casket.LIGHT if i % 2 else Color("e2fff6"), 0.16, 0.8 + i * 0.015, Vector3(-sin(a) * 0.6, 1.9, cos(a) * 0.6), 0, 0.6, 0, 2)
	fx.jolt(0.03)
	for f in fighters:
		if f is Actor and (f as Actor).waits() and f.u and not f.u.egg and f.spot.distance_to(p) < 1.5:
			(f as Actor).rise()


func _show_risen(p: Vector3) -> void:
	sound("raise")
	fx.flair.circle(p, Color("6dffb0"), 1.7, 1.4, -1.6)
	fx.flair.pillar(p, Color("58e89a"), 0.36, 1.9, 0.9)
	fx.dust(p, 12, 0.7)
	fx.burst(p + Vector3(0, 0.3, 0), 14, 1.0, Fx.PUFF, [Color("6dffb0"), Color("2f7a5a")], 0.2, 0.9, 0.4, 1.5)


## Golden light and leaves lift up who fell under the tree
func _show_regrown(p: Vector3) -> void:
	sound("bless")
	fx.flair.circle(p, Color("b8f078"), 1.8, 1.4, 1.8)
	fx.flair.pillar(p, Color("ffe08a"), 0.4, 3.0, 1.0)
	fx.flair.flash(p + Vector3(0, 0.5, 0), Color("fff0b0"), 2.2, 0.4)
	fx.ring(p, 2.2, -3.0, 0.5, Color("d8f79a"))
	for i in 22:
		var a := i * 0.8
		fx.spark(p + Vector3(cos(a) * 0.45, i * 0.03, sin(a) * 0.45), Fx.LEAF if i % 2 else Fx.STAR, Color("8fd05a") if i % 2 else Color("ffe08a"),
			0.13, 1.0 + i * 0.015, Vector3(-sin(a) * 0.5, 1.5, cos(a) * 0.5), 0, 0.6, 0, 2)


## The fire of a dragon that nobody sees: it sweeps over the whole nest from left to right
func _show_nest(place: Rules.Place) -> void:
	sound("fire")
	var fire: Array[Color] = [Color("ff7a2a"), Color("ffb43c"), Color("ffe08a"), Color("e0482a")]
	for i in 7:
		var k := i / 6.0
		after(0.001 + k * 0.42, func() -> void:
			var p := field.at(place.x - 84 + 168 * k, place.y + (14 if i % 2 else -14))
			fx.shoot(p + Vector3(-1.1, 2.6, -0.8), p, 0.12, [Color("ffe08a"), Color("ff7a2a")], 0.05)
			fx.flair.flash(p + Vector3(0, 0.3, 0), Color("ff9a3c"), 2.0, 0.28)
			for j in 14:
				fx.spark(p + Vector3(randf_range(-0.35, 0.35), 0.08, randf_range(-0.9, 0.9)), Fx.PUFF, fire.pick_random(), randf_range(0.16, 0.4),
					randf_range(0.35, 0.8), Vector3(randf_range(0.2, 1.0), randf_range(0.8, 2.6), 0), -0.2, 1.2, 0, 3))
	fx.jolt(0.035)


func show_blessing(p: Vector3, color: Color, full := true) -> void:
	var pale := color.lightened(0.6)
	fx.flair.circle(p, color, 1.9, 1.3, 2.4)
	fx.ring(p, 2.4, -3.4, 0.55, pale)
	fx.ring(p, 0.5, 2.2, 0.8, color)
	if not full:
		return
	fx.flair.pillar(p, color, 0.42, 2.4, 0.9)
	fx.flair.flash(p + Vector3(0, 0.6, 0), pale, 2.4, 0.4)
	fx.burst(p + Vector3(0, 0.4, 0), 12, 1.6, Fx.STAR, [pale, color], 0.13, 0.9, 0, 2)
	for i in 20: # a column of light that winds upwards
		var a := i * 0.7
		fx.spark(p + Vector3(cos(a) * 0.42, i * 0.03, sin(a) * 0.42), Fx.STAR if i % 3 else Fx.PUFF, pale if i % 2 else color,
			0.12, 0.7 + i * 0.015, Vector3(-sin(a) * 0.5, 2.1, cos(a) * 0.5), 0, 0.6, 0, 3)


## Stars fall on the place that was chosen, then it burns
func show_fire(p: Vector3, r: float, small := false) -> void:
	fx.flair.circle(p, Color("ff6a2a"), r * 2.3, 1.5, 1.6)
	for i in 2 if small else 6:
		var a := i * TAU / 5
		var to := p + (Vector3(cos(a), 0, sin(a)) * r * 0.62 if i else Vector3.ZERO)
		var late := 0.07 * i if i else 0.0
		after(late + 0.001, func() -> void: fx.flair.star(to + Vector3(1.6, 5.2, -1.2), to, 0.34, 0.62 if to == p else 0.36))
		if i:
			after(late + 0.34, func() -> void:
				fx.flair.flash(to + Vector3(0, 0.2, 0), Color("ff9a3c"), 1.9, 0.25)
				fx.dust(to, 5, 1.2)
				fx.burst(to, 12, 2.8, Fx.PUFF, [Color("ffb43c"), Color("ff7a2a"), Color("ffe08a")], 0.12, 0.6, 0, 1, 5))
	sound("fire")
	after(0.34, _burn_down.bind(p, r, 0.5 if small else 1.0))


func _burn_down(p: Vector3, r: float, much: float) -> void:
	fx.flair.flash(p + Vector3(0, 0.4, 0), Color("ff9a40", 0.7), r * 3.6, 0.45)
	fx.flair.pillar(p, Color("ff8a2c"), r * 0.7, 3.4, 0.7)
	fx.crack(p, r * 1.9, 0.1, 3)
	fx.ring(p, 0.5, r * 5, 0.45, Color("ffb45a"))
	fx.jolt(0.05)
	var fire: Array[Color] = [Color("ff7a2a"), Color("ffb43c"), Color("ffe08a"), Color("e0482a")]
	var smoke: Array[Color] = [Color("6b5560"), Color("8a7078")]
	for i in ceili(46 * much * fx.flair.calm):
		var a := randf() * TAU
		var d := sqrt(randf()) * r
		fx.spark(p + Vector3(cos(a) * d, 0.1, sin(a) * d), Fx.PUFF, fire.pick_random(), randf_range(0.16, 0.42), randf_range(0.35, 0.9),
			Vector3(0, randf_range(1, 3.4), 0), -0.2, 1.4, 0, 3)
	for i in int(14 * much):
		fx.spark(p + Vector3(randf_range(-r, r) * 0.6, 0.3, randf_range(-r, r) * 0.6), Fx.PUFF, smoke.pick_random(), 0.3, randf_range(0.8, 1.5),
			Vector3(0, randf_range(0.7, 1.5), 0), 0.7, 1, 0, 0, 0.45)
	for i in 18:
		fx.spark(p + Vector3(i * 0.05, i * 0.3, -i * 0.03), Fx.PUFF, fire[1 + i % 2], 0.34 - i * 0.012, 0.3)


## Those who took a land leap and shout, each people in its own voice; the rules know nothing of it
func _cheer(n: int, team: int) -> void:
	var tribes := {}
	for f in fighters:
		if f.u and f.team == team and f.u.at == n:
			after(randf_range(0.0, 0.22), func() -> void:
				if f.u:
					f.shout())
			tribes[rules.cards[f.card].tribe] = tribes.get(rules.cards[f.card].tribe, 0) + 1
	if team or not tribes:
		return
	var most: String = tribes.keys()[0]
	for tribe: String in tribes:
		if tribes[tribe] > tribes[most]:
			most = tribe
	after(0.1, sound.bind("cry_" + most))


## A word and a light over a unit when something begins to work on it: ours in every case, theirs when it harms them
func _run_words(dt: float) -> void:
	_word_at -= dt
	if _word_at > 0 or not playing or game.winner >= 0:
		return
	_word_at = 0.2
	_words = _words.filter(func(q: Array) -> bool: return now - q[0] < 6)
	for f in fighters:
		if not f.u or f.age < 1:
			continue
		var all := Boons.of(game, f.u)
		for key: String in f.told.keys():
			if not all.has(key) and now - f.told[key] > 6:
				f.told.erase(key)
		if now < f.told.get("", 0.0):
			continue
		for key: String in all:
			var good: bool = all[key][1]
			if f.told.has(key) or f.team and good:
				continue
			var known := key.begins_with("bond") and _words.any(func(q: Array) -> bool: return q[2] == key) # one of a people speaks for all
			if not known and _words.any(func(q: Array) -> bool: return now - q[0] < 0.75 and f.spot.distance_to(q[1]) < 1.3):
				break # so that each can be read
			f.told[key] = now
			f.told[""] = now + 0.7
			var color := Color("ffe27a") if key.begins_with("aura") else Color("9dffd6") if good else Color("ff9a80") if f.team == 0 else Color("9fd4ff")
			if not known:
				_words.append([now, f.spot, key])
				fx.flair.number(f.mid(1.35), all[key][0], color, 1.0)
			fx.ring(f.spot, 0.3, 1.8, 0.5, color)
			fx.burst(f.mid(0.3), 6, 0.9, Fx.STAR, [color, Color.WHITE], 0.09, 0.7, 0, 1.5, -1.5)
			break


func _show_captured(n: int, team: int) -> void:
	_lands.captured(n)
	_cheer(n, team)
	sound("lost" if playing and team == 1 else "taken")
	var p := rules.places[n]
	var c := Shapes.TEAM[team]
	fx.flair.circle(field.on(p.x, p.y), c.lightened(0.3), 3.0, 1.8, 1.0)
	fx.flair.pillar(field.on(p.x, p.y), c.lightened(0.2), 0.9, 4.0, 1.3)
	for i in 5: # fireworks
		after(0.15 + i * 0.16, func() -> void:
			var q := field.on(p.x + randf_range(-70, 70), p.y + randf_range(-45, 45)) + Vector3(0, randf_range(1.2, 1.9), 0)
			var f: Color = ([c.lightened(0.3), Color("ffe08a"), Color("ffffff")] as Array[Color]).pick_random()
			fx.flair.flash(q, f, 1.6, 0.25)
			fx.burst(q, 18, 2.4, Fx.STAR, [f, Color("fff3c4")], 0.1, 0.8, 0, 2.2, 1.5))
	fx.ring(field.on(p.x, p.y), 0.6, 3.6, 0.8, c)
	for i in ceili(46 * fx.flair.calm):
		var q := field.on(p.x + randf_range(-80, 80), p.y + randf_range(-55, 55))
		fx.spark(q, [Fx.LEAF, Fx.STAR].pick_random(), ([c, Color("fff3c4"), Color("ffd873")] as Array[Color]).pick_random(), randf_range(0.09, 0.18),
			randf_range(0.8, 1.5), Vector3(randf_range(-0.3, 0.3), randf_range(1, 2.6), 0), 0, 0.6, 1.4, randf_range(-6, 6), 1, q.y)


# ---- cards that fly to the table

func _make_slips() -> void:
	var shape := Shapes.plate(0.42, 0.588, 0.03)
	for i in 6:
		var s := Slip.new()
		s.look = ShaderMaterial.new()
		s.look.shader = preload("res://shaders/slip.gdshader")
		s.look.render_priority = 2
		s.node = Shapes.node(shape, s.look, self, false)
		s.node.visible = false
		_slips.append(s)


## The owner of the middle draws a card from its pile
func _draw_card(card: String, team: int) -> void:
	_deal(card, team, 220, 325)
	sound("flick")
	for s in _slips:
		if s.t == 0:
			s.home = true
	var p := field.on(220, 325) + Vector3(0, 0.9, 0)
	fx.ring(p, 0.4, 2.6, 0.5, Color("ffe08a"), true)
	fx.burst(p, 26, 1.9, Fx.STAR, [Color("fff3c4"), Color("ffd873"), Shapes.TEAM[team]], 0.12, 0.8, 0, 2)


## A unit of ours comes: in a lesson always, else only a great one is seen from nearby. Its large card comes first, then the
## small one falls and it stands there. Gives back how long all that waits
func _reveal(e: Dictionary) -> float:
	var grade := Packs.grade_of(e["card"])
	if playing and not finale and Flight.flies(e["card"]):
		return _send_round(e, Flight.data()["rise"]["long"] - 0.3 if Flight.rises(e["card"]) else FIRST_CARD[grade])
	if not playing or e["team"] or finale or not teaches and (grade < 2 or not zooms or still or held_card):
		return 0
	var wait := FIRST_CARD[grade]
	var at := field.on(e["x"], e["y"]) * S + Vector3(0, 0.35, 0)
	_looked = now
	_reveals_until = now + wait + 0.4
	after(wait + 0.12, func() -> void:
		if not finale and now > _wide_until and (teaches or not still):
			camera.dash(at, 1.9 if teaches else 1.2)
			sound("focus"))
	for f in fighters:
		if f.u and f.team == 0 and f.u.card == e["card"] and f.age == 0:
			f.visible = false
			after(wait + 0.5, func() -> void:
				if f.u:
					f.visible = true)
	return wait


## A dragon does not simply fall: after its large card it flies round the table and through the sky, and only then it lands
func _send_round(e: Dictionary, wait: float) -> float:
	var who: Array[Fighter] = fighters.filter(func(f: Fighter) -> bool: return f is Actor and f.u and f.team == e["team"] and f.u.card == e["card"] and f.age == 0)
	if not who: # its model is not here yet
		_held_until = now + (wait if Flight.rises(e["card"]) else 0.0)
		return wait
	var f := who[0]
	var down := wait + Flight.long()
	_held_until = now + down
	_reveals_until = now + down + 0.4
	_looked = now + down
	f.visible = false
	f.flight = Flight.new(self, f, f.spot + Vector3(0, f.lift, 0), camera.rim())
	after(wait, func() -> void: f.visible = f.u != null)
	after(down - 0.3, func() -> void:
		if e["team"] == 0 and not finale and now > _wide_until and (teaches or zooms and not still and not held_card):
			camera.dash(f.spot * S + Vector3(0, 0.6, 0), 1.9 if teaches else 1.3)
			sound("focus"))
	after(down, func() -> void: _show_landing(f.spot, rules.cards[f.card].tribe))
	return down - 0.5 # its small card lies there when it comes down


func _show_landing(p: Vector3, tribe: String) -> void:
	var color := Breath.FIRE[tribe]
	sound("boom")
	fx.crack(p, 2.4, 0.3, 2.2)
	fx.ring(p, 0.5, 6, 0.55, color.lightened(0.4))
	fx.ring(p, 0.3, 3.6, 0.4, Color("fff3c4"))
	fx.flair.flash(p + Vector3(0, 0.6, 0), color.lightened(0.2), 4, 0.4)
	fx.flair.pillar(p, color, 0.8, 4.2, 0.9)
	fx.burst(p + Vector3(0, 0.1, 0), 22, 3.2, Fx.STAR, [color.lightened(0.5), Color("fff3c4"), color], 0.12, 0.8, 0, 1.2, 4)
	fx.jolt(0.05)


## Whether a dragon is on its way; the rules stand still until it lands
func flying() -> bool:
	return now < _held_until


## A gust over the table: the candles bend and the pages of the book turn
func wind() -> void:
	_props.blow(false)


## Whether one is being shown who has just come
func revealing() -> bool:
	return now < _reveals_until or camera.dashing()


func _deal(card: String, team: int, x: float, y: float, wait: float = 0) -> void:
	var s := _slips[0]
	for q in _slips:
		if q.t > s.t:
			s = q
	s.t = -wait
	s.home = false
	s.team = team
	s.to = field.on(x, y)
	s.done = false
	s.card = card
	var face := faces.face(card)
	var worded := face as WordedFace
	s.look.set_shader_parameter("picture", worded.under if worded else face)
	s.look.set_shader_parameter("words", worded.strips if worded else null)
	var cut: Array = WordedFace.CUT[worded.kind if worded else "mid"]
	var one: Vector2 = Vector2(cut[1][0][0], cut[1][0][1]) / cut[0].y
	var two: Vector2 = Vector2(cut[1][1][0], cut[1][1][1]) / cut[0].y
	s.look.set_shader_parameter("strips", Vector4(one.x, one.y, two.x, two.y) if worded else Vector4(2, 1, 2, 1))


func _run_slips(dt: float) -> void:
	for s in _slips:
		s.node.visible = s.t >= 0 and s.t < 1.4
		if s.t >= 1.4:
			continue
		s.t += dt
		if s.t < 0:
			continue
		if s.home:
			_run_home(s)
			continue
		var k := smoothstep(0, 0.5, s.t)
		var side := 1 if s.team else -1
		var from := Vector3(0.8, 1.7, -4.4) if s.team else Vector3(-0.4, 1.7, 4.6)
		s.node.position = from.lerp(s.to * S + Vector3(0, 0.02, 0), k) + Vector3(0, sin(k * PI) * 0.3, 0)
		s.node.basis = Basis.from_euler(Vector3((1 - k) * -0.9 * side, (1 - k) * 1.4, 0)) * Basis(Vector3.RIGHT, -PI / 2)
		s.look.set_shader_parameter("tint", Color(1, 1, 1, 1 - smoothstep(1.05, 1.4, s.t)))
		if s.done or s.t <= 0.5:
			continue
		s.done = true
		if rules.cards[s.card].is_unit():
			sound("summon")
		var c := Shapes.TEAM[s.team]
		var own: Color = Shapes.TRIBE_LIGHT[rules.cards[s.card].tribe]
		fx.flair.circle(s.to, own, 1.7, 1.2, 2.2)
		fx.flair.pillar(s.to, own, 0.42, 2.8, 0.85)
		fx.flair.flash(s.to + Vector3(0, 0.5, 0), own, 2.6, 0.4)
		fx.ring(s.to, 0.4, 3.2, 0.5, c)
		fx.dust(s.to, 10, 1.2)
		for i in 26:
			fx.spark(s.to + Vector3(randf_range(-0.34, 0.34), 0.03, randf_range(-0.46, 0.46)), i % 2, ([Color("fff3c4"), Color("ffd873"), c] as Array[Color]).pick_random(),
				randf_range(0.06, 0.14), randf_range(0.6, 1.2), Vector3(0, randf_range(0.8, 2.2), 0), 0, 1, 0, 4)


func _run_home(s: Slip) -> void:
	var k := smoothstep(0.35, 0.95, s.t)
	var out_ := smoothstep(0, 0.35, s.t)
	var hand := Vector3(0, 1.2, -5.5) if s.team else Vector3(0, 1.6, 5.2)
	s.node.position = LandsView.PILE.lerp(LandsView.PILE + Vector3(0, 0.55, 0), out_).lerp(hand, k)
	s.node.basis = Basis.from_euler(Vector3(-0.5, (1 - out_) * PI * 2, 0)).scaled(Vector3.ONE * (0.7 + 0.7 * out_))
	s.look.set_shader_parameter("tint", Color(1, 1, 1, 1 - smoothstep(0.85, 1.0, s.t)))
	if s.t > 1.0:
		s.t = 9


# ---- health, aiming

func _make_bars() -> void:
	_bars.transform_format = MultiMesh.TRANSFORM_3D
	_bars.mesh = QuadMesh.new()
	_bars.instance_count = BARS
	_bars.visible_instance_count = 0
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/bars.gdshader")
	look.render_priority = 9
	var node := MultiMeshInstance3D.new()
	node.multimesh = _bars
	node.material_override = look
	node.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 60, 100))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _bar(i: int, at: Vector3, wide: float, part: float, team: int) -> void:
	_bars.set_instance_transform(i, Transform3D(at, Vector3(wide, part, team), Vector3.ZERO, Vector3.ZERO))


func _run_bars() -> void:
	var n := 0
	for f in fighters:
		if not f.u or f.age < 1 or n >= BARS - 2 or camera.staged:
			continue
		if f.swallowed > 0.3:
			continue
		f.shown_hp += (f.u.hp / f.u.max_hp - f.shown_hp) * 0.15
		_bar(n, (f.mid(1.2) + f.off) * S, 0.36 * f.size, f.shown_hp, f.team)
		n += 1
	for d in game.decks:
		_hurt_deck(d)
		if camera.staged:
			continue
		_deck_hp[d.team] += (maxf(0, d.hp / d.max_hp) - _deck_hp[d.team]) * 0.1
		var at := _lands.castle_at(d.team)
		_bar(n, at + (Vector3(0, 0.2, 0.66 if d.team else 0.3) if playing else Vector3(0, 1.55, 0)), 0.8, _deck_hp[d.team], d.team)
		n += 1
	_bars.visible_instance_count = n


## A castle that is struck: stones, dust, the number
func _hurt_deck(d: Body) -> void:
	var lost := _deck_was[d.team] - d.hp
	_deck_was[d.team] = d.hp
	if lost < 1 or d.hp <= 0:
		return
	var at := (_lands.castle_at(d.team) + Vector3(randf_range(-0.35, 0.35), randf_range(0.4, 0.9), 0.35 if d.team == 0 else -0.1)) / S
	fx.flair.flash(at, Color("ffd08a"), 1.7, 0.2)
	sound("stone")
	fx.jolt(0.012)
	fx.flair.number(at + Vector3(0, 0.5, 0), str(roundi(lost / 10)), Color("ff8a5a") if d.team == 0 else Color("ffe27a"), 1.5)
	fx.burst(at, 9, 2.2, Fx.PUFF, [Color("a89a88"), Color("7d7068"), Color("d8ccb8")], 0.12, 0.8, 0, 0.6, 7)
	fx.dust(at, 4, 1.1)


func _make_ring(color: Color) -> MeshInstance3D:
	var ring := Shapes.sheet(Vector2.ONE, 0.5, 0.07, self)
	var over := Shader.new() # the same sheet, but never hidden by trees and castles
	over.code = Shapes.FLAT.code.replace("render_mode unshaded", "render_mode unshaded, depth_test_disabled")
	var look: ShaderMaterial = ring.material_override
	look.shader = over
	look.render_priority = 8
	look.set_shader_parameter("edge", color)
	ring.visible = false
	return ring


## May the card in the person's hand go on that place?
func lit(n: int) -> bool:
	if not playing or not held_card:
		return false
	var c := rules.cards[held_card]
	if c.spell or c.aura:
		return false
	return game.may_lay(0, n) if c.land else game.may_place(0, n)


func _run_aim() -> void:
	_home.visible = playing and (lit(Rules.OWN_DECK) or game.landless(0))
	(_home.material_override as ShaderMaterial).set_shader_parameter("edge", Color(Color("d8ffef"), 0.45 + 0.45 * sin(now * 5)))
	_aim.visible = held_card and held_at != Vector2.INF and not rules.cards[held_card].is_magic()
	if not _aim.visible:
		return
	var c := rules.cards[held_card]
	_aim.position = field.on(held_at.x, held_at.y) * S + Vector3(0, 0.03, 0)
	_aim.scale = Vector3.ONE * (0.5 if c.land else 0.26) * 2 * (1 + 0.03 * sin(now * 6))
	var color := Color("a8ffd8") if held_ok else Color("ff7a5a")
	(_aim.material_override as ShaderMaterial).set_shader_parameter("edge", color)
	(_aim.material_override as ShaderMaterial).set_shader_parameter("fill", Color(color, 0.3))


## A place on the screen -> points of the rules; anywhere on a land counts as inside it. INF: not on the table
func point(at: Vector2) -> Vector2:
	var p := camera.on_table(at, 0.06)
	if p == Vector3.INF:
		return Vector2.INF
	var q := Vector2(p.x * 100 + 220, p.z * 100 + 325)
	for n in range(1, 6):
		var place := rules.places[n]
		if absf(q.x - place.x) < 102 and absf(q.y - place.y) < 76:
			q.x = clampf(q.x, place.x - place.w / 2, place.x + place.w / 2)
			q.y = clampf(q.y, place.y - place.h / 2, place.y + place.h / 2)
	return q


# ---- small life of the lands

func _run_air(dt: float) -> void:
	_air -= dt
	if _air > 0:
		return
	_air = 0.05
	_lands.breathe(now, fx)
	for n in range(1, 6):
		if game.lands[n].kind:
			_breathe(game.lands[n].kind, rules.places[n])
	for d in game.decks:
		var bad := 1 - d.hp / d.max_hp
		if bad > 0.3 and randf() < bad * 0.7:
			var smoke: Array[Color] = [Color("5a4652"), Color("7a6068"), Color("ff8a3c") if bad > 0.6 else Color("6b5560")]
			fx.spark((_lands.deck_top(d.team) + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.2, 0.2))) / S, Fx.PUFF, smoke.pick_random(), 0.22, 1.6,
				Vector3(0.15, randf_range(0.6, 1), 0), 0.35, 0.3, 0, 0, 0.6)


func _breathe(kind: String, place: Rules.Place) -> void:
	var p := field.at(place.x + randf_range(-92, 92), place.y + randf_range(-64, 64))
	var luck := randf()
	match kind:
		"ice":
			if luck < 0.8:
				fx.spark(p + Vector3(0, 1.5, 0), Fx.PUFF, Color.WHITE, randf_range(0.035, 0.07), 3.6, Vector3(randf_range(-0.2, 0.1), -0.42, 0), 0, 0, 0, 0, 0.9, 0.08)
		"forest":
			if luck < 0.16:
				fx.spark(p + Vector3(0, randf_range(0.16, 0.68), 0), Fx.PUFF, Color("ffe98a"), 0.08, 2.6, Vector3(randf_range(-0.12, 0.12), randf_range(-0.03, 0.1), randf_range(-0.12, 0.12)), 0, 0)
			elif luck < 0.26:
				fx.spark(p + Vector3(0, 1.08, 0), Fx.LEAF, Color("8fbf58") if luck < 0.21 else Color("d9c65c"), 0.09, 3, Vector3(randf_range(0.1, 0.35), -0.3, 0), 0, 0, 0, 2)
		"wheat":
			if luck < 0.2:
				fx.spark(p + Vector3(0, randf_range(0.27, 0.68), 0), Fx.PUFF, Color("ffe7a0"), randf_range(0.03, 0.06), 2.2, Vector3(randf_range(0.15, 0.4), randf_range(-0.05, 0.1), 0), 0, 0, 0, 0, 0.8)
		"swamp":
			if luck < 0.22:
				fx.spark(p + Vector3(0, randf_range(0.1, 0.4), 0), Fx.PUFF, Color("a7f0c0") if luck < 0.11 else Color("c79bf0"), randf_range(0.05, 0.09), 2.4, Vector3(0, randf_range(0.05, 0.2), 0), 0, 0, 0, 0, 0.8)
			elif luck < 0.32:
				fx.spark(p + Vector3(0, 0.13, 0), Fx.PUFF, Color("b9a7d6"), 0.5, 3, Vector3(0.1, 0, 0), 0.22, 0, 0, 0, 0.13)
		"desert":
			if luck < 0.22:
				fx.spark(p + Vector3(0, 0.12, 0), Fx.PUFF, Color("f6d38c"), 0.3, 1.6, Vector3(randf_range(0.7, 1.3), 0.06, 0), 0.4, 0.2, 0, 0, 0.24)
		"graveyard":
			if luck < 0.14:
				fx.spark(p + Vector3(0, randf_range(0.1, 0.3), 0), Fx.PUFF, Color("7dffc0"), randf_range(0.05, 0.1), 2.6, Vector3(0, randf_range(0.1, 0.3), 0), 0, 0, 0, 0, 0.7)
		"lava":
			if luck < 0.5:
				fx.spark(p + Vector3(0, 0.12, 0), Fx.PUFF, Color("ff8a2a") if luck < 0.3 else Color("ffd05a"), randf_range(0.03, 0.06), 1.8, Vector3(randf_range(-0.2, 0.2), randf_range(0.4, 0.9), 0), 0, 0.2)
			elif luck < 0.62: # the mountain smokes
				fx.spark(field.at(place.x - 48, place.y - 56) + Vector3(randf_range(-0.05, 0.05), 0.8, 0), Fx.PUFF, Color("5a4048") if luck < 0.58 else Color("ff7a2a"), 0.22, 2.2, Vector3(0.15, 0.6, 0), 0.4, 0.2, 0, 0, 0.55)
		"crystal":
			if luck < 0.3:
				fx.spark(p + Vector3(0, randf_range(0.1, 0.9), 0), Fx.STAR, [Color("c8a0ff"), Color("8fe8ff"), Color.WHITE].pick_random(), randf_range(0.05, 0.11), 1.0, Vector3(0, 0.08, 0), 0, 0, 0, 1)
		"storm":
			if luck < 0.85: # rain
				fx.spark(p + Vector3(0, 1.7, 0), Fx.PUFF, Color("b8d0f0"), 0.035, 0.5, Vector3(-0.5, -3.4, 0), 0, 0, 0, 0, 0.6)
		"wind":
			if luck < 0.45: # streaks that fly past
				fx.spark(p + Vector3(-0.5, randf_range(0.2, 0.9), 0), Fx.PUFF, Color("eefaf4"), randf_range(0.04, 0.08), 0.8, Vector3(randf_range(2.2, 3.4), randf_range(-0.05, 0.1), 0), 0, 0, 0, 0, 0.55)
			elif luck < 0.55:
				fx.spark(p + Vector3(-0.5, randf_range(0.2, 0.7), 0), Fx.LEAF, Color("9cc46a"), 0.08, 1.4, Vector3(randf_range(1.4, 2.2), randf_range(-0.1, 0.25), 0), 0, 0, 0, 3)
		"fort":
			if luck < 0.1:
				fx.spark(p + Vector3(0, 0.13, 0), Fx.PUFF, Color("d8cbb0"), 0.22, 1.8, Vector3(randf_range(0.1, 0.4), 0.08, 0), 0.3, 0.3, 0, 0, 0.22)
		"thorn":
			if luck < 0.14:
				fx.spark(p + Vector3(0, randf_range(0.5, 0.9), 0), Fx.LEAF, Color("c8324a") if luck < 0.09 else Color("6d8a4a"), 0.08, 2.8, Vector3(randf_range(-0.2, 0.2), -0.28, 0), 0, 0, 0, 2)
		"worldtree":
			if luck < 0.3:
				fx.spark(p + Vector3(0, randf_range(0.1, 1.1), 0), Fx.STAR if luck < 0.12 else Fx.PUFF, Color("ffe38a"), randf_range(0.05, 0.09), 2.6, Vector3(randf_range(-0.1, 0.1), randf_range(0.08, 0.24), 0), 0, 0, 0, 1)
			elif luck < 0.4:
				fx.spark(p + Vector3(0, 1.1, 0), Fx.LEAF, Color("a8d05a") if luck < 0.35 else Color("ffd45a"), 0.09, 3, Vector3(randf_range(-0.1, 0.25), -0.3, 0), 0, 0, 0, 2)
		"dragon":
			if luck < 0.34:
				fx.spark(p + Vector3(0, 0.12, 0), Fx.PUFF, Color("ff8a2a") if luck < 0.2 else Color("ffd05a"), randf_range(0.03, 0.06), 1.8, Vector3(randf_range(-0.2, 0.2), randf_range(0.4, 0.9), 0), 0, 0.2)
			elif luck < 0.42:
				fx.spark(p + Vector3(0, 0.3, 0), Fx.PUFF, Color("4a3a44"), 0.24, 2.2, Vector3(0.12, 0.5, 0), 0.4, 0.2, 0, 0, 0.4)
		"canyon":
			if luck < 0.12:
				fx.spark(p + Vector3(0, 0.13, 0), Fx.PUFF, Color("f0cfa2"), 0.22, 1.8, Vector3(randf_range(0.2, 0.6), 0.1, 0), 0.3, 0.3, 0, 0, 0.28)


# ---- every picture

## The more fight, the quieter each single light; from close by they may be brighter than over the whole table
func _run_calm(dt: float) -> void:
	var many := fighters.filter(func(f: Fighter) -> bool: return f.u and f.u.target).size()
	var goal := remap(clampf(many, 3, 12), 3, 12, 1, 0.75 if camera.fight else 0.6)
	fx.flair.calm = lerpf(fx.flair.calm, goal, 1 - exp(-3 * dt))



## The eye goes where the most blows fall, and does not jump about
func _find_fight(dt: float) -> void:
	_search -= dt
	if _search <= 0 or not _hot or not _hot.u:
		_search = SEARCH
		_find_hot()
	if not _hot:
		return
	var p := _hot.spot
	var foe := fighter_of(_hot.u.target)
	if foe and foe.spot.distance_to(p) < 3:
		p = p.lerp(foe.spot, 0.5)
	var peak := 0.0
	for f in fighters:
		if f.u and f.spot.distance_to(p) < 2.2:
			peak = maxf(peak, f.lift + f.size)
	camera.above = clampf(peak - 1.3, 0, 2) * S
	p *= S
	p.y = 0.26
	camera.focus = camera.focus.lerp(p, 1 - exp(-1.7 * dt))


## The one with the most fighting round him. Everybody is measured against everybody, so not for every picture
func _find_hot() -> void:
	var best: Fighter = null
	var top := -1.0
	for a in fighters:
		if not a.u:
			continue
		var s := 1.2 if a == _hot else 0.0
		for b in fighters:
			if b.u:
				s += (0.4 if b.team == a.team else 1.0) * exp(-a.spot.distance_to(b.spot) * 0.8) * (1.6 if b.u.atk else 1.0)
		if s > top:
			top = s
			best = a
	_hot = best


func run(dt: float) -> void:
	var real := dt
	if finale:
		dt *= finale.pace()
	elif still:
		camera.stop_dash()
	if playing and not finale:
		dt *= tempo
	dt *= camera.pace()
	now += dt
	RenderingServer.global_shader_parameter_set("wind", fmod(now, 1000.0))
	if not flying():
		_acc += dt * (pace if playing else 1.0)
	while _acc >= STEP and not flying():
		_acc -= STEP
		if game.winner < 0:
			step()
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= dt
		if _later[i][0] <= 0:
			var what: Callable = _later[i][1]
			_later.remove_at(i)
			what.call()
	if game.winner >= 0:
		_end(real)
	for i in range(fighters.size() - 1, -1, -1):
		var f := fighters[i]
		f.act(dt, clampf(_acc / STEP, 0, 1))
		if f.gone:
			fighters.remove_at(i)
			_rest(f)
	_run_traps(dt)
	_run_air(dt)
	_run_words(dt)
	_run_slips(dt)
	if camera.fight:
		_find_fight(dt)
	_run_calm(dt)
	camera.shake = maxf(camera.shake, fx.shake)
	if fx.shake:
		_props.stir(fx.shake, fx.flair.calm)
	fx.shake = 0
	camera.run(real)
	fx.run(dt, camera.basis)
	_magic.run(dt)
	_lands.signs_on = not camera.fight and not camera.staged
	_lands.warns = playing and game.winner < 0
	_lands.aimed = game.node_at(held_at.x, held_at.y) if held_card and held_ok else -1
	_lands.run(dt, now, game, lit, camera.now.polar, camera.now.turn, camera.base)
	_props.flicker(now, dt)
	_run_aim()
	_run_bars()


func _end(dt: float) -> void:
	if playing:
		if not finale:
			held_card = ""
			finale = Finale.new(self, _lands)
			finished.emit()
		finale.run(dt)
		return
	if _over == 0:
		for f in fighters:
			if f.u and f.team == game.winner:
				f.cheer()
	_over += dt
	if _over > 5:
		demo()


## The backs of all cards on the table
func wear(back: Texture2D) -> void:
	_lands.wear(back)
	_props.wear(back)


## Where a unit is seen on the screen, or INF
func seen_at(id: int) -> Vector2:
	for f in fighters:
		if f.u and f.u.id == id:
			return camera.on_screen((f.spot + Vector3(0, 0.35, 0)) * S)
	return Vector2.INF
