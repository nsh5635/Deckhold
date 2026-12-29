class_name BookView
extends PlainPage
## Every card there is, in rows of four, people by people. A tap opens one to read; those that are not owned yet lie in the dark.


## The units
static func people(rules: Rules, faces: CardFaces, me: Profile) -> BookView:
	var v := BookView.new("캐릭터")
	for tribe: String in rules.tribes:
		v._add(tribe, rules.tribes[tribe], rules, faces, me, Crest.INK[tribe], func(c: CardDef) -> bool: return c.is_unit() and c.tribe == tribe)
	return v


## How the game goes, the lands, the spell and the enchantments
static func things(rules: Rules, faces: CardFaces, me: Profile) -> BookView:
	var v := BookView.new("도감")
	v.head("play", "이렇게 이깁니다")
	v.column.add_child(StepsView.new())
	var facts := HelpView.new()
	facts.custom_minimum_size.y = 24
	facts.tell("", [["clock", "2분 승부", HelpView.BLUE], ["flag", "땅이 많으면 승리", HelpView.GOLD], ["land", "땅마다 마나 +15%", HelpView.GREEN]])
	v.column.add_child(facts)
	v._add("land", "땅", rules, faces, me, Style.MINT, func(c: CardDef) -> bool: return c.land != "")
	v._add("fire", "주문", rules, faces, me, Style.CORAL, func(c: CardDef) -> bool: return c.spell)
	for tribe: String in rules.tribes:
		v._add(tribe, Words.of("%s 부여마법") % Words.of(rules.tribes[tribe]), rules, faces, me, Crest.INK[tribe], func(c: CardDef) -> bool: return c.aura > 0 and c.tribe == tribe)
	return v


func _add(sign_: String, title: String, rules: Rules, faces: CardFaces, me: Profile, color: Color, which: Callable) -> void:
	head(sign_, title, color)
	var g := grid(4)
	g.add_theme_constant_override("v_separation", 14)
	for c: CardDef in rules.cards.values().filter(which):
		g.add_child(CardCell.new(c, faces, asked.emit, me))
