extends SceneTree
## godot --headless --path table -s tests/weigh_foes.gd -- <deck: starter or a key of rules.ready> <level of its cards> <pause> <clever: 1 or 0> <matches> [part] [map: three or five] [pitch, held fast]
## A computer in the player's place meets opponent after opponent, as the search finds them: how often it wins, how close the
## matches are, and how strong the opponents have become. Close: it went on to the last 40 seconds, or a castle fell while
## the other had less than half of its health.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var rules := Rules.open(UnitLibrary.read_blows())
	var packs := Packs.new(rules)
	var foes := Foes.new(rules, packs)
	if OS.has_environment("EVEN"): # pull,least,most to try
		var e := OS.get_environment("EVEN").split(",")
		foes.data["even"] = {"pull": float(e[0]), "least": float(e[1]), "most": float(e[2])}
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
	var held := a.size() > 7
	var pitch := float(a[7]) if held else float(foes.data["start"])
	var many := int(a[4])
	var dice := RandomNumberGenerator.new()
	dice.seed = 77 + part
	var ends := [0, 0, 0]
	var close := 0
	var close_wins := 0
	var ticks := 0
	var sum := 0.0
	var gap := 0.0
	for i in many:
		var foe := foes.find(deck, levels, i + (1 if held else 0), level * 3, 100, dice, map, pitch)
		gap = maxf(gap, absf(Foes.power(rules, foe.deck, foe.levels) / Foes.power(rules, deck, levels) - 1))
		var g := MatchSim.new(rules, foe.table, 1000 * part + i, [deck, foe.deck])
		g.levels = [levels, foe.levels]
		g.fortify(0, Castles.strong(level))
		g.fortify(1, Castles.strong(level))
		var even := Evener.new(g, foe.skill)
		var brains := [Bot.new(g, 0, skill), Bot.new(g, 1, foe.skill)]
		while g.winner < 0:
			for b: Bot in brains:
				b.think()
			even.run()
			g.step()
			g.events.clear()
		ends[g.winner] += 1
		var near := g.rushing() or g.winner < 2 and g.decks[g.winner].hp < g.decks[g.winner].max_hp * 0.5
		close += int(near)
		close_wins += int(near and g.winner == 0)
		ticks += g.tick
		sum += pitch
		if not held:
			pitch = foes.after(pitch, g.winner)
		g.close()
	print("%s level %d, pause %s, clever %s, %s: won %d%% drawn %d%% of %d, close %d%% (of the won %d%%), %d s, strength %.2f, decks at most %d%% apart" % [a[0], level, a[2], a[3], map,
		100 * ends[0] / many, 100 * ends[2] / many, many, 100 * close / many, 100 * close_wins / maxi(1, ends[0]), ticks / many / 20, sum / many, ceili(gap * 100)])
	quit()
