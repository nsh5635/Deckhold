class_name Pupil
extends RefCounted
## Does in a lesson what the coach asks for, as a player would


static func act(coach: Coach, g: MatchSim, hand: HandView) -> void:
	if not coach.visible:
		return
	var s := coach._now()
	match s["do"]:
		"lay":
			for i in g.hands[0].size():
				if g.rules.cards[g.hands[0][i].card].land and coach._free_place():
					var p := g.rules.places[coach._free_place()]
					if g.play(0, i, p.x, p.y):
						return
		"send":
			put(coach, g, s["card"])
		"guard":
			if coach.stopped:
				var p := g.rules.places[coach.guarded]
				g.play(0, slot(g, s["card"]), p.x, p.y + 10)
		"bond":
			var card := coach._another(s["tribe"])
			if card:
				put(coach, g, card)
		"take", "win": # with whatever there is
			for h: HandCard in g.hands[0]:
				if g.rules.cards[h.card].is_unit() and h.card not in ["dragon_human", "dragon_dark"]:
					put(coach, g, h.card)
		"gain":
			hand.land_asked.emit(coach._front())
		"burn":
			g.play(0, slot(g, "firestorm"), 0, 0)
		"aura":
			for i in g.hands[0].size():
				var c := g.rules.cards[g.hands[0][i].card]
				if c.aura and not g.play(0, i, 0, 0):
					return


static func slot(g: MatchSim, card: String) -> int:
	return g.hands[0].find_custom(func(h: HandCard) -> bool: return h.card == card)


static func put(coach: Coach, g: MatchSim, card: String) -> void:
	var p := g.rules.places[coach._front()]
	if slot(g, card) >= 0:
		g.play(0, slot(g, card), p.x, p.y + 10)
