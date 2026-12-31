extends SceneTree
## godot --headless --path table -s tests/weigh_foes.gd -- <deck: starter or a key of rules.ready> <level of its cards> <pause> <clever: 1 or 0> <matches of each kind> [part] [map: three or five]
## How often a computer in the player's place beats the opponents that the search finds: gift (the first of all), easy and hard.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var rules := Rules.open(UnitLibrary.read_blows())
	var packs := Packs.new(rules)
	var foes := Foes.new(rules, packs)
	var map := a[6] if a.size() > 6 else Rules.USUAL
	rules.spread(map)
	var list: Dictionary = packs.data["starter"] if a[0] == "starter" else rules.ready[a[0]]
	var deck := rules.with_lands(list["cards"], list["lands"])
	var level := int(a[1])
	var levels := {}
	for id in deck:
		levels[id] = level
	var clever := a[3] == "1"
	var skill := {"pause": int(a[2]), "guard": clever, "front": clever, "rush": clever}
	var part := int(a[5]) if a.size() > 5 else 0
	var dice := RandomNumberGenerator.new()
	dice.seed = 77 + part
	var line := "%s level %d, pause %s, clever %s:" % [a[0], level, a[2], a[3]]
	for met: int in [0, 2, 1]:
		var won := 0.0
		var ticks := 0
		for i in int(a[4]):
			var foe := foes.find(deck, levels, met, level * 3, 100, dice, map)
			var g := MatchSim.new(rules, foe.table, 1000 * part + i, [deck, foe.deck])
			g.levels = [levels, foe.levels]
			g.fortify(0, Castles.strong(level))
			g.fortify(1, Castles.strong(clampi(level + int(foe.skill["levels"]), 1, Castles.most())))
			g.gush[1] = float(foe.skill.get("mana", 1))
			var brains := [Bot.new(g, 0, skill), Bot.new(g, 1, foe.skill)]
			while g.winner < 0:
				for b: Bot in brains:
					b.think()
				g.step()
				g.events.clear()
			won += 0.5 if g.winner == 2 else 1.0 if g.winner == 0 else 0.0
			ticks += g.tick
			g.close()
		line += "  %s %d%% (%d s)" % [foes.kind(met), roundi(100 * won / int(a[4])), ticks / int(a[4]) / 20]
	print(line)
	quit()
