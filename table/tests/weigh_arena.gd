extends SceneTree
## godot --headless --path table -s tests/weigh_arena.gd -- <pause> <clever: 1 or 0> <matches>
## How often a computer that lays a card every <pause> ticks wins each stage of the arena with the borrowed decks, how long
## it takes, how much of the time it is behind and how often the lead changes. It should always win, and not too easily.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var rules := Rules.open(UnitLibrary.read_blows())
	var foes := Foes.new(rules, Packs.new(rules))
	var clever := a[1] == "1"
	var skill := {"pause": int(a[0]), "guard": clever, "front": clever, "rush": clever}
	var many := int(a[2])
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var me := Profile.new()
	if a.size() > 4: # another strength for the stage that is named
		Arena.stages[int(a[3]) - 1]["strong"] = float(a[4])
	for stage in ([int(a[3]) - 1] if a.size() > 3 else range(5)):
		me.level = stage + 1
		me.arena = stage
		var won := 0
		var secs := []
		var turns := 0
		var behind := 0
		var looks := 0
		for i in many:
			var who := Arena.people(stage, Arena.data["lends"].keys()[i % 4])
			var f := Arena.foe(me, stage, foes, rules, who, dice)
			rules.spread(f.map)
			var g := MatchSim.new(rules, f.table, 9000 + 100 * stage + i, [Arena.lent(rules, who), f.deck])
			g.levels = [{}, f.levels]
			var close := Close.new(g, f.skill, f.close, f.close["until"]) if f.close else null
			var evener := Evener.new(g, f.skill) if not close else null
			var brains := [Bot.new(g, 0, skill), Bot.new(g, 1, f.skill)]
			var sign_ := 0
			while g.winner < 0:
				brains[0].think()
				if not close or close.before():
					brains[1].think()
				if g.tick % 20 == 0:
					looks += 1
					var l := Evener.lead(g)
					behind += int(l < 0)
					var z := 1 if l > 0.04 else -1 if l < -0.04 else sign_
					turns += int(z != sign_ and sign_ != 0)
					sign_ = z
				if evener:
					evener.run()
				g.step()
				if close:
					close.after()
				g.events.clear()
			won += int(g.winner == 0)
			secs.append(g.tick / 20)
			g.close()
		secs.sort()
		print("CLOSE pause %s clever %s stage %d: won %d of %d, %d s (%d-%d), behind %d%%, turns %.1f" % [a[0], a[1], stage + 1, won, many, secs[many / 2], secs[0], secs[-1], 100 * behind / looks, turns / float(many)])
	quit()
