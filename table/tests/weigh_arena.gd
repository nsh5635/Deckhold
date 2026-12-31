extends SceneTree
## godot --headless --path table -s tests/weigh_arena.gd -- <pause> <clever: 1 or 0> <climbs> [part]
## A computer climbs the arena from the starter deck as a person does: it tries until it wins, opens the packs and raises
## the cards of its deck. How often each stage is won at the first try, how many tries it takes, and what the cards are at the end.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var rules := Rules.open(UnitLibrary.read_blows())
	var packs := Packs.new(rules)
	var foes := Foes.new(rules, packs)
	var growth := Growth.new(packs)
	var clever := a[1] == "1"
	var skill := {"pause": int(a[0]), "guard": clever, "front": clever, "rush": clever}
	var climbs := int(a[2])
	var part := int(a[3]) if a.size() > 3 else 0
	var list: Dictionary = packs.data["starter"]
	var deck := rules.with_lands(list["cards"], list["lands"])
	var dice := RandomNumberGenerator.new()
	dice.seed = 5 + part
	var first: Array[int] = [0, 0, 0, 0, 0]
	var tries: Array[int] = [0, 0, 0, 0, 0]
	var ticks: Array[int] = [0, 0, 0, 0, 0]
	var file := "user://climb%d.json" % OS.get_process_id()
	var me: Profile
	for climb in climbs:
		Keeper.drop(file)
		me = Profile.new(file)
		me.gain(deck)
		for stage in 5:
			var tried := 0
			while me.arena == stage and tried < 12:
				tried += 1
				var foe := Arena.foe(me, stage, foes, deck, dice)
				rules.spread(foe.map)
				var g := MatchSim.new(rules, foe.table, 1000 * part + 100 * climb + 20 * stage + tried, [deck, foe.deck])
				g.levels = [me.levels, foe.levels]
				var even := Evener.new(g, foe.skill)
				var brains := [Bot.new(g, 0, skill), Bot.new(g, 1, foe.skill)]
				while g.winner < 0:
					for b: Bot in brains:
						b.think()
					even.run()
					g.step()
					g.events.clear()
				ticks[stage] += g.tick
				Arena.settle(me, stage, g.winner, packs)
				g.close()
			tries[stage] += tried
			first[stage] += int(tried == 1)
			for id in deck: # its own cards first
				while growth.raise(me, id):
					pass
	for stage in 5:
		print("pause %s, clever %s, stage %d: first try %d%%, %.1f tries, %d s" % [a[0], a[1], stage + 1, 100 * first[stage] / climbs, tries[stage] / float(climbs), ticks[stage] / tries[stage] / 20])
	if part == 0:
		var owned := {}
		for id: String in me.cards:
			while growth.raise(me, id):
				pass
			owned.get_or_add("%s level %d%s" % [["common", "rare", "epic", "legend"][packs.grade(id)], me.level_of(id), "" if not growth.enough(me, id) else " (gold is missing)"], []).append(id)
		for key: String in owned:
			print(key, ": ", len(owned[key]), " ", ", ".join(owned[key]))
		print("account level %d, gold %d, gems %d, %d kinds of cards" % [me.level, me.gold, me.gems, me.cards.size()])
	Keeper.drop(file)
	quit()
