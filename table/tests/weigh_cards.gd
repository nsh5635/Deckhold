extends SceneTree
## godot --headless --path table -s tests/weigh_cards.gd -- <card> <instead of> <deck> <matches> [part]
## The computer plays a deck against itself; one side has <card> in the place of another. Says how often that side wins.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var rules := Rules.open(UnitLibrary.read_blows(), true)
	var d: Dictionary = rules.ready[a[2]]
	var plain := rules.with_lands(d["cards"], d["lands"])
	var other: Array[String] = plain.duplicate()
	other[other.find(a[1])] = a[0]
	var part := int(a[4]) if a.size() > 4 else 0
	var won := 0.0
	var played := 0
	var hurt := 0.0
	var skill := {"pause": 45, "guard": true, "front": true, "rush": true}
	for i in int(a[3]):
		var side := i % 2
		var g := MatchSim.new(rules, rules.tables[(i / 2) % 3], 1000 * part + i, [other, plain] if side == 0 else [plain, other])
		var brains := [Bot.new(g, 0, skill), Bot.new(g, 1, skill)]
		while g.winner < 0:
			for b: Bot in brains:
				b.think()
			g.step()
			for e in g.events:
				if e["type"] == "summon" and e["card"] == a[0]:
					played += 1
			g.events.clear()
		won += 0.5 if g.winner == 2 else 1.0 if g.winner == side else 0.0
		g.close()
	print("%s for %s in %s: wins %d%% of %s, played %.1f times a match" % [a[0], a[1], a[2], roundi(100 * won / int(a[3])), a[3], played / float(a[3])])
	quit()
